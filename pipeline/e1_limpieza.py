"""Pipeline E1: Limpieza estadística, integración de fuentes y Puerta de Calidad automática (Pandera).

Transforma Bronce → Plata → Oro para la serie histórica mensual (47 periodos, 2023-01 a 2026-11)
y registra cualquier fila rechazada en data/cuarentena/e1_rechazos.csv con motivo explícito.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import pandas as pd
import pandera.pandas as pa
from pandera.errors import SchemaErrors
from sklearn.ensemble import IsolationForest

RAIZ = Path(__file__).resolve().parent.parent

JERARQUIA_TERAPEUTICA = {
    "Analgesicos": "Cuadro Basico · Primer Nivel",
    "Antibioticos": "Cuadro Basico · Control Antimicrobiano",
    "Antihipertensivos": "Cuadro Basico · Cronicos Cardiovasculares",
    "Antidiabeticos": "Cuadro Basico · Cronicos Metabolicos",
    "Material_Curacion": "Insumos Medicos · Curacion",
}

COLUMNAS_PII_PROHIBIDAS = {
    "nombre_paciente", "curp", "carnet", "telefono", "celular", "correo", "email",
    "cedula_medico", "nombre_medico", "folio_receta_personal",
}

ESQUEMA_MENSUAL_PLATA = pa.DataFrameSchema(
    {
        "periodo": pa.Column(str, pa.Check.str_matches(r"^\d{4}-\d{2}$"), nullable=False),
        "municipio": pa.Column(str, pa.Check.isin(["Colima", "Villa de Alvarez", "Manzanillo", "Tecoman"]), nullable=False),
        "grupo_terapeutico": pa.Column(str, pa.Check.isin(list(JERARQUIA_TERAPEUTICA.keys())), nullable=False),
        "recetas_atendidas": pa.Column(int, pa.Check.ge(1), nullable=False),
        "piezas_prescritas": pa.Column(int, pa.Check.ge(1), nullable=False),
        "piezas_dispensadas": pa.Column(int, pa.Check.ge(0), nullable=False),
        "piezas_vale_desabasto": pa.Column(int, pa.Check.ge(0), nullable=False),
        "tasa_abasto_pct": pa.Column(float, pa.Check.in_range(0.0, 100.0), nullable=False),
        "tiempo_atencion_medio_seg": pa.Column(float, pa.Check.in_range(10.0, 1800.0), nullable=False),
        "costo_estimado_mxn": pa.Column(float, pa.Check.ge(0.0), nullable=False),
        "valor_comercial_mxn": pa.Column(float, pa.Check.ge(0.0), nullable=False),
        "inpc_general": pa.Column(float, pa.Check.gt(0.0), nullable=False),
        "inpc_mercancias": pa.Column(float, pa.Check.gt(0.0), nullable=False),
        "temp_media_c": pa.Column(float, pa.Check.in_range(5.0, 45.0), nullable=False),
        "precipitacion_mm_mes": pa.Column(float, pa.Check.ge(0.0), nullable=False),
        "simulado": pa.Column(int, pa.Check.eq(1), nullable=False),
    },
    checks=[
        pa.Check(lambda df: (df["piezas_dispensadas"] <= df["piezas_prescritas"]).all(), error="dispensadas_superan_prescritas"),
        pa.Check(lambda df: (df["valor_comercial_mxn"] >= df["costo_estimado_mxn"]).all(), error="valor_menor_a_costo"),
    ],
    unique=["periodo", "municipio", "grupo_terapeutico"],
    coerce=True,
)


def puerta_calidad_pandera(df: pd.DataFrame, cuarentena_dir: Path) -> tuple[pd.DataFrame, pd.DataFrame]:
    """Valida el DataFrame contra Pandera + reglas de negocio y envía rechazos a cuarentena."""
    cuarentena_dir.mkdir(parents=True, exist_ok=True)
    prohibidas = COLUMNAS_PII_PROHIBIDAS.intersection(set(df.columns))
    if prohibidas:
        raise ValueError(f"Se detectaron columnas PII prohibidas: {sorted(prohibidas)}")

    rechazos_idx: dict[int, list[str]] = {}

    # Reglas por fila determinísticas para aislar registros individuales con motivo exacto
    for idx, row in df.iterrows():
        motivos = []
        if pd.isna(row.get("periodo")) or not isinstance(row.get("periodo"), str) or len(str(row.get("periodo"))) != 7:
            motivos.append("periodo_invalido")
        if row.get("municipio") not in ("Colima", "Villa de Alvarez", "Manzanillo", "Tecoman"):
            motivos.append("municipio_desconocido")
        if row.get("grupo_terapeutico") not in JERARQUIA_TERAPEUTICA:
            motivos.append("grupo_desconocido")
        try:
            presc = int(row.get("piezas_prescritas", -1))
            disp = int(row.get("piezas_dispensadas", -1))
            if presc < 1 or disp < 0 or disp > presc:
                motivos.append("dispensadas_fuera_de_rango")
        except (TypeError, ValueError):
            motivos.append("piezas_no_numericas")
        try:
            tasa = float(row.get("tasa_abasto_pct", -1))
            if not (0.0 <= tasa <= 100.0):
                motivos.append("tasa_abasto_fuera_de_rango")
        except (TypeError, ValueError):
            motivos.append("tasa_no_numerica")
        if int(row.get("simulado", -1)) != 1:
            motivos.append("bandera_simulado_faltante")
        if motivos:
            rechazos_idx[idx] = motivos

    dups = df.duplicated(subset=["periodo", "municipio", "grupo_terapeutico"], keep="first")
    for idx in df[dups].index:
        rechazos_idx.setdefault(idx, []).append("duplicado_periodo_municipio_grupo")

    if rechazos_idx:
        rechazos = df.loc[sorted(rechazos_idx)].copy()
        rechazos["motivo_rechazo"] = [";".join(rechazos_idx[i]) for i in rechazos.index]
        validos = df.drop(index=sorted(rechazos_idx)).copy()
    else:
        rechazos = pd.DataFrame(columns=list(df.columns) + ["motivo_rechazo"])
        validos = df.copy()

    # Validación final formal con Pandera sobre los registros limpios
    try:
        validos = ESQUEMA_MENSUAL_PLATA.validate(validos, lazy=True)
    except SchemaErrors as err:
        bad_indices = sorted({i for i in err.failure_cases["index"].dropna().astype(int).tolist() if i in validos.index})
        extra_rej = validos.loc[bad_indices].copy()
        extra_rej["motivo_rechazo"] = "pandera_schema_violation"
        rechazos = pd.concat([rechazos, extra_rej], ignore_index=True)
        validos = validos.drop(index=bad_indices).copy()
        validos = ESQUEMA_MENSUAL_PLATA.validate(validos)

    rechazos.to_csv(cuarentena_dir / "e1_rechazos.csv", index=False, encoding="utf-8")
    return validos, rechazos


def ejecutar(raiz: Path = RAIZ) -> dict:
    """Ejecuta el pipeline completo E1 de limpieza, integración y validación."""
    bronce = raiz / "data" / "bronce"
    plata = raiz / "data" / "plata"
    oro = raiz / "data" / "oro"
    cuarentena = raiz / "data" / "cuarentena"
    for d in (plata, oro, cuarentena):
        d.mkdir(parents=True, exist_ok=True)

    erp_m = pd.read_csv(bronce / "erp_simulado" / "historico_mensual.csv")
    inpc = pd.read_csv(bronce / "inegi_inpc" / "inpc_mensual.csv")
    clima = pd.read_csv(bronce / "clima" / "colima_diario.csv")

    # 1. Diagnóstico y tratamiento de valores faltantes en clima diario (interpolación temporal)
    nulos_clima_antes = int(clima[["temp_media_c", "precipitacion_mm"]].isna().sum().sum())
    clima["temp_media_c"] = pd.to_numeric(clima["temp_media_c"], errors="coerce").interpolate(method="linear").bfill().ffill()
    clima["precipitacion_mm"] = pd.to_numeric(clima["precipitacion_mm"], errors="coerce").fillna(0.0)
    clima_mensual = (
        clima.groupby("periodo", as_index=False)
        .agg(temp_media_c=("temp_media_c", "mean"), precipitacion_mm_mes=("precipitacion_mm", "sum"))
    )
    clima_mensual["temp_media_c"] = clima_mensual["temp_media_c"].round(2)
    clima_mensual["precipitacion_mm_mes"] = clima_mensual["precipitacion_mm_mes"].round(2)

    # 2. Pivoteo limpio de INEGI INPC mensual (desde 2023-01)
    inpc_piv = (
        inpc[inpc["periodo"] >= "2023-01"]
        .pivot_table(index="periodo", columns="subindice", values="valor", aggfunc="first")
        .reset_index()
    )
    inpc_piv = inpc_piv.rename(columns={
        "Precios al Consumidor (INPC)": "inpc_general",
        "Mercancías": "inpc_mercancias",
        "Servicios": "inpc_servicios",
    })
    inpc_sel = inpc_piv[["periodo", "inpc_general", "inpc_mercancias", "inpc_servicios"]].copy()
    inpc_sel.to_parquet(plata / "inpc_mensual.parquet", index=False)

    # 3. Integración de fuentes (ERP + INPC + Clima)
    integrado = erp_m.merge(inpc_sel[["periodo", "inpc_general", "inpc_mercancias"]], on="periodo", how="left")
    integrado = integrado.merge(clima_mensual, on="periodo", how="left")
    integrado["inpc_general"] = integrado["inpc_general"].ffill().round(4)
    integrado["inpc_mercancias"] = integrado["inpc_mercancias"].ffill().round(4)
    integrado["temp_media_c"] = integrado["temp_media_c"].ffill().round(2)
    integrado["precipitacion_mm_mes"] = integrado["precipitacion_mm_mes"].fillna(0.0).round(2)

    # 4. Puerta de calidad automática (Pandera + cuarentena)
    validos, rechazos = puerta_calidad_pandera(integrado, cuarentena)

    # 5. Detección de atípicos comparativa (IQR, Z-score robusto y Isolation Forest) — se marcan, NO se borran
    serie = validos["piezas_prescritas"].astype(float)
    q1, q3 = serie.quantile(0.25), serie.quantile(0.75)
    iqr = q3 - q1
    validos["atipico_iqr"] = ((serie < q1 - 1.5 * iqr) | (serie > q3 + 1.5 * iqr)).astype(int)

    med = serie.median()
    mad = (serie - med).abs().median() or 1.0
    z_rob = 0.6745 * (serie - med) / mad
    validos["z_robusto_piezas"] = z_rob.round(3)
    validos["atipico_z_robusto"] = (z_rob.abs() > 3.5).astype(int)

    iso = IsolationForest(contamination=0.03, random_state=42)
    preds = iso.fit_predict(validos[["piezas_prescritas", "tasa_abasto_pct", "tiempo_atencion_medio_seg"]])
    validos["atipico_isolation_forest"] = (preds == -1).astype(int)

    # 6. Normalización Min-Max y Estandarización Z-score
    pmin, pmax = serie.min(), serie.max()
    validos["piezas_minmax"] = ((serie - pmin) / (pmax - pmin if pmax > pmin else 1.0)).round(4)
    validos["piezas_zscore"] = ((serie - serie.mean()) / (serie.std(ddof=0) or 1.0)).round(4)

    # 7. Discretización y jerarquías conceptuales
    validos["nivel_abasto"] = pd.cut(
        validos["tasa_abasto_pct"],
        bins=[-0.1, 88.0, 94.0, 100.1],
        labels=["Critico (<88%)", "Alerta (88-94%)", "Optimo (>94%)"],
    ).astype(str)
    validos["macro_categoria"] = validos["grupo_terapeutico"].map(JERARQUIA_TERAPEUTICA)
    validos["entidad"] = "Colima"

    validos.to_parquet(plata / "erp_mensual_integrado.parquet", index=False)

    # 8. Capa Oro mensual agregada por periodo y grupo (reducción de 940 filas municipio×grupo → 235 filas periodo×grupo)
    oro_mensual = (
        validos.groupby(["periodo", "grupo_terapeutico", "macro_categoria"], as_index=False)
        .agg(
            recetas_atendidas=("recetas_atendidas", "sum"),
            piezas_prescritas=("piezas_prescritas", "sum"),
            piezas_dispensadas=("piezas_dispensadas", "sum"),
            vales_emitidos=("vales_emitidos", "sum"),
            tasa_abasto_pct=("tasa_abasto_pct", "mean"),
            tiempo_atencion_medio_seg=("tiempo_atencion_medio_seg", "mean"),
            costo_estimado_mxn=("costo_estimado_mxn", "sum"),
            valor_comercial_mxn=("valor_comercial_mxn", "sum"),
            inpc_general=("inpc_general", "first"),
            inpc_mercancias=("inpc_mercancias", "first"),
            temp_media_c=("temp_media_c", "first"),
            precipitacion_mm_mes=("precipitacion_mm_mes", "first"),
            simulado=("simulado", "first"),
        )
    )
    oro_mensual["tasa_abasto_pct"] = oro_mensual["tasa_abasto_pct"].round(2)
    oro_mensual["tiempo_atencion_medio_seg"] = oro_mensual["tiempo_atencion_medio_seg"].round(2)
    oro_mensual.to_parquet(oro / "serie_mensual_oro.parquet", index=False)
    oro_mensual.to_csv(oro / "serie_mensual_oro.csv", index=False)

    # Reducción de datos medida (diario → mensual integrado)
    diarios_files = list((bronce / "erp_simulado" / "diario").glob("*.csv"))
    filas_bronce_diario = sum(sum(1 for _ in f.open(encoding="utf-8")) - 1 for f in diarios_files)
    reporte = {
        "periodos_mensuales": int(validos["periodo"].nunique()),
        "filas_erp_mensual_entrada": int(len(integrado)),
        "filas_plata_validas": int(len(validos)),
        "filas_cuarentena": int(len(rechazos)),
        "filas_oro_agregado": int(len(oro_mensual)),
        "reduccion_oro_pct": round(100.0 * (1.0 - len(oro_mensual) / max(len(integrado), 1)), 2),
        "nulos_clima_imputados": nulos_clima_antes,
        "atipicos_iqr": int(validos["atipico_iqr"].sum()),
        "atipicos_z_robusto": int(validos["atipico_z_robusto"].sum()),
        "atipicos_isolation_forest": int(validos["atipico_isolation_forest"].sum()),
        "archivos_diarios_bronce": len(diarios_files),
        "filas_diarias_bronce": filas_bronce_diario,
    }
    (oro / "e1_limpieza_reporte.json").write_text(json.dumps(reporte, indent=2, ensure_ascii=False), encoding="utf-8")
    return reporte


if __name__ == "__main__":
    if "--test" in sys.argv:
        df_bad = pd.DataFrame([
            {
                "periodo": "2026-11", "municipio": "Colima", "grupo_terapeutico": "Analgesicos",
                "recetas_atendidas": 10, "piezas_prescritas": 20, "piezas_dispensadas": 25,
                "piezas_vale_desabasto": 0, "tasa_abasto_pct": 95.0, "tiempo_atencion_medio_seg": 120.0,
                "costo_estimado_mxn": 100.0, "valor_comercial_mxn": 200.0,
                "inpc_general": 135.0, "inpc_mercancias": 136.0, "temp_media_c": 25.0,
                "precipitacion_mm_mes": 10.0, "simulado": 1,
            }
        ])
        import tempfile
        with tempfile.TemporaryDirectory() as tmp:
            val, rej = puerta_calidad_pandera(df_bad, Path(tmp))
            assert len(val) == 0 and len(rej) == 1
            assert "dispensadas_fuera_de_rango" in rej["motivo_rechazo"].iloc[0]
        print("ok")
    else:
        res = ejecutar()
        print(json.dumps(res, indent=2, ensure_ascii=False))
