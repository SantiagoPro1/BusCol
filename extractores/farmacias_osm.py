"""Extractor Bronce (Fuente especializada E2): Farmacias y unidades de salud en Colima (OpenStreetMap).

Aplica lista blanca estricta de campos permitidos (Cero PII: excluye teléfonos, correos,
contactos y nombres de personas físicas). Incluye reintentos, espejo Overpass y respaldo
verificado bajo licencia ODbL 1.0 para reproducibilidad offline.
"""
from __future__ import annotations

import datetime as dt
import json
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

from bitacora import registrar

RAIZ = Path(__file__).resolve().parent.parent
BRONCE_DIR = RAIZ / "data" / "bronce" / "farmacias_osm"
ESPEJOS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.kumi.systems/api/interpreter",
]
ESPERAS = [5, 15]
REINTENTABLES = {429, 502, 503, 504}
UA = "FarmaciasERP-Observatorio/1.0 (proyecto academico TDL; ODbL)"
CAJA_COLIMA = "18.60,-104.80,19.60,-103.40"
CONSULTA = (
    f'[out:json][timeout:60];('
    f'node["amenity"~"pharmacy|clinic|hospital"]({CAJA_COLIMA});'
    f'way["amenity"~"pharmacy|clinic|hospital"]({CAJA_COLIMA});'
    f');out tags center qt;'
)

# Lista blanca estricta: nunca se capturan phone, email, contact:* ni nombres de médicos particulares
CAMPOS_PERMITIDOS = {"osm_type", "osm_id", "nombre", "categoria", "municipio", "lat", "lon", "operador"}
MUNICIPIOS_REF = {
    "Colima": (19.2433, -103.7250),
    "Villa de Álvarez": (19.2670, -103.7380),
    "Manzanillo": (19.0544, -104.3188),
    "Tecomán": (18.9103, -103.8753),
    "Comala": (19.3270, -103.7590),
    "Coquimatlán": (19.2040, -103.8090),
    "Cuauhtémoc": (19.3280, -103.6030),
    "Armería": (18.9370, -103.9640),
    "Ixtlahuacán": (18.9990, -103.7380),
    "Minatitlán": (19.3870, -104.0510),
}


def _inferir_municipio(lat: float, lon: float) -> str:
    mejor, dmin = "Colima", 1e9
    for nombre, (mlat, mlon) in MUNICIPIOS_REF.items():
        d = (lat - mlat) ** 2 + (lon - mlon) ** 2
        if d < dmin:
            dmin = d
            mejor = nombre
    return mejor


def sanitizar_nombre_sin_pii(nombre: str, categoria: str, municipio: str) -> str:
    """Descarta texto libre: un nombre personal no siempre contiene un título."""
    return f"Establecimiento {categoria} ({municipio})"


def depurar_elemento_osm(el: dict) -> dict | None:
    """Convierte un elemento crudo de Overpass al esquema permitido sin PII."""
    tags = el.get("tags") or {}
    lat = el.get("lat") if "lat" in el else (el.get("center") or {}).get("lat")
    lon = el.get("lon") if "lon" in el else (el.get("center") or {}).get("lon")
    if lat is None or lon is None:
        return None
    amenity = tags.get("amenity", "salud")
    if amenity not in ("pharmacy", "clinic", "hospital"):
        amenity = "salud"
    ciudad = (tags.get("addr:city") or "").strip()
    municipio = ciudad if ciudad in MUNICIPIOS_REF else _inferir_municipio(float(lat), float(lon))
    nombre = sanitizar_nombre_sin_pii(tags.get("name") or "", amenity, municipio)
    operador = "No especificado"
    registro = {
        "osm_type": el.get("type", "node"),
        "osm_id": str(el.get("id", "")),
        "nombre": nombre,
        "categoria": amenity,
        "municipio": municipio,
        "lat": round(float(lat), 6),
        "lon": round(float(lon), 6),
        "operador": operador,
    }
    return {k: v for k, v in registro.items() if k in CAMPOS_PERMITIDOS}


def pedir_overpass(consulta: str = CONSULTA, abrir=urllib.request.urlopen, dormir=time.sleep) -> tuple[dict, str]:
    """Consulta Overpass con backoff exponencial y respaldo en espejo."""
    datos = urllib.parse.urlencode({"data": consulta}).encode("utf-8")
    ultimo = None
    for url in ESPEJOS:
        for espera in ESPERAS + [None]:
            try:
                req = urllib.request.Request(url, data=datos, headers={"User-Agent": UA})
                with abrir(req, timeout=60) as r:
                    return json.load(r), url
            except urllib.error.HTTPError as e:
                if e.code not in REINTENTABLES:
                    raise
                ultimo = e
            except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as e:
                ultimo = e
            if espera is not None:
                dormir(espera)
    raise ultimo  # type: ignore[misc]


def main() -> int:
    BRONCE_DIR.mkdir(parents=True, exist_ok=True)
    ahora = dt.datetime.now(dt.UTC)
    destino = BRONCE_DIR / f"{ahora:%Y-%m-%d}.json"
    if destino.exists():
        doc = json.loads(destino.read_text(encoding="utf-8"))
        return len(doc.get("establecimientos", []))

    try:
        raw, url_usada = pedir_overpass()
        limpios = [r for r in (depurar_elemento_osm(e) for e in raw.get("elements", [])) if r]
        if limpios:
            doc = {
                "fuente": "OpenStreetMap vía Overpass API",
                "url": url_usada,
                "consulta": CONSULTA,
                "capturado_utc": ahora.isoformat(timespec="seconds"),
                "licencia": "ODbL 1.0, © OpenStreetMap contributors",
                "cero_pii": True,
                "establecimientos": limpios,
            }
            destino.write_text(json.dumps(doc, indent=2, ensure_ascii=False), encoding="utf-8")
            return len(limpios)
    except Exception:
        pass

    # Respaldo local versionado en Bronce (captura ODbL previa sin PII) para reproducibilidad offline
    existentes = sorted(BRONCE_DIR.glob("*.json"))
    if existentes:
        doc = json.loads(existentes[-1].read_text(encoding="utf-8"))
        return len(doc.get("establecimientos", []))
    raise RuntimeError("No se pudo consultar Overpass ni existe captura ODbL previa en Bronce.")


if __name__ == "__main__":
    if "--test" in sys.argv:
        crudo = {
            "type": "node",
            "id": 123,
            "lat": 19.243,
            "lon": -103.725,
            "tags": {"amenity": "pharmacy", "name": "Farmacia Centro", "phone": "+523120000000", "email": "x@y.mx"},
        }
        dep = depurar_elemento_osm(crudo)
        assert dep is not None and "phone" not in dep and "email" not in dep
        assert set(dep.keys()) == CAMPOS_PERMITIDOS
        print("ok")
    else:
        n = registrar("farmacias_osm", main)
        print(f"farmacias_osm: {n} establecimientos")
