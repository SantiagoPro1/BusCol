"""Extractor Bronce: serie diaria real de clima de Colima vía Open-Meteo Archive API (sin llave).

Provee temperatura media y precipitación diaria desde 2023-01-01 (>=46 meses reales) como
covariable ambiental para analizar estacionalidad respiratoria y demanda farmacéutica.
"""
from __future__ import annotations

import csv
import datetime as dt
import json
import sys
from pathlib import Path

from base import ExtractorEtico
from bitacora import registrar

RAIZ = Path(__file__).resolve().parent.parent
BRONCE_DIR = RAIZ / "data" / "bronce" / "clima"
URL_BASE = "https://archive-api.open-meteo.com/v1/archive"
LAT_COLIMA = 19.2433
LON_COLIMA = -103.7250


def guardar_respuesta(payload: dict, url_consulta: str, destino_dir: Path = BRONCE_DIR) -> int:
    """Guarda JSON crudo y CSV diario normalizado en Capa Bronce."""
    destino_dir.mkdir(parents=True, exist_ok=True)
    ahora = dt.datetime.now(dt.UTC).isoformat(timespec="seconds")

    raw_doc = {
        "fuente": "Open-Meteo Historical Weather API (ERA5/reanalysis)",
        "url": url_consulta,
        "licencia": "CC BY 4.0 (Open-Meteo)",
        "capturado_utc": ahora,
        "ubicacion": {"municipio_ref": "Colima", "lat": LAT_COLIMA, "lon": LON_COLIMA},
        "respuesta": payload,
    }
    (destino_dir / "colima_diario.json").write_text(
        json.dumps(raw_doc, ensure_ascii=False), encoding="utf-8"
    )

    daily = payload["daily"]
    fechas = daily["time"]
    temps = daily["temperature_2m_mean"]
    lluvias = daily["precipitation_sum"]

    csv_path = destino_dir / "colima_diario.csv"
    with csv_path.open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["fecha", "periodo", "temp_media_c", "precipitacion_mm", "fuente", "simulado"])
        for fecha, t, p in zip(fechas, temps, lluvias):
            if t is None and p is None:
                continue
            w.writerow([fecha, fecha[:7], t if t is not None else "", p if p is not None else 0.0, "Open-Meteo", 0])
    return len(fechas)


def main() -> int:
    hoy = dt.datetime.now(dt.UTC).date()
    # Open-Meteo archive suele tener rezago de ~5 días en reanálisis definitivo
    fin = min(hoy - dt.timedelta(days=5), dt.date(2026, 12, 4))
    url = (
        f"{URL_BASE}?latitude={LAT_COLIMA}&longitude={LON_COLIMA}"
        f"&start_date=2023-01-01&end_date={fin.isoformat()}"
        "&daily=temperature_2m_mean,precipitation_sum&timezone=America%2FMexico_City"
    )
    cliente = ExtractorEtico(pausa=1.5)
    try:
        resp = cliente.get(url, intentos=3, respetar_robots=False)
        return guardar_respuesta(resp.json(), url, BRONCE_DIR)
    except Exception:
        raw_local = BRONCE_DIR / "colima_diario.json"
        if raw_local.exists():
            doc = json.loads(raw_local.read_text(encoding="utf-8"))
            return len(doc.get("respuesta", {}).get("daily", {}).get("time", []))
        raise


if __name__ == "__main__":
    if "--test" in sys.argv:
        ejemplo = {
            "daily": {
                "time": ["2026-11-01", "2026-11-02"],
                "temperature_2m_mean": [24.5, 25.1],
                "precipitation_sum": [0.0, 2.4],
            }
        }
        import tempfile

        with tempfile.TemporaryDirectory() as tmp:
            n = guardar_respuesta(ejemplo, "http://test", Path(tmp))
            assert n == 2
        print("ok")
    else:
        n = registrar("clima_colima", main)
        print(f"clima_colima: {n} días")
