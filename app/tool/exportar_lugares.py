"""Catálogo de lugares importantes del estado de Colima para el buscador "¿Cómo llego?".

Fuente: OpenStreetMap vía Overpass (datos abiertos, licencia ODbL; la app muestra la atribución).
Una sola consulta con reintentos; si Overpass está saturado se prueba un espejo.

Uso (desde la raíz del repo):
  python app/tool/exportar_lugares.py          # consulta OSM y escribe app/assets/data/lugares.json
  python app/tool/exportar_lugares.py --test   # pruebas sin red
"""
import json, math, re, sys, time, unicodedata, urllib.parse, urllib.request
from pathlib import Path

SALIDA = Path(__file__).resolve().parents[1] / "assets" / "data" / "lugares.json"
# Respuestas crudas por categoría (capa Bronce): si Overpass falla a medias, al volver a correr
# solo se piden las que faltan. Con --forzar se vuelven a pedir todas.
BRONCE = Path(__file__).resolve().parents[2] / "data" / "bronce" / "osm_lugares"
UA = "BusCol/1.0 (proyecto escolar; github.com/SantiagoPro1/BusCol)"
SERVIDORES = ["https://overpass-api.de/api/interpreter", "https://overpass.private.coffee/api/interpreter",
              "https://overpass.kumi.systems/api/interpreter"]
BBOX = "18.65,-104.75,19.55,-103.45"  # estado de Colima

# Una consulta por tipo de lugar: la consulta única de todo el estado excede el tiempo de Overpass.
FILTROS = [
    'nwr["amenity"~"^(university|college)$"]["name"]',
    'nwr["amenity"~"^(hospital|clinic)$"]["name"]',
    'nwr["amenity"~"^(marketplace|bus_station|townhall|library|courthouse)$"]["name"]',
    'nwr["shop"~"^(mall|supermarket|department_store)$"]["name"]',
    'nwr["leisure"~"^(park|stadium|sports_centre)$"]["name"]',
    'nwr["tourism"~"^(attraction|museum|zoo|theme_park)$"]["name"]',
    'nwr["office"="government"]["name"]',
    'nwr["amenity"="school"]["name"~"(bachiller|preparatoria|cbtis|cetis|conalep|cecytec|colegio|instituto|universidad)",i]',
    'nwr["amenity"="place_of_worship"]["name"~"(catedral|santuario|parroquia)",i]',
    'node["place"~"^(neighbourhood|suburb|quarter|village|town|city)$"]["name"]',
    # Ampliación: comercios y servicios del día a día, todas las escuelas y templos, y calles.
    'nwr["amenity"~"^(restaurant|cafe|fast_food|bar|ice_cream|food_court)$"]["name"]',
    'nwr["amenity"~"^(bank|pharmacy|fuel|post_office|police|fire_station|community_centre|theatre|cinema|dentist|doctors|veterinary)$"]["name"]',
    'nwr["amenity"~"^(school|kindergarten)$"]["name"]',
    'nwr["amenity"="place_of_worship"]["name"]',
    'nwr["shop"]["name"]',
    'nwr["tourism"~"^(hotel|motel|guest_house|viewpoint|artwork|gallery)$"]["name"]',
    'nwr["office"]["name"]',
    'nwr["leisure"~"^(pitch|playground|garden|swimming_pool|fitness_centre)$"]["name"]',
    'way["highway"~"^(trunk|primary|secondary|tertiary|residential|unclassified|living_street)$"]["name"]',
]

# Cabeceras municipales: para asignar municipio al lugar más cercano.
CABECERAS = {
    "Colima": (19.2433, -103.7250), "Villa de Álvarez": (19.2667, -103.7372), "Comala": (19.3228, -103.7584),
    "Coquimatlán": (19.2066, -103.8085), "Cuauhtémoc": (19.3284, -103.6029), "Tecomán": (18.9109, -103.8734),
    "Armería": (18.9358, -103.9642), "Manzanillo": (19.0506, -104.3159), "Minatitlán": (19.3863, -104.0494),
    "Ixtlahuacán": (19.0012, -103.7379),
}

# Apodos de uso local (se aplican por expresión regular sobre el nombre).
APODOS = [
    (r"^universidad de colima", ["udec", "udc", "u de c", "universidad"]),
    (r"^universidad de colima campus central", ["campus central", "rectoria"]),
    (r"tecnol[oó]gico nacional de m[eé]xico campus colima|^instituto tecnol[oó]gico de colima", ["tec", "itc", "tecnologico", "tec de colima"]),
    (r"\bimss\b|seguro social", ["imss", "seguro"]),
    (r"issste", ["issste"]),
    (r"hospital regional", ["regional", "hospital regional"]),
    (r"zentralia", ["zentralia", "plaza zentralia"]),
    (r"jard[ií]n n[uú][ñn]ez", ["nunez", "jardin nunez"]),
    (r"jard[ií]n libertad", ["jardin principal", "centro"]),
    (r"central .*los rojos|el manch[oó]n", ["los rojos", "manchon", "central suburbana"]),
    (r"central de autobuses(?! suburban)", ["central camionera", "foranea"]),
    (r"estadio colima", ["estadio"]),
    (r"palacio de gobierno", ["palacio", "gobierno"]),
    (r"complejo administrativo", ["complejo", "gobierno del estado"]),
    (r"parque regional", ["parque regional"]),
    (r"walmart|soriana|chedraui|bodega aurrera|la comer", ["super", "supermercado"]),
]

CATEGORIAS = [
    ("universidad", lambda t: t.get("amenity") in ("university", "college") or
     (t.get("amenity") == "school" and re.search(r"(?i)universidad|instituto", t.get("name", "")))),
    ("escuela", lambda t: t.get("amenity") == "school"),
    ("salud", lambda t: t.get("amenity") in ("hospital", "clinic")),
    ("compras", lambda t: bool(t.get("shop")) or t.get("amenity") == "marketplace"),
    ("terminal", lambda t: t.get("amenity") == "bus_station"),
    ("gobierno", lambda t: t.get("office") == "government" or t.get("amenity") in ("townhall", "courthouse")),
    ("parque", lambda t: bool(t.get("leisure"))),
    ("cultura", lambda t: bool(t.get("tourism")) or t.get("amenity") in ("library", "place_of_worship", "theatre", "cinema")),
    ("colonia", lambda t: t.get("place") in ("neighbourhood", "suburb", "quarter")),
    ("comida", lambda t: t.get("amenity") in ("restaurant", "cafe", "fast_food", "bar", "ice_cream", "food_court")),
    ("servicios", lambda t: t.get("amenity") in ("bank", "pharmacy", "fuel", "post_office", "police", "fire_station",
                                                  "community_centre", "dentist", "doctors", "veterinary")),
    ("hotel", lambda t: t.get("tourism") in ("hotel", "motel", "guest_house")),
    ("oficina", lambda t: bool(t.get("office"))),
    ("calle", lambda t: bool(t.get("highway"))),
    ("localidad", lambda t: t.get("place") in ("village", "town", "city")),
]


def sin_acentos(s: str) -> str:
    return "".join(c for c in unicodedata.normalize("NFD", s.lower()) if unicodedata.category(c) != "Mn")


def metros(a, b) -> float:
    return math.hypot((a[0] - b[0]) * 111320, (a[1] - b[1]) * 111320 * math.cos(math.radians(a[0])))


def _una(filtro: str) -> list[dict]:
    datos = urllib.parse.urlencode({"data": f"[out:json][timeout:120];{filtro}({BBOX});out center tags;"}).encode()
    ultimo = None
    for intento in range(3):
        for servidor in SERVIDORES:
            try:
                req = urllib.request.Request(servidor, data=datos, headers={"User-Agent": UA})
                with urllib.request.urlopen(req, timeout=150) as r:
                    d = json.load(r)
                if d.get("remark"):  # Overpass avisa si cortó la consulta
                    raise RuntimeError(d["remark"])
                return d["elements"]
            except Exception as e:  # saturado o caído: siguiente servidor
                ultimo = e
                print(f"  {servidor}: {e}", file=sys.stderr)
        time.sleep(15 * (intento + 1))
    raise RuntimeError(f"Overpass no respondió: {ultimo}")


def consultar(forzar: bool = False) -> tuple[list[dict], int]:
    """Devuelve (elementos, categorías que faltaron)."""
    BRONCE.mkdir(parents=True, exist_ok=True)
    elementos, faltan = [], 0
    for k, f in enumerate(FILTROS):
        cache = BRONCE / f"{k:02d}.json"
        if cache.exists() and not forzar:
            nuevos = json.loads(cache.read_text(encoding="utf-8"))["elementos"]
            print(f"  {len(nuevos):5d}  (guardado) {f[:60]}")
        else:
            try:
                nuevos = _una(f)
            except RuntimeError as e:
                faltan += 1
                print(f"  falta: {f[:60]} ({e})", file=sys.stderr)
                continue
            cache.write_text(json.dumps({"filtro": f, "bbox": BBOX, "consultado_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
                                         "fuente": "OpenStreetMap (Overpass), ODbL", "elementos": nuevos}, ensure_ascii=False), encoding="utf-8")
            print(f"  {len(nuevos):5d}  {f[:70]}")
            time.sleep(3)  # cortesía entre consultas
        elementos += nuevos
    return elementos, faltan


def convertir(elementos: list[dict]) -> list[dict]:
    lugares = []
    for e in elementos:
        t = e.get("tags", {})
        nombre = t.get("name", "").strip()
        lat = e.get("lat") or e.get("center", {}).get("lat")
        lon = e.get("lon") or e.get("center", {}).get("lon")
        if not nombre or lat is None:
            continue
        categoria = next((c for c, regla in CATEGORIAS if regla(t)), None)
        if categoria is None:
            continue
        punto = (round(lat, 6), round(lon, 6))
        municipio = min(CABECERAS, key=lambda m: metros(punto, CABECERAS[m]))
        alias = sorted({a for patron, apodos in APODOS if re.search(patron, sin_acentos(nombre)) for a in apodos})
        lugares.append({"nombre": nombre, "alias": alias, "categoria": categoria, "municipio": municipio,
                        "lat": punto[0], "lon": punto[1]})
    # Sin duplicados: mismo nombre a menos de 200 m.
    lugares.sort(key=lambda x: (sin_acentos(x["nombre"]), x["lat"]))
    unicos = []
    for x in lugares:
        radio = 800 if x["categoria"] == "calle" else 200  # calles largas: un punto cada ~800 m
        if unicos and sin_acentos(unicos[-1]["nombre"]) == sin_acentos(x["nombre"]) and \
                metros((unicos[-1]["lat"], unicos[-1]["lon"]), (x["lat"], x["lon"])) < radio:
            continue
        unicos.append(x)
    return unicos


def main():
    elementos, faltan = consultar("--forzar" in sys.argv)
    lugares = convertir(elementos)
    SALIDA.write_text(json.dumps({
        "fuente": "OpenStreetMap (Overpass), © OpenStreetMap contributors, ODbL",
        "consultado_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "lugares": lugares,
    }, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    por_cat = {}
    for x in lugares:
        por_cat[x["categoria"]] = por_cat.get(x["categoria"], 0) + 1
    print(f"{len(lugares)} lugares -> {SALIDA}\n{por_cat}")
    if faltan:
        print(f"Faltaron {faltan} categorías (Overpass saturado): vuelve a correr el script más tarde.")


if __name__ == "__main__":
    if "--test" in sys.argv:
        muestra = [
            {"type": "way", "center": {"lat": 19.2489, "lon": -103.6990}, "tags": {"amenity": "university", "name": "Universidad de Colima"}},
            {"type": "node", "lat": 19.2490, "lon": -103.6991, "tags": {"amenity": "university", "name": "Universidad de Colima"}},
            {"type": "node", "lat": 19.2652, "lon": -103.7268, "tags": {"amenity": "college", "name": "Instituto Tecnológico de Colima"}},
            {"type": "node", "lat": 19.2400, "lon": -103.7300, "tags": {"place": "neighbourhood", "name": "Centro"}},
            {"type": "node", "lat": 19.0500, "lon": -104.3100, "tags": {"shop": "supermarket", "name": "Soriana"}},
            {"type": "node", "lat": 19.2, "lon": -103.7, "tags": {"amenity": "bench"}},
        ]
        r = convertir(muestra)
        assert len(r) == 4, r  # duplicado y elemento sin nombre/categoría fuera
        udec = next(x for x in r if x["nombre"] == "Universidad de Colima")
        assert "udc" in udec["alias"] and udec["categoria"] == "universidad" and udec["municipio"] == "Colima"
        tec = next(x for x in r if "Tecnol" in x["nombre"])
        assert "tec" in tec["alias"] and tec["municipio"] == "Villa de Álvarez"
        assert next(x for x in r if x["nombre"] == "Soriana")["municipio"] == "Manzanillo"
        print("ok")
    else:
        main()
