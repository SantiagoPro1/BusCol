"""Extractor Bronce: paradas de camión (y rutas, si existen) de Colima desde OpenStreetMap,
vía Overpass API (sin clave, ODbL). Sirve para unificar las paradas de las distintas empresas.

Captura una vez al día (las paradas cambian poco): si ya existe el archivo de hoy, no consulta.
Guarda la respuesta cruda con metadatos en data/bronce/paradas/AAAA-MM-DD.json.
"""
import datetime, json, sys, time, urllib.error, urllib.parse, urllib.request
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
BRONCE = RAIZ / "data" / "bronce" / "paradas"
URL = "https://overpass-api.de/api/interpreter"
# E3: la bitácora registró 4 capturas perdidas por "HTTP 502 Bad Gateway" (servidor saturado).
# Ahora se reintenta con espera creciente y, si el principal sigue fallando, se usa un espejo público.
ESPEJOS = [URL, "https://overpass.kumi.systems/api/interpreter"]
ESPERAS = [10, 30]  # segundos entre intentos en el mismo servidor
REINTENTABLES = {429, 502, 503, 504}
UA = "BusCol/1.0 (proyecto escolar; github.com/SantiagoPro1/BusCol)"
CAJA = "18.85,-104.40,19.45,-103.55"  # estado de Colima, de Manzanillo a Cuauhtémoc
CONSULTA = (f'[out:json][timeout:60];(node["highway"="bus_stop"]({CAJA});'
            f'node["public_transport"="platform"]({CAJA});relation["route"="bus"]({CAJA}););out tags center qt;')


def contar(respuesta):
    tipos = [e["type"] for e in respuesta["elements"]]
    return {"paradas": tipos.count("node"), "rutas": tipos.count("relation")}


def pedir(datos, abrir=urllib.request.urlopen, dormir=time.sleep):
    """POST a Overpass con reintentos ante saturación (429/5xx) o red caída. Devuelve (json, url)."""
    ultimo = None
    for url in ESPEJOS:
        for espera in ESPERAS + [None]:
            try:
                req = urllib.request.Request(url, data=datos, headers={"User-Agent": UA})
                with abrir(req, timeout=120) as r:
                    return json.load(r), url
            except urllib.error.HTTPError as e:
                if e.code not in REINTENTABLES:
                    raise
                ultimo = e
            except (urllib.error.URLError, TimeoutError) as e:
                ultimo = e
            if espera is not None:
                dormir(espera)
    raise ultimo


def main():
    BRONCE.mkdir(parents=True, exist_ok=True)
    ahora = datetime.datetime.now(datetime.UTC)
    destino = BRONCE / f"{ahora:%Y-%m-%d}.json"
    if destino.exists():
        print("ya capturado hoy")
        return 0
    respuesta, url = pedir(urllib.parse.urlencode({"data": CONSULTA}).encode())
    destino.write_text(json.dumps({"fuente": "OpenStreetMap vía Overpass API", "url": url, "consulta": CONSULTA,
                                   "capturado_utc": ahora.isoformat(timespec="seconds"),
                                   "licencia": "ODbL, © OpenStreetMap contributors", "respuesta": respuesta},
                                  ensure_ascii=False))
    c = contar(respuesta)
    print(f"{c['paradas']} paradas, {c['rutas']} rutas")
    return c["paradas"] + c["rutas"]


if __name__ == "__main__":
    if "--test" in sys.argv:
        assert contar({"elements": [{"type": "node"}, {"type": "node"}, {"type": "relation"}]}) == {"paradas": 2, "rutas": 1}
        import io
        llamadas = []

        def falso(req, timeout):  # dos 502 en el principal y luego responde
            llamadas.append(req.full_url)
            if len(llamadas) <= 2:
                raise urllib.error.HTTPError(req.full_url, 502, "Bad Gateway", {}, None)
            return io.BytesIO(b'{"elements": []}')
        assert pedir(b"x", abrir=falso, dormir=lambda s: None) == ({"elements": []}, URL) and len(llamadas) == 3
        llamadas.clear()

        def caido(req, timeout):  # el principal nunca responde: se usa el espejo
            llamadas.append(req.full_url)
            if req.full_url == URL:
                raise urllib.error.HTTPError(req.full_url, 502, "Bad Gateway", {}, None)
            return io.BytesIO(b'{"elements": []}')
        assert pedir(b"x", abrir=caido, dormir=lambda s: None)[1] == ESPEJOS[1] and llamadas.count(URL) == 3
        print("ok")
    else:
        from bitacora import registrar
        registrar("paradas", main)
