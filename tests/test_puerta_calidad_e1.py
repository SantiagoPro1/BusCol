"""Pruebas de la Puerta de Calidad E1 (Pandera + Cuarentena) y serie >= 36 periodos."""
from __future__ import annotations

import sys
from pathlib import Path

import pandas as pd
import pytest

RAIZ = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RAIZ / "pipeline"))

import e1_limpieza as e1  # noqa: E402


def _fila_valida(**overrides) -> dict:
    base = {
        "periodo": "2026-11",
        "municipio": "Colima",
        "grupo_terapeutico": "Analgesicos",
        "recetas_atendidas": 50,
        "piezas_prescritas": 100,
        "piezas_dispensadas": 95,
        "piezas_vale_desabasto": 5,
        "tasa_abasto_pct": 95.0,
        "tiempo_atencion_medio_seg": 140.0,
        "costo_estimado_mxn": 4000.0,
        "valor_comercial_mxn": 8000.0,
        "inpc_general": 140.0,
        "inpc_mercancias": 142.0,
        "temp_media_c": 25.0,
        "precipitacion_mm_mes": 12.0,
        "simulado": 1,
    }
    base.update(overrides)
    return base


def test_puerta_calidad_aisla_rechazos_con_motivo(tmp_path):
    df = pd.DataFrame([
        _fila_valida(),
        _fila_valida(municipio="Colima", grupo_terapeutico="Antibioticos", piezas_dispensadas=150),
        _fila_valida(municipio="Colima", grupo_terapeutico="Analgesicos"),  # duplicado
    ])
    val, rej = e1.puerta_calidad_pandera(df, tmp_path)
    assert len(val) == 1
    assert len(rej) == 2
    assert (tmp_path / "e1_rechazos.csv").exists()
    motivos = " ".join(rej["motivo_rechazo"].tolist())
    assert "dispensadas_fuera_de_rango" in motivos
    assert "duplicado_periodo_municipio_grupo" in motivos


def test_puerta_calidad_rechaza_columna_pii(tmp_path):
    df = pd.DataFrame([_fila_valida(curp="XXXX000000XXXXXX00")])
    with pytest.raises(ValueError, match="PII"):
        e1.puerta_calidad_pandera(df, tmp_path)


def test_e1_limpieza_ejecutar_completo(tmp_path):
    import shutil
    for sub in ("data/bronce/erp_simulado/historico_mensual.csv", "data/bronce/inegi_inpc/inpc_mensual.csv", "data/bronce/clima/colima_diario.csv"):
        dst = tmp_path / sub
        dst.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(RAIZ / sub, dst)
    diario_dst = tmp_path / "data/bronce/erp_simulado/diario"
    diario_dst.mkdir(parents=True, exist_ok=True)
    for f in sorted((RAIZ / "data/bronce/erp_simulado/diario").glob("*.csv"))[-3:]:
        shutil.copy2(f, diario_dst / f.name)

    rep = e1.ejecutar(tmp_path)
    assert rep["periodos_mensuales"] >= 36
    assert rep["filas_cuarentena"] == 0
    assert (tmp_path / "data/oro/serie_mensual_oro.csv").exists()
