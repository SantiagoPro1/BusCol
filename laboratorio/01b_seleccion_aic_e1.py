"""Laboratorio E1 (complemento): elección del orden SARIMA con una regla fijada de antemano.

Regla: se ajustan SARIMA(p,1,q)(1,0,0,12) con p, q en {0, 1, 2} sobre el entrenamiento
(todo menos los últimos 6 meses). Se descartan los órdenes cuyos residuos no pasan la
puerta 3 de supuestos (Ljung-Box en los rezagos 6 y 12, ARCH de Engle y prueba F de
varianza entre mitades, todas con alfa = 0.05). Entre los que pasan, gana el de menor AIC.
El error en prueba (RMSE) se calcula después, solo para reportarlo.

Los residuos de arranque (periodo de inicialización difusa, `loglikelihood_burn` de
statsmodels) se excluyen de las pruebas, porque son enormes y distorsionan el diagnóstico.
"""
from __future__ import annotations

import itertools
import json
import warnings
from pathlib import Path

import numpy as np
import pandas as pd
from scipy import stats
from statsmodels.stats.diagnostic import acorr_ljungbox, het_arch
from statsmodels.tsa.statespace.sarimax import SARIMAX

RAIZ = Path(__file__).resolve().parent.parent
H = 6
ALFA = 0.05


def diagnostico_residuos(residuos: pd.Series) -> dict:
    """Pruebas de la puerta 3 sobre residuos ya sin el periodo de arranque."""
    r = pd.Series(residuos).astype(float)
    lb = acorr_ljungbox(r, lags=[6, 12], return_df=True)
    arch_p = float(het_arch(r.values, nlags=6)[1])
    mitad = len(r) // 2
    v1, v2 = float(r.iloc[:mitad].var(ddof=1)), float(r.iloc[mitad:].var(ddof=1))
    f = max(v1, v2) / min(v1, v2)
    gl1 = (mitad if v1 >= v2 else len(r) - mitad) - 1
    gl2 = (len(r) - mitad if v1 >= v2 else mitad) - 1
    f_p = float(min(1.0, 2 * stats.f.sf(f, gl1, gl2)))
    sw_p = float(stats.shapiro(r).pvalue)
    d = {
        "n_residuos": int(len(r)),
        "ljung_box_p_lag6": round(float(lb.loc[6, "lb_pvalue"]), 4),
        "ljung_box_p_lag12": round(float(lb.loc[12, "lb_pvalue"]), 4),
        "arch_p": round(arch_p, 4),
        "f_varianza_mitades": round(f, 4),
        "f_varianza_p": round(f_p, 4),
        "shapiro_p": round(sw_p, 4),
    }
    d["pasa_puerta_3"] = bool(min(d["ljung_box_p_lag6"], d["ljung_box_p_lag12"], arch_p, f_p) > ALFA)
    return d


def serie_mensual(raiz: Path = RAIZ) -> pd.Series:
    df = pd.read_csv(raiz / "data" / "oro" / "serie_mensual_oro.csv")
    serie = df.groupby("periodo")["piezas_dispensadas"].sum().sort_index()
    serie.index = pd.to_datetime(serie.index + "-01")
    return serie.asfreq("MS").astype(float)


def ejecutar(raiz: Path = RAIZ) -> dict:
    y = serie_mensual(raiz)
    train, test = y.iloc[:-H], y.iloc[-H:]

    filas = []
    for p, q in itertools.product(range(3), range(3)):
        with warnings.catch_warnings():
            warnings.simplefilter("ignore")
            m = SARIMAX(train, order=(p, 1, q), seasonal_order=(1, 0, 0, 12),
                        enforce_stationarity=False, enforce_invertibility=False).fit(disp=False)
        pred = np.asarray(m.forecast(H))
        rmse = float(np.sqrt(np.mean((test.values - pred) ** 2)))
        diag = diagnostico_residuos(pd.Series(m.resid).iloc[m.loglikelihood_burn:])
        filas.append({"orden": f"({p},1,{q})(1,0,0,12)", "p": p, "q": q,
                      "AIC": round(float(m.aic), 2), "RMSE_prueba": round(rmse, 2), **diag})

    filas.sort(key=lambda f: f["AIC"])
    aptos = [f for f in filas if f["pasa_puerta_3"]]
    elegido = aptos[0] if aptos else filas[0]
    resultado = {
        "tramo_entrenamiento": f"{train.index[0]:%Y-%m} a {train.index[-1]:%Y-%m}",
        "meses_prueba": H,
        "regla": "entre los órdenes cuyos residuos pasan Ljung-Box (6 y 12), ARCH y F de varianza (alfa 0.05), gana el de menor AIC; el RMSE en prueba solo se reporta",
        "mejor_por_aic_sin_filtro": filas[0]["orden"],
        "ordenes_que_pasan_puerta_3": [f["orden"] for f in aptos],
        "orden_elegido": elegido["orden"],
        "p_elegido": elegido["p"],
        "q_elegido": elegido["q"],
        "rejilla": filas,
    }
    salida = raiz / "laboratorio" / "resultados" / "e1_aic_grid.json"
    salida.write_text(json.dumps(resultado, ensure_ascii=False, indent=2), encoding="utf-8")
    return resultado


if __name__ == "__main__":
    r = ejecutar()
    print(f"Elegido: {r['orden_elegido']} · pasan la puerta 3: {r['ordenes_que_pasan_puerta_3']}")
    for f in r["rejilla"]:
        print(f"  {f['orden']:<20} AIC={f['AIC']:>8}  RMSE={f['RMSE_prueba']:>8}  LB6={f['ljung_box_p_lag6']:<6} "
              f"LB12={f['ljung_box_p_lag12']:<6} ARCH={f['arch_p']:<6} F={f['f_varianza_p']:<6} pasa={f['pasa_puerta_3']}")
