"""Laboratorio E1 (complemento): justificación de p y q del SARIMA por AIC.

Ajusta SARIMA(p,1,q)(1,0,0,12) para p, q en {0, 1, 2} sobre el mismo tramo de
entrenamiento que 01_series_tiempo_e1.py (todo menos los últimos 6 meses) y guarda
el AIC y el error en prueba de cada orden en resultados/e1_aic_grid.json.
"""
from __future__ import annotations

import itertools
import json
import warnings
from pathlib import Path

import numpy as np
import pandas as pd
from statsmodels.tsa.statespace.sarimax import SARIMAX

RAIZ = Path(__file__).resolve().parent.parent
H = 6


def ejecutar(raiz: Path = RAIZ) -> dict:
    df = pd.read_csv(raiz / "data" / "oro" / "serie_mensual_oro.csv")
    serie = df.groupby("periodo")["piezas_dispensadas"].sum().sort_index()
    serie.index = pd.to_datetime(serie.index + "-01")
    y = serie.asfreq("MS").astype(float)
    train, test = y.iloc[:-H], y.iloc[-H:]

    filas = []
    for p, q in itertools.product(range(3), range(3)):
        with warnings.catch_warnings():
            warnings.simplefilter("ignore")
            m = SARIMAX(train, order=(p, 1, q), seasonal_order=(1, 0, 0, 12),
                        enforce_stationarity=False, enforce_invertibility=False).fit(disp=False)
        pred = np.asarray(m.forecast(H))
        rmse = float(np.sqrt(np.mean((test.values - pred) ** 2)))
        filas.append({"orden": f"({p},1,{q})(1,0,0,12)", "p": p, "q": q,
                      "AIC": round(float(m.aic), 2), "RMSE_prueba": round(rmse, 2)})

    filas.sort(key=lambda f: f["AIC"])
    resultado = {
        "tramo_entrenamiento": f"{train.index[0]:%Y-%m} a {train.index[-1]:%Y-%m}",
        "meses_prueba": H,
        "criterio": "menor AIC en entrenamiento; RMSE en prueba como verificación",
        "mejor_por_aic": filas[0]["orden"],
        "mejor_por_rmse": min(filas, key=lambda f: f["RMSE_prueba"])["orden"],
        "rejilla": filas,
    }
    salida = raiz / "laboratorio" / "resultados" / "e1_aic_grid.json"
    salida.write_text(json.dumps(resultado, ensure_ascii=False, indent=2), encoding="utf-8")
    return resultado


if __name__ == "__main__":
    r = ejecutar()
    print(f"Mejor por AIC: {r['mejor_por_aic']} · mejor por RMSE: {r['mejor_por_rmse']}")
    for f in r["rejilla"]:
        print(f"  {f['orden']:<20} AIC={f['AIC']:>9}  RMSE={f['RMSE_prueba']:>9}")
