"""Pruebas de trazabilidad E2, cobertura >=36 periodos por grupo, Cero PII e integridad SHA-256."""
from __future__ import annotations

import hashlib
import json
from pathlib import Path

import pandas as pd

RAIZ = Path(__file__).resolve().parent.parent


def test_serie_historica_minimo_36_periodos_por_grupo():
    df = pd.read_csv(RAIZ / "data" / "oro" / "serie_mensual_oro.csv")
    conteos = df.groupby("grupo_terapeutico")["periodo"].nunique()
    assert len(conteos) >= 3
    assert (conteos >= 36).all(), f"Grupos con menos de 36 periodos: {conteos.to_dict()}"


def test_cero_pii_en_oro_y_dataset():
    prohibidas = {"nombre_paciente", "curp", "carnet", "telefono", "phone", "email", "correo", "cedula_medico"}
    archivos = list((RAIZ / "data" / "oro").glob("*.csv")) + list((RAIZ / "dataset").glob("*.csv"))
    assert len(archivos) >= 4
    for p in archivos:
        cols = {c.lower() for c in pd.read_csv(p, nrows=5).columns}
        assert not (cols & prohibidas), f"Columna prohibida en {p}: {cols & prohibidas}"

    geo = json.loads((RAIZ / "dataset" / "establecimientos_salud_colima.geojson").read_text(encoding="utf-8"))
    for feat in geo["features"]:
        props = {k.lower() for k in feat["properties"]}
        assert not (props & prohibidas)
        est = feat["properties"]
        assert est["nombre"] == f"Establecimiento {est['categoria']} ({est['municipio']})"
        assert est["operador"] == "No especificado"

    for p_osm in (RAIZ / "data" / "bronce" / "farmacias_osm").glob("*.json"):
        doc = json.loads(p_osm.read_text(encoding="utf-8"))
        for est in doc.get("establecimientos", []):
            assert est["nombre"] == f"Establecimiento {est['categoria']} ({est['municipio']})"
            assert est["operador"] == "No especificado"


def test_sha256_dataset_publicado_integro():
    ds = RAIZ / "dataset"
    sums_lines = (ds / "SHA256SUMS.txt").read_text(encoding="utf-8").strip().splitlines()
    assert len(sums_lines) >= 5
    for line in sums_lines:
        esperado, nombre = line.split()
        actual = hashlib.sha256((ds / nombre).read_bytes()).hexdigest()
        assert actual == esperado, f"Hash distinto en {nombre}"
