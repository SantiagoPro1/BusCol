"""Pruebas integrales de laboratorio estadístico, Sello TDL y sintaxis del tablero."""
from __future__ import annotations

import json
import py_compile
import sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RAIZ / "calidad"))

import sello_tdl  # noqa: E402


def test_artefactos_estadisticos_e1_e2_e3_validos():
    e1 = json.loads((RAIZ / "laboratorio" / "resultados" / "e1_series_tiempo.json").read_text(encoding="utf-8"))
    assert e1["n_periodos_mensuales"] >= 36
    assert e1["modelo_ganador"] in e1["comparativa_modelos_prueba_6m"]
    assert e1["residuos_ljung_box"]["sin_autocorrelacion_alpha_05"] is True

    e2 = json.loads((RAIZ / "laboratorio" / "resultados" / "e2_experimento.json").read_text(encoding="utf-8"))
    assert e2["diseno_2k3"]["corridas_totales"] == 24
    assert e2["completo_vs_fraccionado_2_4"]["ahorro_corridas_pct"] == 50.0

    e3 = json.loads((RAIZ / "laboratorio" / "resultados" / "e3_multivariado.json").read_text(encoding="utf-8"))
    assert len(e3["variables"]) >= 5
    assert e3["manova"]["grupo_terapeutico"]["wilks_pvalue"] < 0.05


def test_sello_tdl_criterios_base_sin_fallos():
    res = sello_tdl.evaluar_sello(RAIZ)
    for clave in (
        "disponibilidad_captura_pct",
        "completitud_oro_pct",
        "secretos_expuestos",
        "cero_pii_osm",
        "hallazgos_criticos_abiertos",
        "reproducibilidad_sha256",
    ):
        assert res["criterios"][clave]["cumple"] is True, f"Fallo en {clave}: {res['criterios'][clave]}"


def test_tablero_streamlit_compila():
    py_compile.compile(str(RAIZ / "tablero" / "app.py"), doraise=True)
