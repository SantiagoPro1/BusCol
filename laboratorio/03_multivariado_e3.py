"""Laboratorio Estadístico E3: Matriz multivariada, normalidad (Henze-Zirkler), PCA y MANOVA.

Analiza 6 variables numéricas simultáneas sobre la Capa Plata integrada por municipio y grupo
terapéutico, generando el mapa de perfiles para el tablero público.
"""
from __future__ import annotations

import json
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
import pingouin as pg
from scipy import stats
from sklearn.decomposition import PCA
from sklearn.preprocessing import StandardScaler
from statsmodels.multivariate.manova import MANOVA

RAIZ = Path(__file__).resolve().parent.parent

VARS_NUMERICAS = [
    "recetas_atendidas",
    "tasa_abasto_pct",
    "tiempo_atencion_medio_seg",
    "vales_emitidos",
    "costo_estimado_mxn",
    "inpc_mercancias",
]



def _box_m(df: pd.DataFrame, columnas: list[str], factor: str) -> dict:
    """Prueba M de Box con logaritmos de determinantes (estable aunque las escalas sean grandes)."""
    grupos = [g[columnas].astype(float).to_numpy() for _, g in df.groupby(factor)]
    k, p = len(grupos), len(columnas)
    n = np.array([len(g) for g in grupos])
    covs = [np.cov(g, rowvar=False) for g in grupos]
    s_p = sum((ni - 1) * c for ni, c in zip(n, covs)) / (n.sum() - k)
    m = (n.sum() - k) * np.linalg.slogdet(s_p)[1] - sum((ni - 1) * np.linalg.slogdet(c)[1] for ni, c in zip(n, covs))
    c1 = (2 * p**2 + 3 * p - 1) / (6 * (p + 1) * (k - 1)) * (np.sum(1 / (n - 1)) - 1 / (n.sum() - k))
    chi2 = float(m * (1 - c1))
    gl = p * (p + 1) * (k - 1) / 2
    return {"M": round(float(m), 2), "chi2": round(chi2, 2), "gl": gl, "pvalue": round(float(stats.chi2.sf(chi2, gl)), 8)}

def ejecutar(raiz: Path = RAIZ) -> dict:
    res_dir = raiz / "laboratorio" / "resultados"
    res_dir.mkdir(parents=True, exist_ok=True)

    df = pd.read_parquet(raiz / "data" / "plata" / "erp_mensual_integrado.parquet")

    # 1. Matriz multivariada, covarianzas y correlaciones
    X_df = df[VARS_NUMERICAS].astype(float)
    cov_mat = X_df.cov().round(3)
    corr_mat = X_df.corr().round(4)

    # 2. Normalidad multivariada (Henze-Zirkler) + distancias de Mahalanobis y gráfica Q-Q
    hz_stat, hz_p, hz_normal = pg.multivariate_normality(X_df, alpha=0.05)

    mu = X_df.mean().values
    cov_inv = np.linalg.pinv(X_df.cov().values)
    diff = X_df.values - mu
    d2 = np.einsum("ij,jk,ik->i", diff, cov_inv, diff)
    d2_sorted = np.sort(d2)
    n_obs, p_dim = X_df.shape
    probs = (np.arange(1, n_obs + 1) - 0.5) / n_obs
    q_chi2 = stats.chi2.ppf(probs, df=p_dim)

    fig_qq, ax_qq = plt.subplots(figsize=(6, 4.5))
    ax_qq.scatter(q_chi2, d2_sorted, s=12, alpha=0.6, color="#5A1829")
    lim = max(float(q_chi2.max()), float(d2_sorted.max()))
    ax_qq.plot([0, lim], [0, lim], color="#C5A059", linestyle="--", linewidth=1.8)
    ax_qq.set_xlabel("Cuantiles teóricos Chi-cuadrado (gl=6)")
    ax_qq.set_ylabel("Distancias de Mahalanobis² observadas")
    ax_qq.set_title(f"Q-Q Mahalanobis (Henze-Zirkler p={hz_p:.4g})")
    ax_qq.grid(alpha=0.25)
    fig_qq.tight_layout()
    fig_qq.savefig(res_dir / "e3_qq_mahalanobis.png", dpi=140)
    plt.close(fig_qq)

    # 3. Análisis de Componentes Principales (PCA estandarizado)
    scaler = StandardScaler()
    X_std = scaler.fit_transform(X_df)
    pca = PCA(n_components=len(VARS_NUMERICAS))
    scores = pca.fit_transform(X_std)
    var_exp = [round(float(v * 100.0), 2) for v in pca.explained_variance_ratio_]
    var_acum = [round(float(v * 100.0), 2) for v in np.cumsum(pca.explained_variance_ratio_)]

    cargas = pd.DataFrame(
        pca.components_[:2].T,
        index=VARS_NUMERICAS,
        columns=["CP1_Volumen_y_Valor", "CP2_Presion_Desabasto_y_Demora"],
    ).round(4)

    # Guardar proyección PCA para el mapa en el tablero
    mapa_df = df[["periodo", "municipio", "grupo_terapeutico", "tasa_abasto_pct", "recetas_atendidas", "vales_emitidos"]].copy()
    mapa_df["CP1"] = np.round(scores[:, 0], 4)
    mapa_df["CP2"] = np.round(scores[:, 1], 4)
    mapa_df.to_csv(res_dir / "e3_pca_proyeccion.csv", index=False)

    # Perfil promedio por municipio × grupo para el biplot claro
    perfiles = mapa_df.groupby(["municipio", "grupo_terapeutico"], as_index=False)[["CP1", "CP2"]].mean()
    perfiles.to_csv(res_dir / "e3_perfiles_pca.csv", index=False)

    fig_pca, axes = plt.subplots(1, 2, figsize=(11.5, 4.5))
    axes[0].bar(range(1, len(var_exp) + 1), var_exp, color="#5A1829", alpha=0.85, label="Individual")
    axes[0].plot(range(1, len(var_acum) + 1), var_acum, color="#C5A059", marker="o", linewidth=2, label="Acumulada")
    axes[0].set_title("Gráfica de sedimentación (PCA)")
    axes[0].set_xlabel("Componente principal")
    axes[0].set_ylabel("% Varianza explicada")
    axes[0].legend()
    axes[0].grid(alpha=0.25)

    for grp, gdf in mapa_df.groupby("grupo_terapeutico"):
        axes[1].scatter(gdf["CP1"], gdf["CP2"], s=14, alpha=0.55, label=grp)
    for var_nom, row in cargas.iterrows():
        axes[1].arrow(0, 0, row["CP1_Volumen_y_Valor"] * 3.0, row["CP2_Presion_Desabasto_y_Demora"] * 3.0,
                      color="black", alpha=0.7, head_width=0.12)
        axes[1].text(row["CP1_Volumen_y_Valor"] * 3.2, row["CP2_Presion_Desabasto_y_Demora"] * 3.2, var_nom, fontsize=7.5)
    axes[1].set_title(f"Biplot PCA ({var_exp[0]}% + {var_exp[1]}% = {var_acum[1]}% var.)")
    axes[1].set_xlabel("CP1: Volumen y Valor de Dispensación")
    axes[1].set_ylabel("CP2: Presión de Desabasto, Tiempo e INPC")
    axes[1].legend(fontsize=7.5, loc="best")
    axes[1].grid(alpha=0.25)
    fig_pca.tight_layout()
    fig_pca.savefig(res_dir / "e3_pca_biplot.png", dpi=140)
    plt.close(fig_pca)

    # 4. MANOVA comparando grupos terapéuticos y municipios en 4 respuestas simultáneas
    manova = MANOVA.from_formula(
        "recetas_atendidas + tasa_abasto_pct + tiempo_atencion_medio_seg + vales_emitidos ~ C(grupo_terapeutico) + C(municipio)",
        data=df,
    )
    mv_res = manova.mv_test()

    # Supuestos del MANOVA: homogeneidad de matrices de covarianza (M de Box) y balance del diseño.
    respuestas = ["recetas_atendidas", "tasa_abasto_pct", "tiempo_atencion_medio_seg", "vales_emitidos"]
    box = {}
    for factor in ("grupo_terapeutico", "municipio"):
        bm = _box_m(df, respuestas, factor)
        tamanos = df[factor].value_counts()
        box[factor] = {**bm, "covarianzas_homogeneas_alpha_001": bool(bm["pvalue"] > 0.001),
                       "diseno_balanceado": bool(tamanos.nunique() == 1), "n_por_grupo": int(tamanos.iloc[0])}

    def _extraer_mv(clave: str) -> dict:
        tab = mv_res.results[clave]["stat"]
        return {
            "wilks_lambda": round(float(tab.loc["Wilks' lambda", "Value"]), 6),
            "wilks_pvalue": round(float(tab.loc["Wilks' lambda", "Pr > F"]), 8),
            "pillai_trace": round(float(tab.loc["Pillai's trace", "Value"]), 6),
            "pillai_pvalue": round(float(tab.loc["Pillai's trace", "Pr > F"]), 8),
        }

    salida = {
        "n_observaciones": int(n_obs),
        "variables": VARS_NUMERICAS,
        "matriz_correlaciones": corr_mat.to_dict(),
        "matriz_covarianzas": cov_mat.to_dict(),
        "normalidad_multivariada_henze_zirkler": {
            "estadistico_hz": round(float(hz_stat), 4),
            "pvalue": round(float(hz_p), 8),
            "cumple_normalidad_alpha_05": bool(hz_normal),
            "nota_robusta": "Al rechazarse normalidad estricta multivariada (n=940), la traza de Pillai en MANOVA y el PCA basado en correlaciones aportan robustez." if not hz_normal else "Normalidad multivariada satisfecha.",
        },
        "pca": {
            "varianza_explicada_pct": var_exp,
            "varianza_acumulada_pct": var_acum,
            "nombres_negocio": {
                "CP1": "Volumen y Valor de Dispensación",
                "CP2": "Presión de Desabasto, Tiempo e INPC",
            },
            "cargas_cp1_cp2": cargas.to_dict(),
        },
        "manova": {
            "grupo_terapeutico": _extraer_mv("C(grupo_terapeutico)"),
            "municipio": _extraer_mv("C(municipio)"),
            "supuesto_box_m": box,
            "lectura_supuestos": (
                "La M de Box se evalúa con alfa = 0.001 por ser muy sensible con muestras grandes. Si rechaza la homogeneidad, "
                "se interpreta la traza de Pillai, que es el estadístico más robusto a esa violación cuando los grupos "
                "tienen el mismo tamaño (diseño balanceado)."
            ),
            "por_que_manova_vs_anovas": (
                "MANOVA evalúa el vector de 4 respuestas correlacionadas a la vez controlando la inflación "
                "del error Tipo I y capturando combinaciones lineales entre abasto, tiempo y vales que ANOVAs separados ignoran."
            ),
        },
    }
    (res_dir / "e3_multivariado.json").write_text(json.dumps(salida, indent=2, ensure_ascii=False), encoding="utf-8")
    return salida


if __name__ == "__main__":
    print(json.dumps(ejecutar(), indent=2, ensure_ascii=False))
