"""Generador determinista Bronce de operación farmacéutica tipo ERP (SIMULADO = 1, Cero PII).

Genera:
1. Serie mensual de 47 meses (2023-01 a 2026-11) por municipio y grupo terapéutico (940 filas).
2. Serie diaria de los últimos 130 días (2026-08-01 a 2026-12-08) particionada por día
   para ingesta incremental y pruebas de calidad E1-E3.

ADVERTENCIA DE TRANSPARENCIA:
Cada registro lleva `simulado=1`. Modela las reglas de negocio del ERP Farmacia (lotes FEFO,
vales por desabasto, valor comercial vs costo, grupos terapéuticos del Cuadro Básico) sin incluir
ningún dato real de pacientes, médicos, recetas o inventario privado.
"""
from __future__ import annotations

import csv
import datetime as dt
import hashlib
import math
import random
import sys
from pathlib import Path

from bitacora import registrar

RAIZ = Path(__file__).resolve().parent.parent
BRONCE_ERP = RAIZ / "data" / "bronce" / "erp_simulado"

GRUPOS = {
    "Analgesicos":        {"clave_base": "010.000.0104", "demanda_base": 42, "costo_unit": 48.0,  "precio_com": 95.0,  "tasa_desabasto": 0.045, "sens_lluvia": 0.14},
    "Antibioticos":       {"clave_base": "010.000.1954", "demanda_base": 29, "costo_unit": 115.0, "precio_com": 240.0, "tasa_desabasto": 0.095, "sens_lluvia": 0.22},
    "Antihipertensivos":  {"clave_base": "010.000.0574", "demanda_base": 55, "costo_unit": 82.0,  "precio_com": 185.0, "tasa_desabasto": 0.065, "sens_lluvia": 0.03},
    "Antidiabeticos":     {"clave_base": "010.000.1042", "demanda_base": 48, "costo_unit": 96.0,  "precio_com": 210.0, "tasa_desabasto": 0.080, "sens_lluvia": 0.02},
    "Material_Curacion":  {"clave_base": "060.066.0039", "demanda_base": 24, "costo_unit": 34.0,  "precio_com": 75.0,  "tasa_desabasto": 0.035, "sens_lluvia": 0.08},
}

MUNICIPIOS = {
    "Colima":           {"factor_demanda": 1.25, "riesgo_desabasto": 0.90, "tiempo_base_seg": 145.0},
    "Villa de Alvarez": {"factor_demanda": 1.10, "riesgo_desabasto": 0.95, "tiempo_base_seg": 138.0},
    "Manzanillo":       {"factor_demanda": 1.05, "riesgo_desabasto": 1.25, "tiempo_base_seg": 162.0},
    "Tecoman":          {"factor_demanda": 0.85, "riesgo_desabasto": 1.15, "tiempo_base_seg": 154.0},
}

COLUMNAS_DIARIAS = [
    "fecha", "periodo", "municipio", "grupo_terapeutico", "clave_cuadro_basico",
    "recetas_atendidas", "piezas_prescritas", "piezas_dispensadas", "piezas_vale_desabasto",
    "vales_emitidos", "lotes_riesgo_caducidad_60d", "tiempo_atencion_seg",
    "costo_estimado_mxn", "valor_comercial_mxn", "simulado",
]


def _rng_determinista(*partes: str) -> random.Random:
    h = hashlib.sha256("|".join(partes).encode("utf-8")).hexdigest()
    return random.Random(int(h[:16], 16))


def _cargar_clima() -> dict[str, tuple[float, float]]:
    clima_csv = RAIZ / "data" / "bronce" / "clima" / "colima_diario.csv"
    mapa: dict[str, tuple[float, float]] = {}
    if not clima_csv.exists():
        return mapa
    with clima_csv.open("r", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            try:
                t = float(row["temp_media_c"]) if row["temp_media_c"] else 25.0
                p = float(row["precipitacion_mm"]) if row["precipitacion_mm"] else 0.0
                mapa[row["fecha"]] = (t, p)
            except ValueError:
                continue
    return mapa


def _cargar_inpc_mercancias() -> dict[str, float]:
    inpc_csv = RAIZ / "data" / "bronce" / "inegi_inpc" / "inpc_mensual.csv"
    mapa: dict[str, float] = {}
    if not inpc_csv.exists():
        return mapa
    with inpc_csv.open("r", encoding="utf-8") as f:
        for row in csv.DictReader(f):
            if row["subindice"] == "Mercancías":
                mapa[row["periodo"]] = float(row["valor"])
    return mapa


def generar_fila_dia(
    fecha: dt.date,
    municipio: str,
    grupo: str,
    clima: dict[str, tuple[float, float]],
    inpc_merc: dict[str, float],
) -> dict:
    """Genera una observación diaria determinista sin PII para municipio × grupo terapéutico."""
    meta_g = GRUPOS[grupo]
    meta_m = MUNICIPIOS[municipio]
    rng = _rng_determinista("farmacias_erp", fecha.isoformat(), municipio, grupo)

    mes = fecha.month
    dia_sem = fecha.weekday()  # 0=lun .. 6=dom
    periodo = fecha.strftime("%Y-%m")

    # Estacionalidad anual (invierno/lluvias suben respiratorios y analgésicos) y efecto fin de semana
    estacion = 1.0 + 0.12 * math.cos((mes - 1) * 2 * math.pi / 12)
    _, lluvia = clima.get(fecha.isoformat(), (25.0, 0.0))
    efecto_clima = 1.0 + meta_g["sens_lluvia"] * min(lluvia / 20.0, 1.5)
    efecto_dia = 0.68 if dia_sem >= 5 else (1.14 if dia_sem in (0, 4) else 1.0)
    tendencia_anual = 1.0 + 0.035 * ((fecha - dt.date(2023, 1, 1)).days / 365.25)

    # Inflación real de Mercancías INEGI (referencia 2023-01 ≈ 134)
    inpc_val = inpc_merc.get(periodo, 145.0)
    factor_precio = inpc_val / 134.0

    esperado_recetas = (
        meta_g["demanda_base"] * meta_m["factor_demanda"] * estacion * efecto_clima * efecto_dia * tendencia_anual
    )
    recetas = max(3, int(round(rng.gauss(esperado_recetas, esperado_recetas * 0.11))))
    piezas_por_receta = rng.uniform(1.65, 2.35)
    piezas_prescritas = max(recetas, int(round(recetas * piezas_por_receta)))

    # Desabasto aumenta en fin de mes / inicio de ejercicio y según riesgo municipal
    efecto_fin_mes = 1.25 if fecha.day >= 25 else 1.0
    p_desabasto = min(0.35, meta_g["tasa_desabasto"] * meta_m["riesgo_desabasto"] * efecto_fin_mes * rng.uniform(0.75, 1.35))
    piezas_vale = int(round(piezas_prescritas * p_desabasto))
    piezas_dispensadas = max(0, piezas_prescritas - piezas_vale)
    vales = max(0, int(round(piezas_vale / 1.8))) if piezas_vale > 0 else 0

    lotes_riesgo = max(0, int(round(rng.gauss(3.2 * meta_m["riesgo_desabasto"], 1.4))))
    tiempo_seg = round(max(65.0, rng.gauss(meta_m["tiempo_base_seg"] + (18.0 if vales > 4 else 0.0), 16.0)), 1)

    costo_mxn = round(piezas_dispensadas * meta_g["costo_unit"] * factor_precio, 2)
    valor_com_mxn = round(piezas_dispensadas * meta_g["precio_com"] * factor_precio, 2)

    return {
        "fecha": fecha.isoformat(),
        "periodo": periodo,
        "municipio": municipio,
        "grupo_terapeutico": grupo,
        "clave_cuadro_basico": meta_g["clave_base"],
        "recetas_atendidas": recetas,
        "piezas_prescritas": piezas_prescritas,
        "piezas_dispensadas": piezas_dispensadas,
        "piezas_vale_desabasto": piezas_vale,
        "vales_emitidos": vales,
        "lotes_riesgo_caducidad_60d": lotes_riesgo,
        "tiempo_atencion_seg": tiempo_seg,
        "costo_estimado_mxn": costo_mxn,
        "valor_comercial_mxn": valor_com_mxn,
        "simulado": 1,
    }


def generar_historico(
    inicio_diario: dt.date = dt.date(2026, 8, 1),
    fin_diario: dt.date = dt.date(2026, 12, 8),
    inicio_mensual: dt.date = dt.date(2023, 1, 1),
    fin_mensual: dt.date = dt.date(2026, 11, 30),
    destino_dir: Path = BRONCE_ERP,
) -> int:
    """Genera archivos diarios en `diario/` y serie mensual histórica en `historico_mensual.csv`."""
    diario_dir = destino_dir / "diario"
    diario_dir.mkdir(parents=True, exist_ok=True)
    clima = _cargar_clima()
    inpc = _cargar_inpc_mercancias()

    # 1. Particiones diarias (para E3 incremental y captura programada)
    nuevos = 0
    d = inicio_diario
    while d <= fin_diario:
        p = diario_dir / f"{d.isoformat()}.csv"
        if not p.exists():
            filas = [generar_fila_dia(d, m, g, clima, inpc) for m in MUNICIPIOS for g in GRUPOS]
            with p.open("w", newline="", encoding="utf-8") as f:
                w = csv.DictWriter(f, fieldnames=COLUMNAS_DIARIAS)
                w.writeheader()
                w.writerows(filas)
            nuevos += len(filas)
        d += dt.timedelta(days=1)

    # 2. Serie histórica mensual 2023-01 a 2026-11 (47 periodos para E1 series de tiempo)
    acum: dict[tuple[str, str, str], dict] = {}
    d = inicio_mensual
    while d <= fin_mensual:
        for m in MUNICIPIOS:
            for g in GRUPOS:
                row = generar_fila_dia(d, m, g, clima, inpc)
                clave = (row["periodo"], m, g)
                if clave not in acum:
                    acum[clave] = {
                        "periodo": row["periodo"],
                        "municipio": m,
                        "grupo_terapeutico": g,
                        "clave_cuadro_basico": row["clave_cuadro_basico"],
                        "dias_operados": 0,
                        "recetas_atendidas": 0,
                        "piezas_prescritas": 0,
                        "piezas_dispensadas": 0,
                        "piezas_vale_desabasto": 0,
                        "vales_emitidos": 0,
                        "costo_estimado_mxn": 0.0,
                        "valor_comercial_mxn": 0.0,
                        "_sum_tiempo": 0.0,
                        "simulado": 1,
                    }
                acc = acum[clave]
                acc["dias_operados"] += 1
                acc["recetas_atendidas"] += row["recetas_atendidas"]
                acc["piezas_prescritas"] += row["piezas_prescritas"]
                acc["piezas_dispensadas"] += row["piezas_dispensadas"]
                acc["piezas_vale_desabasto"] += row["piezas_vale_desabasto"]
                acc["vales_emitidos"] += row["vales_emitidos"]
                acc["costo_estimado_mxn"] += row["costo_estimado_mxn"]
                acc["valor_comercial_mxn"] += row["valor_comercial_mxn"]
                acc["_sum_tiempo"] += row["tiempo_atencion_seg"]
        d += dt.timedelta(days=1)

    hist_path = destino_dir / "historico_mensual.csv"
    cols_m = [
        "periodo", "municipio", "grupo_terapeutico", "clave_cuadro_basico", "dias_operados",
        "recetas_atendidas", "piezas_prescritas", "piezas_dispensadas", "piezas_vale_desabasto",
        "vales_emitidos", "tasa_abasto_pct", "tiempo_atencion_medio_seg",
        "costo_estimado_mxn", "valor_comercial_mxn", "simulado",
    ]
    with hist_path.open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=cols_m)
        w.writeheader()
        for clave in sorted(acum):
            acc = acum[clave]
            presc = acc["piezas_prescritas"] or 1
            w.writerow(
                {
                    "periodo": acc["periodo"],
                    "municipio": acc["municipio"],
                    "grupo_terapeutico": acc["grupo_terapeutico"],
                    "clave_cuadro_basico": acc["clave_cuadro_basico"],
                    "dias_operados": acc["dias_operados"],
                    "recetas_atendidas": acc["recetas_atendidas"],
                    "piezas_prescritas": acc["piezas_prescritas"],
                    "piezas_dispensadas": acc["piezas_dispensadas"],
                    "piezas_vale_desabasto": acc["piezas_vale_desabasto"],
                    "vales_emitidos": acc["vales_emitidos"],
                    "tasa_abasto_pct": round(100.0 * acc["piezas_dispensadas"] / presc, 2),
                    "tiempo_atencion_medio_seg": round(acc["_sum_tiempo"] / acc["dias_operados"], 2),
                    "costo_estimado_mxn": round(acc["costo_estimado_mxn"], 2),
                    "valor_comercial_mxn": round(acc["valor_comercial_mxn"], 2),
                    "simulado": 1,
                }
            )
    return nuevos if nuevos > 0 else len(acum)


if __name__ == "__main__":
    if "--test" in sys.argv:
        f1 = generar_fila_dia(dt.date(2026, 11, 15), "Colima", "Analgesicos", {}, {})
        f2 = generar_fila_dia(dt.date(2026, 11, 15), "Colima", "Analgesicos", {}, {})
        assert f1 == f2 and f1["simulado"] == 1
        print("ok")
    else:
        n = registrar("erp_simulado", generar_historico)
        print(f"erp_simulado: {n} registros")
