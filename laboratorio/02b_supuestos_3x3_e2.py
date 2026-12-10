"""Laboratorio E2 (complemento): diseño de dos factores 3 × 3 con datos crudos y supuestos.

La corrida original del 3 × 3 (02_experimento_factorial_e2.py) guardó solo los valores p
del ANOVA. Aquí se repite el mismo diseño, ventana de días (15/30/60) × compresión
(none/snappy/zstd), con 3 réplicas en orden aleatorio (27 corridas). Se guardan los
tiempos crudos y se validan los supuestos del ANOVA:
  - normalidad de los residuos (Shapiro-Wilk);
  - igualdad de varianzas entre las 9 celdas (Levene, centrado en la mediana).
Si algún supuesto falla, se repite el análisis sobre log(tiempo). Si tampoco cumple, se usa
un método que no depende de la normalidad (puerta 3): ANOVA sobre rangos (transformación de
rangos de Conover e Iman) y Kruskal-Wallis por factor.

Uso: python 02b_supuestos_3x3_e2.py            (analiza la corrida guardada)
     python 02b_supuestos_3x3_e2.py --correr   (vuelve a medir las 27 corridas)
"""
from __future__ import annotations

import importlib.util
import json
import random
import tempfile
from pathlib import Path

import numpy as np
import pandas as pd
import statsmodels.api as sm
from scipy import stats
from statsmodels.formula.api import ols

RAIZ = Path(__file__).resolve().parent.parent
ALFA = 0.05


def _modulo_e2():
    ruta = Path(__file__).resolve().parent / "02_experimento_factorial_e2.py"
    spec = importlib.util.spec_from_file_location("experimento_e2", ruta)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def analizar(df: pd.DataFrame, respuesta: str) -> dict:
    modelo = ols(f"{respuesta} ~ C(dias_ventana) * C(compresion)", data=df).fit()
    anova = sm.stats.anova_lm(modelo, typ=2)
    celdas = [g[respuesta].values for _, g in df.groupby(["dias_ventana", "compresion"])]
    sw = stats.shapiro(modelo.resid)
    lev = stats.levene(*celdas, center="median")
    return {
        "anova_pvalues": {k: round(float(v), 6) for k, v in anova["PR(>F)"].dropna().items()},
        "shapiro_wilk_pvalue": round(float(sw.pvalue), 4),
        "levene_pvalue": round(float(lev.pvalue), 4),
        "supuestos_ok": bool(sw.pvalue > ALFA and lev.pvalue > ALFA),
    }


def medir(raiz: Path) -> pd.DataFrame:
    e2 = _modulo_e2()
    archivos = sorted((raiz / "data" / "bronce" / "erp_simulado" / "diario").glob("*.csv"))[-60:]
    corridas = [(rep, n, c) for rep in range(1, 4) for n in (15, 30, 60) for c in ("none", "snappy", "zstd")]
    random.Random(2026).shuffle(corridas)

    registros = []
    with tempfile.TemporaryDirectory() as td:
        for orden, (rep, n_dias, comp) in enumerate(corridas, start=1):
            ms = e2._leer_y_escribir(archivos[-n_dias:], Path(td) / f"r{orden}", 4, "pyarrow", "parquet", compresion=comp)
            registros.append({"orden_aleatorio": orden, "replica": rep, "dias_ventana": n_dias,
                              "compresion": comp, "tiempo_ms": round(ms, 2)})
    return pd.DataFrame(registros)


def ejecutar(raiz: Path = RAIZ, correr: bool = False) -> dict:
    res_dir = raiz / "laboratorio" / "resultados"
    crudo = res_dir / "e2_experimento_3x3.csv"
    if correr or not crudo.exists():
        df = medir(raiz)
        df.to_csv(crudo, index=False)
    else:
        df = pd.read_csv(crudo)
    df["dias_ventana"] = df["dias_ventana"].astype(int)
    df["log_tiempo"] = np.log(df["tiempo_ms"])
    df["rango_tiempo"] = df["tiempo_ms"].rank()

    escala_original = analizar(df, "tiempo_ms")
    escala_log = analizar(df, "log_tiempo")
    rangos = analizar(df, "rango_tiempo")
    kw_ventana = stats.kruskal(*[g["tiempo_ms"].values for _, g in df.groupby("dias_ventana")])
    kw_compresion = stats.kruskal(*[g["tiempo_ms"].values for _, g in df.groupby("compresion")])
    medias = df.groupby(["dias_ventana", "compresion"])["tiempo_ms"].mean().round(2)
    resultado = {
        "corridas_totales": int(len(df)),
        "replicas": 3,
        "escala_original": escala_original,
        "escala_log": escala_log,
        "anova_sobre_rangos_pvalues": rangos["anova_pvalues"],
        "kruskal_wallis_pvalues": {"dias_ventana": round(float(kw_ventana.pvalue), 6), "compresion": round(float(kw_compresion.pvalue), 6)},
        "escala_reportada": "original" if escala_original["supuestos_ok"] else ("log" if escala_log["supuestos_ok"] else "no paramétrica (rangos)"),
        "medias_ms": {f"{d}d_{c}": float(v) for (d, c), v in medias.items()},
    }
    (res_dir / "e2_3x3_supuestos.json").write_text(json.dumps(resultado, ensure_ascii=False, indent=2), encoding="utf-8")
    return resultado


if __name__ == "__main__":
    import sys
    print(json.dumps(ejecutar(correr="--correr" in sys.argv), ensure_ascii=False, indent=2))
