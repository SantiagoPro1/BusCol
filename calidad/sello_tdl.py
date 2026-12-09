"""Verificador automático del Sello TDL (Trusted Data Lab).

Evalúa los 6 umbrales mínimos del proyecto integrador:
1. Disponibilidad medida de la captura >= 95%
2. Completitud de la Capa Oro (ISO/IEC 25012) >= 95%
3. Cobertura real de líneas medida con pytest-cov (calidad/coverage.json) >= 60%
4. Secretos expuestos y PII en el repositorio == 0
5. Hallazgos críticos de auditoría abiertos == 0
6. Reproducibilidad verificable (integridad real SHA-256 de dataset/)
"""
from __future__ import annotations

import csv
import hashlib
import json
import re
from pathlib import Path

import pandas as pd

RAIZ = Path(__file__).resolve().parent.parent
PATRONES_SECRETOS = [
    re.compile(r"Password\s*=\s*[^;\"'\s]{4,}", re.I),
    re.compile(r"BEGIN\s+(RSA|OPENSSH|PRIVATE)\s+KEY"),
    re.compile(r"ghp_[A-Za-z0-9]{20,}"),
    re.compile(r"sk-[A-Za-z0-9]{20,}"),
]

def etiqueta_osm_segura(est: dict) -> bool:
    return (
        est.get("nombre") == f"Establecimiento {est.get('categoria')} ({est.get('municipio')})"
        and est.get("operador") == "No especificado"
    )


def evaluar_sello(raiz: Path = RAIZ) -> dict:
    # 1. Disponibilidad en bitácora
    bitacora = raiz / "data" / "bronce" / "bitacora.csv"
    with bitacora.open("r", encoding="utf-8") as f:
        rows = list(csv.DictReader(f))
    total_corridas = len(rows)
    ok_corridas = sum(1 for r in rows if r["estado"] == "ok")
    disponibilidad = round(100.0 * ok_corridas / max(total_corridas, 1), 2)

    # 2. Completitud de Capa Oro (ISO/IEC 25012)
    df_oro = pd.read_csv(raiz / "data" / "oro" / "serie_mensual_oro.csv")
    completitud = round(100.0 * (1.0 - float(df_oro.isna().sum().sum()) / max(df_oro.size, 1)), 2)

    # 3. Cobertura real de líneas medida por pytest-cov
    cov_file = raiz / "calidad" / "coverage.json"
    cobertura_real = 0.0
    if cov_file.exists():
        cov_data = json.loads(cov_file.read_text(encoding="utf-8"))
        cobertura_real = round(float(cov_data.get("totals", {}).get("percent_covered", 0.0)), 2)

    # 4. Escaneo de secretos expuestos y PII nominal en OSM/dataset
    secretos = 0
    for ext in ("*.py", "*.md", "*.yml", "*.json", "*.csv"):
        for p in raiz.rglob(ext):
            if ".venv" in p.parts or ".git" in p.parts or p.name == "coverage.json":
                continue
            txt = p.read_text(encoding="utf-8", errors="ignore")
            if any(pat.search(txt) for pat in PATRONES_SECRETOS):
                secretos += 1

    pii_osm = 0
    for p in (raiz / "data" / "bronce" / "farmacias_osm").glob("*.json"):
        doc = json.loads(p.read_text(encoding="utf-8"))
        for est in doc.get("establecimientos", []):
            if not etiqueta_osm_segura(est):
                pii_osm += 1
    for p in (raiz / "dataset").glob("*.geojson"):
        for feature in json.loads(p.read_text(encoding="utf-8")).get("features", []):
            if not etiqueta_osm_segura(feature["properties"]):
                pii_osm += 1

    # 5. Hallazgos críticos abiertos en auditoría
    aud_txt = (raiz / "calidad" / "auditoria_cruzada.md").read_text(encoding="utf-8")
    m_crit = re.search(r"Hallazgos críticos abiertos:\*\*\s*\*\*(\d+)\*\*", aud_txt)
    criticos_abiertos = int(m_crit.group(1)) if m_crit else 99

    # 6. Integridad verificable de dataset/ (SHA256SUMS.txt)
    sums_path = raiz / "dataset" / "SHA256SUMS.txt"
    reproducible = False
    if sums_path.exists() and (raiz / "requirements.txt").exists():
        lines = [ln.strip() for ln in sums_path.read_text(encoding="utf-8").splitlines() if ln.strip()]
        reproducible = bool(lines) and all(
            hashlib.sha256((raiz / "dataset" / ln.split()[1]).read_bytes()).hexdigest() == ln.split()[0]
            for ln in lines
        )

    criterios = {
        "disponibilidad_captura_pct": {"valor": disponibilidad, "umbral": ">= 95%", "cumple": disponibilidad >= 95.0},
        "completitud_oro_pct": {"valor": completitud, "umbral": ">= 95%", "cumple": completitud >= 95.0},
        "cobertura_pruebas_pct": {"valor": cobertura_real, "umbral": ">= 60%", "cumple": cobertura_real >= 60.0},
        "secretos_expuestos": {"valor": secretos, "umbral": "0", "cumple": secretos == 0},
        "cero_pii_osm": {"valor": pii_osm, "umbral": "0", "cumple": pii_osm == 0},
        "hallazgos_criticos_abiertos": {"valor": criticos_abiertos, "umbral": "0", "cumple": criticos_abiertos == 0},
        "reproducibilidad_sha256": {"valor": reproducible, "umbral": "True", "cumple": bool(reproducible)},
    }
    aprobado = all(c["cumple"] for c in criterios.values())
    res = {"sello_tdl_otorgado": aprobado, "criterios": criterios}
    (raiz / "calidad" / "sello_tdl_evidencia.json").write_text(json.dumps(res, indent=2, ensure_ascii=False), encoding="utf-8")
    return res


if __name__ == "__main__":
    import sys

    resultado = evaluar_sello()
    print(json.dumps(resultado, indent=2, ensure_ascii=False))
    if "--strict" in sys.argv and not resultado["sello_tdl_otorgado"]:
        sys.exit(1)
