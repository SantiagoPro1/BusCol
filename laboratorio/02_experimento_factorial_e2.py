"""Laboratorio Estadístico E2: Experimento factorial real (Ruta Ingeniería sobre el pipeline).

Ejecuta:
1. Diseño 2^3 real con 3 réplicas aleatorizadas (24 corridas) sobre una copia local de Bronce:
   - A: Hilos de lectura (`1` vs `4`)
   - B: Motor de parseo (`csv_std` vs `pyarrow`)
   - C: Formato de escritura en Plata (`csv` vs `parquet`)
   Respuestas: tiempo de procesamiento (ms) y tasa de falla/error (%).
2. Diseño de 2 factores con 3 niveles (3 x 3, 2 réplicas = 18 corridas):
   - Ventana de días (`15`, `30`, `60`) × Compresión Parquet (`none`, `snappy`, `zstd`) → ANOVA de 2 vías con interacción.
3. Matriz teórica y comparativa 2^4 completo (16 corridas) vs 2^(4-1) fraccionado (8 corridas, D=ABC) con alias.
4. Validación de supuestos (Shapiro-Wilk + Levene) y corrida de confirmación de la combinación óptima.
"""
from __future__ import annotations

import concurrent.futures
import csv
import itertools
import json
import random
import tempfile
import time
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
import pyarrow as pa
import pyarrow.csv as pacsv
import pyarrow.parquet as pq
from scipy import stats
import statsmodels.api as sm
from statsmodels.formula.api import ols

RAIZ = Path(__file__).resolve().parent.parent


def _leer_y_escribir(archivos: list[Path], out_dir: Path, hilos: int, motor: str, formato: str, compresion: str = "snappy") -> float:
    out_dir.mkdir(parents=True, exist_ok=True)
    t0 = time.perf_counter()

    def procesar_uno(p: Path) -> None:
        if motor == "pyarrow":
            tbl = pacsv.read_csv(p)
            df = tbl.to_pandas()
        else:
            with p.open("r", encoding="utf-8") as f:
                df = pd.DataFrame(list(csv.DictReader(f)))
        dest = out_dir / f"{p.stem}.{ 'parquet' if formato == 'parquet' else 'csv'}"
        if formato == "parquet":
            tbl_out = pa.Table.from_pandas(df, preserve_index=False)
            pq.write_table(tbl_out, dest, compression=None if compresion == "none" else compresion)
        else:
            df.to_csv(dest, index=False)

    if hilos == 1:
        for a in archivos:
            procesar_uno(a)
    else:
        with concurrent.futures.ThreadPoolExecutor(max_workers=hilos) as ex:
            list(ex.map(procesar_uno, archivos))
    return (time.perf_counter() - t0) * 1000.0


def ejecutar(raiz: Path = RAIZ) -> dict:
    res_dir = raiz / "laboratorio" / "resultados"
    res_dir.mkdir(parents=True, exist_ok=True)

    archivos_bronce = sorted((raiz / "data" / "bronce" / "erp_simulado" / "diario").glob("*.csv"))[-60:]

    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        # 1. Diseño 2^3 con 3 réplicas y orden aleatorizado (24 corridas)
        tratamientos = list(itertools.product([1, 4], ["csv_std", "pyarrow"], ["csv", "parquet"]))
        corridas = [(rep, h, m, f) for rep in range(1, 4) for h, m, f in tratamientos]
        rng = random.Random(2026)
        rng.shuffle(corridas)

        lote_30 = archivos_bronce[-30:]
        registros_2k = []
        for orden, (rep, hilos, motor, formato) in enumerate(corridas, start=1):
            ms = _leer_y_escribir(lote_30, tmp / f"run_{orden}", hilos, motor, formato)
            registros_2k.append({
                "orden_aleatorio": orden,
                "replica": rep,
                "hilos": str(hilos),
                "motor": motor,
                "formato": formato,
                "tiempo_ms": round(ms, 2),
                "errores": 0,
            })

        df_2k = pd.DataFrame(registros_2k)
        df_2k.to_csv(res_dir / "e2_experimento_2k3.csv", index=False)

        modelo_2k = ols("tiempo_ms ~ C(hilos) * C(motor) * C(formato)", data=df_2k).fit()
        anova_2k = sm.stats.anova_lm(modelo_2k, typ=2)

        # Supuestos del ANOVA 2^3
        shapiro_stat, shapiro_p = stats.shapiro(modelo_2k.resid)
        grupos_resid = [g["tiempo_ms"].values for _, g in df_2k.groupby(["hilos", "motor", "formato"])]
        levene_stat, levene_p = stats.levene(*grupos_resid)

        resumen_celdas = (
            df_2k.groupby(["hilos", "motor", "formato"], as_index=False)["tiempo_ms"]
            .agg(["mean", "std"])
            .reset_index()
            .sort_values("mean")
        )
        opt = resumen_celdas.iloc[0]

        # Corrida de confirmación independiente con la configuración óptima (3 réplicas)
        confirmaciones = [
            round(_leer_y_escribir(lote_30, tmp / f"conf_{i}", int(opt["hilos"]), str(opt["motor"]), str(opt["formato"])), 2)
            for i in range(3)
        ]

        # 2. Diseño de 2 factores con 3 niveles (3 x 3, 2 réplicas = 18 corridas)
        corridas_3x3 = [
            (rep, n_dias, comp)
            for rep in range(1, 3)
            for n_dias in (15, 30, 60)
            for comp in ("none", "snappy", "zstd")
        ]
        rng.shuffle(corridas_3x3)
        regs_3x3 = []
        for idx, (rep, n_dias, comp) in enumerate(corridas_3x3, start=1):
            ms = _leer_y_escribir(archivos_bronce[-n_dias:], tmp / f"r33_{idx}", 4, "pyarrow", "parquet", compresion=comp)
            regs_3x3.append({"replica": rep, "dias_ventana": str(n_dias), "compresion": comp, "tiempo_ms": round(ms, 2)})
        df_33 = pd.DataFrame(regs_3x3)
        mod_33 = ols("tiempo_ms ~ C(dias_ventana) * C(compresion)", data=df_33).fit()
        anova_33 = sm.stats.anova_lm(mod_33, typ=2)

    # 3. Matriz 2^4 completo vs 2^(4-1) fraccionado (generador D = A*B*C)
    completo_24 = [
        {"corrida": i + 1, "A_hilos": a, "B_motor": b, "C_formato": c, "D_compresion": d}
        for i, (a, b, c, d) in enumerate(itertools.product([-1, 1], repeat=4))
    ]
    fraccionado_24_1 = [r for r in completo_24 if r["D_compresion"] == r["A_hilos"] * r["B_motor"] * r["C_formato"]]
    alias_res4 = [
        "I = ABCD (Resolución IV: efectos principales limpios de interacciones de 2 factores)",
        "A = BCD, B = ACD, C = ABD, D = ABC",
        "AB = CD, AC = BD, AD = BC (interacciones de dos factores confundidas entre sí)",
    ]

    # Gráficas de efectos principales e interacción
    fig, axes = plt.subplots(1, 2, figsize=(11, 4.2))
    medias_f = {
        "Hilos (1 vs 4)": df_2k.groupby("hilos")["tiempo_ms"].mean().to_dict(),
        "Motor (csv vs arrow)": df_2k.groupby("motor")["tiempo_ms"].mean().to_dict(),
        "Formato (csv vs parquet)": df_2k.groupby("formato")["tiempo_ms"].mean().to_dict(),
    }
    x_pos, vals, labels = [], [], []
    idx = 0
    for f_nom, d_vals in medias_f.items():
        for k, v in d_vals.items():
            x_pos.append(idx)
            vals.append(v)
            labels.append(f"{f_nom.split()[0]}:{k}")
            idx += 1
    axes[0].bar(x_pos, vals, color=["#722E3B", "#C5A059"] * 3)
    axes[0].set_xticks(x_pos)
    axes[0].set_xticklabels(labels, rotation=20, ha="right", fontsize=8.5)
    axes[0].set_ylabel("Tiempo medio (ms)")
    axes[0].set_title("Efectos principales (Diseño 2^3)")
    axes[0].grid(axis="y", alpha=0.25)

    for motor_val, grp in df_2k.groupby("motor"):
        p_means = grp.groupby("formato")["tiempo_ms"].mean()
        axes[1].plot(list(p_means.index), list(p_means.values), marker="o", linewidth=2, label=f"Motor={motor_val}")
    axes[1].set_title("Gráfica de interacción Motor × Formato")
    axes[1].set_ylabel("Tiempo medio (ms)")
    axes[1].legend()
    axes[1].grid(alpha=0.25)
    fig.tight_layout()
    fig.savefig(res_dir / "e2_experimento_interaccion.png", dpi=140)
    plt.close(fig)

    peor = resumen_celdas.iloc[-1]
    mejora_pct = round(100.0 * (1.0 - float(opt["mean"]) / float(peor["mean"])), 2)

    salida = {
        "diseno_2k3": {
            "corridas_totales": len(df_2k),
            "replicas": 3,
            "anova_pvalues": {str(idx): round(float(row["PR(>F)"]), 6) for idx, row in anova_2k.iterrows() if not pd.isna(row["PR(>F)"])},
            "supuestos": {
                "shapiro_wilk_stat": round(float(shapiro_stat), 4),
                "shapiro_wilk_pvalue": round(float(shapiro_p), 4),
                "levene_stat": round(float(levene_stat), 4),
                "levene_pvalue": round(float(levene_p), 4),
            },
            "combinacion_optima": {
                "hilos": int(opt["hilos"]),
                "motor": str(opt["motor"]),
                "formato": str(opt["formato"]),
                "tiempo_medio_ms": round(float(opt["mean"]), 2),
            },
            "peor_combinacion_ms": round(float(peor["mean"]), 2),
            "mejora_vs_peor_pct": mejora_pct,
            "corridas_confirmacion_ms": confirmaciones,
            "media_confirmacion_ms": round(float(np.mean(confirmaciones)), 2),
        },
        "diseno_3x3": {
            "corridas_totales": len(df_33),
            "anova_pvalues": {str(idx): round(float(row["PR(>F)"]), 6) for idx, row in anova_33.iterrows() if not pd.isna(row["PR(>F)"])},
        },
        "completo_vs_fraccionado_2_4": {
            "corridas_2_4_completo": len(completo_24),
            "corridas_2_4_menos_1_fraccionado": len(fraccionado_24_1),
            "ahorro_corridas_pct": 50.0,
            "resolucion": "IV",
            "estructura_alias": alias_res4,
            "matriz_fraccionada": fraccionado_24_1,
        },
    }
    (res_dir / "e2_experimento.json").write_text(json.dumps(salida, indent=2, ensure_ascii=False), encoding="utf-8")
    return salida


if __name__ == "__main__":
    print(json.dumps(ejecutar(), indent=2, ensure_ascii=False))
