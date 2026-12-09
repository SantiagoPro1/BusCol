"""Laboratorio Estadístico E1: Series de tiempo, descomposición, estacionariedad, 4 modelos y Ljung-Box.

Analiza la serie histórica mensual de 47 periodos (2023-01 a 2026-11) de piezas dispensadas
agregadas en FarmaControl Observatorio, junto con la correlación cruzada frente al INPC real
(INEGI) y la precipitación/temperatura real de Colima (Open-Meteo).
"""
from __future__ import annotations

import json
from pathlib import Path

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import numpy as np
import pandas as pd
from statsmodels.stats.diagnostic import acorr_ljungbox
from statsmodels.tsa.holtwinters import ExponentialSmoothing, Holt, SimpleExpSmoothing
from statsmodels.tsa.seasonal import seasonal_decompose
from statsmodels.tsa.stattools import acf, adfuller, pacf
from statsmodels.tsa.statespace.sarimax import SARIMAX

RAIZ = Path(__file__).resolve().parent.parent
RESULTADOS = RAIZ / "laboratorio" / "resultados"


def _metricas(y_real: np.ndarray, y_pred: np.ndarray) -> dict[str, float]:
    err = y_real - y_pred
    mae = float(np.mean(np.abs(err)))
    rmse = float(np.sqrt(np.mean(err**2)))
    mape = float(np.mean(np.abs(err / np.maximum(np.abs(y_real), 1.0))) * 100.0)
    return {"MAE": round(mae, 2), "RMSE": round(rmse, 2), "MAPE_pct": round(mape, 2)}


def ejecutar(raiz: Path = RAIZ) -> dict:
    res_dir = raiz / "laboratorio" / "resultados"
    res_dir.mkdir(parents=True, exist_ok=True)

    df = pd.read_csv(raiz / "data" / "oro" / "serie_mensual_oro.csv")
    serie_df = (
        df.groupby("periodo", as_index=False)
        .agg(
            piezas_dispensadas=("piezas_dispensadas", "sum"),
            inpc_mercancias=("inpc_mercancias", "first"),
            temp_media_c=("temp_media_c", "first"),
            precipitacion_mm_mes=("precipitacion_mm_mes", "first"),
        )
        .sort_values("periodo")
    )
    serie_df["fecha"] = pd.to_datetime(serie_df["periodo"] + "-01")
    serie_df = serie_df.set_index("fecha").asfreq("MS")
    y = serie_df["piezas_dispensadas"].astype(float)

    # 1. Descomposición aditiva vs multiplicativa (justificación por menor varianza residual relativa)
    dec_add = seasonal_decompose(y, model="additive", period=12)
    dec_mul = seasonal_decompose(y, model="multiplicative", period=12)
    cv_res_add = float(dec_add.resid.dropna().std() / y.mean())
    cv_res_mul = float((dec_mul.resid.dropna() - 1.0).std())
    modelo_desc = "aditiva" if cv_res_add <= cv_res_mul else "multiplicativa"

    # 2. Estacionariedad (Dickey-Fuller aumentada)
    adf_nivel = adfuller(y)
    adf_diff1 = adfuller(y.diff().dropna())

    # 3. ACF / PACF y correlación cruzada con variables exógenas reales (INPC y Clima)
    acf_vals = [round(float(v), 4) for v in acf(y.diff().dropna(), nlags=12)]
    pacf_vals = [round(float(v), 4) for v in pacf(y.diff().dropna(), nlags=12)]
    corr_inpc = float(y.corr(serie_df["inpc_mercancias"]))
    corr_lluvia = float(y.corr(serie_df["precipitacion_mm_mes"]))

    # 4. Train / Test split (últimos 6 meses como prueba) y 4 modelos
    h = 6
    train, test = y.iloc[:-h], y.iloc[-h:]

    m_ses = SimpleExpSmoothing(train, initialization_method="estimated").fit()
    p_ses = np.asarray(m_ses.forecast(h))

    m_holt = Holt(train, initialization_method="estimated").fit()
    p_holt = np.asarray(m_holt.forecast(h))

    m_hw = ExponentialSmoothing(train, trend="add", seasonal="add", seasonal_periods=12, initialization_method="estimated").fit()
    p_hw = np.asarray(m_hw.forecast(h))

    m_sarima = SARIMAX(train, order=(1, 1, 1), seasonal_order=(1, 0, 0, 12), enforce_stationarity=False, enforce_invertibility=False).fit(disp=False)
    p_sarima = np.asarray(m_sarima.forecast(h))

    comparativa = {
        "Suavizamiento_Simple": _metricas(test.values, p_ses),
        "Holt_Tendencia": _metricas(test.values, p_holt),
        "Holt_Winters_Estacional": _metricas(test.values, p_hw),
        "SARIMA_111_100_12": _metricas(test.values, p_sarima) | {"AIC": round(float(m_sarima.aic), 2)},
    }
    ganador = min(comparativa.items(), key=lambda kv: kv[1]["RMSE"])[0]

    # 5. Reajuste del modelo ganador sobre la serie completa + prueba de Ljung-Box + pronóstico 6 meses
    if ganador == "Holt_Winters_Estacional":
        fit_full = ExponentialSmoothing(y, trend="add", seasonal="add", seasonal_periods=12, initialization_method="estimated").fit()
        residuos = fit_full.resid.dropna()
        fc_mean = fit_full.forecast(h)
        sigma = float(residuos.std(ddof=1))
        z = 1.96
        pasos = np.sqrt(np.arange(1, h + 1))
        fc_low = fc_mean - z * sigma * pasos
        fc_high = fc_mean + z * sigma * pasos
    elif ganador == "SARIMA_111_100_12":
        fit_full = SARIMAX(y, order=(1, 1, 1), seasonal_order=(1, 0, 0, 12), enforce_stationarity=False, enforce_invertibility=False).fit(disp=False)
        residuos = pd.Series(fit_full.resid).iloc[1:]
        fc_res = fit_full.get_forecast(steps=h)
        fc_mean = fc_res.predicted_mean
        ci = fc_res.conf_int(alpha=0.05)
        fc_low, fc_high = ci.iloc[:, 0], ci.iloc[:, 1]
    elif ganador == "Holt_Tendencia":
        fit_full = Holt(y, initialization_method="estimated").fit()
        residuos = fit_full.resid.dropna()
        fc_mean = fit_full.forecast(h)
        sigma = float(residuos.std(ddof=1))
        pasos = np.sqrt(np.arange(1, h + 1))
        fc_low, fc_high = fc_mean - 1.96 * sigma * pasos, fc_mean + 1.96 * sigma * pasos
    else:
        fit_full = SimpleExpSmoothing(y, initialization_method="estimated").fit()
        residuos = fit_full.resid.dropna()
        fc_mean = fit_full.forecast(h)
        sigma = float(residuos.std(ddof=1))
        pasos = np.sqrt(np.arange(1, h + 1))
        fc_low, fc_high = fc_mean - 1.96 * sigma * pasos, fc_mean + 1.96 * sigma * pasos

    lb = acorr_ljungbox(residuos, lags=[6, 12], return_df=True)
    lb_p6 = float(lb.loc[6, "lb_pvalue"])
    lb_p12 = float(lb.loc[12, "lb_pvalue"])

    # Guardar tabla de serie + pronóstico para el tablero
    hist_out = pd.DataFrame({"periodo": [d.strftime("%Y-%m") for d in y.index], "piezas_dispensadas": y.values, "tipo": "Historico"})
    fc_out = pd.DataFrame({
        "periodo": [d.strftime("%Y-%m") for d in fc_mean.index],
        "piezas_dispensadas": np.round(fc_mean.values, 1),
        "ic_95_inf": np.round(fc_low.values, 1),
        "ic_95_sup": np.round(fc_high.values, 1),
        "tipo": "Pronostico",
    })
    pd.concat([hist_out, fc_out], ignore_index=True).to_csv(res_dir / "e1_pronostico_serie.csv", index=False)

    # Gráficas limpias
    fig, ax = plt.subplots(figsize=(10, 4.5))
    ax.plot(y.index, y.values, label="Histórico (47 meses)", color="#5A1829", linewidth=2)
    ax.plot(fc_mean.index, fc_mean.values, label=f"Pronóstico {ganador}", color="#C5A059", linestyle="--", linewidth=2.2)
    ax.fill_between(fc_mean.index, fc_low.values, fc_high.values, color="#C5A059", alpha=0.22, label="Intervalo 95%")
    ax.set_title("Pronóstico mensual de piezas dispensadas (FarmaControl Observatorio)")
    ax.set_ylabel("Piezas dispensadas")
    ax.grid(alpha=0.25)
    ax.legend()
    fig.tight_layout()
    fig.savefig(res_dir / "e1_pronostico.png", dpi=140)
    plt.close(fig)

    fig_dec = dec_add.plot()
    fig_dec.set_size_inches(10, 7)
    fig_dec.tight_layout()
    fig_dec.savefig(res_dir / "e1_descomposicion.png", dpi=130)
    plt.close(fig_dec)

    salida = {
        "n_periodos_mensuales": int(len(y)),
        "periodo_inicio": y.index[0].strftime("%Y-%m"),
        "periodo_fin": y.index[-1].strftime("%Y-%m"),
        "descomposicion": {
            "elegida": modelo_desc,
            "cv_residuo_aditivo": round(cv_res_add, 5),
            "cv_residuo_multiplicativo": round(cv_res_mul, 5),
        },
        "estacionariedad_adf": {
            "nivel_stat": round(float(adf_nivel[0]), 4),
            "nivel_pvalue": round(float(adf_nivel[1]), 4),
            "diff1_stat": round(float(adf_diff1[0]), 4),
            "diff1_pvalue": round(float(adf_diff1[1]), 6),
        },
        "correlaciones": {
            "acf_diff1_lags_1_3": acf_vals[1:4],
            "pacf_diff1_lags_1_3": pacf_vals[1:4],
            "cruzada_inpc_mercancias": round(corr_inpc, 4),
            "cruzada_precipitacion_mm": round(corr_lluvia, 4),
        },
        "comparativa_modelos_prueba_6m": comparativa,
        "modelo_ganador": ganador,
        "residuos_ljung_box": {
            "pvalue_lag6": round(lb_p6, 4),
            "pvalue_lag12": round(lb_p12, 4),
            "sin_autocorrelacion_alpha_05": bool(lb_p6 > 0.05 and lb_p12 > 0.05),
        },
        "interpretacion_cliente": (
            f"Con base en 47 meses de operación simulada integrada con clima e inflación INEGI, "
            f"el modelo {ganador} (RMSE={comparativa[ganador]['RMSE']}, MAPE={comparativa[ganador]['MAPE_pct']}%) "
            f"proyecta la demanda mensual de los próximos 6 meses con banda de confianza del 95% para planear licitaciones."
        ),
    }
    (res_dir / "e1_series_tiempo.json").write_text(json.dumps(salida, indent=2, ensure_ascii=False), encoding="utf-8")
    return salida


if __name__ == "__main__":
    print(json.dumps(ejecutar(), indent=2, ensure_ascii=False))
