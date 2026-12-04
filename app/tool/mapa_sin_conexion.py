"""Mapa base sin conexión para BusCol: genera mosaicos PNG (z/x/y) desde OpenStreetMap.

La app web carga el mapa de `web/mapa/{z}/{x}/{y}.png`, así funciona sin internet (para exponer
el proyecto en un salón sin red). Fuera de la zona cubierta usa Esri si hay conexión.

Uso (desde app/):
  python tool/mapa_sin_conexion.py --bajar     # 1) descarga OSM (Overpass) a data/bronce/osm_mapa/
  python tool/mapa_sin_conexion.py             # 2) dibuja los mosaicos en web/mapa/

Datos: © OpenStreetMap contributors (ODbL). Estilo gris claro, parecido al que usaba la app.
"""
import argparse
import json
import math
import os
import pickle
import sys
import time
import urllib.parse
import urllib.request
from multiprocessing import Pool
from pathlib import Path

APP = Path(__file__).resolve().parents[1]
CRUDO = APP.parent / "data" / "bronce" / "osm_mapa"
SALIDA = APP / "web" / "mapa"
FUENTE = APP / "assets" / "fonts"
OVERPASS = os.environ.get("OVERPASS", "https://overpass-api.de/api/interpreter")
UA = "BusCol/1.0 (proyecto escolar)"

# Zonas: (sur, oeste, norte, este), zooms.
ESTADO = (18.64, -104.66, 19.60, -103.38)          # estado de Colima y rutas suburbanas
CORREDOR = (19.00, -104.00, 20.75, -103.25)        # corridas foráneas a Guadalajara y Cd. Guzmán
CIUDADES = [
    ((19.185, -103.800, 19.320, -103.640), 16),    # Colima–Villa de Álvarez
    ((19.020, -104.380, 19.140, -104.240), 15),    # Manzanillo
    ((18.880, -103.910, 18.940, -103.840), 15),    # Tecomán
    ((19.370, -103.780, 19.400, -103.740), 15),    # Comala
]
ZONAS = [(CORREDOR, range(8, 12)), (ESTADO, range(8, 15))] + [
    (b, range(15, zmax + 1)) for b, zmax in CIUDADES
]

FONDO = (241, 240, 236)
AGUA = (203, 215, 225)
TEXTO = (92, 92, 96)

# Calle: (zoom mínimo, ancho base en px a z13, relleno, borde)
CALLES = {
    "motorway": (8, 4.2, (255, 255, 255), (183, 178, 170)),
    "trunk": (8, 4.0, (255, 255, 255), (183, 178, 170)),
    "primary": (9, 3.4, (255, 255, 255), (190, 186, 178)),
    "secondary": (11, 2.8, (255, 255, 255), (198, 194, 187)),
    "tertiary": (12, 2.4, (255, 255, 255), (204, 200, 193)),
    "unclassified": (13, 1.8, (255, 255, 255), (210, 207, 201)),
    "residential": (13, 1.8, (255, 255, 255), (210, 207, 201)),
    "living_street": (14, 1.6, (255, 255, 255), (212, 209, 203)),
    "service": (15, 1.0, (252, 252, 251), (216, 213, 208)),
}
for k in ["motorway", "trunk", "primary", "secondary", "tertiary"]:
    CALLES[k + "_link"] = (CALLES[k][0] + 1, CALLES[k][1] * .7, CALLES[k][2], CALLES[k][3])


def overpass(q: str, archivo: Path):
    if archivo.exists():
        print("ya existe", archivo.name)
        return
    for intento in range(4):
        try:
            datos = urllib.parse.urlencode({"data": q}).encode()
            req = urllib.request.Request(OVERPASS, data=datos, headers={"User-Agent": UA})
            with urllib.request.urlopen(req, timeout=300) as r:
                archivo.write_bytes(r.read())
            print("bajado", archivo.name, archivo.stat().st_size // 1024, "KB")
            return
        except Exception as e:  # noqa: BLE001
            print("reintento", intento + 1, e)
            time.sleep(20 * (intento + 1))
    sys.exit("No se pudo descargar " + archivo.name)


def bajar():
    CRUDO.mkdir(parents=True, exist_ok=True)
    s, w, n, e = ESTADO
    bb = f"{s},{w},{n},{e}"
    overpass(f'[out:json][timeout:240];way["highway"~"^(motorway|trunk|primary|secondary|tertiary|unclassified|residential|living_street|service)(_link)?$"]({bb});out geom qt;', CRUDO / "calles.json")
    s2, w2, n2, e2 = CORREDOR
    overpass(f'[out:json][timeout:240];way["highway"~"^(motorway|trunk|primary)(_link)?$"]({s2},{w2},{n2},{e2});out geom qt;', CRUDO / "corredor.json")
    overpass(f'[out:json][timeout:240];(way["natural"="coastline"]({bb});way["natural"="water"]({bb});relation["natural"="water"]({bb}););out geom qt;', CRUDO / "agua.json")
    overpass(f'[out:json][timeout:120];node["place"~"^(city|town|village)$"]({bb});out qt;', CRUDO / "lugares.json")


# --- proyección ---
def px(lat, lon, z):
    n = 256 * 2 ** z
    x = (lon + 180) / 360 * n
    y = (1 - math.log(math.tan(math.radians(lat)) + 1 / math.cos(math.radians(lat))) / math.pi) / 2 * n
    return x, y


def tiles_de(bbox, z):
    s, w, n, e = bbox
    x0, y0 = px(n, w, z)
    x1, y1 = px(s, e, z)
    return [(z, x, y) for x in range(int(x0 // 256), int(x1 // 256) + 1) for y in range(int(y0 // 256), int(y1 // 256) + 1)]


def preparar():
    """Junta geometrías en coordenadas (lon, lat) y las guarda en un pickle para los procesos."""
    from shapely.geometry import LineString, Polygon, box, Point
    from shapely.ops import linemerge, polygonize, unary_union

    calles = []
    vistos = set()
    for f in ["calles.json", "corredor.json"]:
        for el in json.loads((CRUDO / f).read_text(encoding="utf-8"))["elements"]:
            if el["id"] in vistos or "geometry" not in el:
                continue
            vistos.add(el["id"])
            tipo = el["tags"].get("highway")
            if tipo in CALLES and len(el["geometry"]) > 1:
                calles.append((tipo, [(p["lon"], p["lat"]) for p in el["geometry"]]))

    agua = []
    costas = []
    for el in json.loads((CRUDO / "agua.json").read_text(encoding="utf-8"))["elements"]:
        t = el.get("tags", {})
        if el["type"] == "way" and "geometry" in el:
            pts = [(p["lon"], p["lat"]) for p in el["geometry"]]
            if t.get("natural") == "coastline":
                costas.append(LineString(pts))
            elif len(pts) > 3 and pts[0] == pts[-1]:
                agua.append(Polygon(pts))
        elif el["type"] == "relation":
            lineas = [LineString([(p["lon"], p["lat"]) for p in m["geometry"]])
                      for m in el.get("members", []) if m.get("role") == "outer" and "geometry" in m]
            agua += list(polygonize(linemerge(lineas))) if lineas else []
    # Mar: polígonos que forma la costa con el borde de la zona; el que contiene un punto en el Pacífico.
    s, w, n, e = ESTADO
    # La costa se recorta a la zona para que la corte de borde a borde.
    caja = box(w, s, e, n)
    if costas:
        red = unary_union([caja.exterior] + [c.intersection(caja) for c in costas])
        for pol in polygonize(red):
            if pol.contains(Point(-104.6, 18.7)) and pol.area < caja.area * .8:
                agua.append(pol)
    agua = [a.buffer(0) for a in agua if a.is_valid or a.buffer(0).is_valid]

    lugares = []
    for el in json.loads((CRUDO / "lugares.json").read_text(encoding="utf-8"))["elements"]:
        nombre = el.get("tags", {}).get("name")
        if nombre:
            lugares.append((el["tags"]["place"], nombre, el["lon"], el["lat"], int(el["tags"].get("population", "0") or 0)))
    return {"calles": calles, "agua": agua, "lugares": lugares}


_D = {}


def _iniciar(ruta):
    from shapely.strtree import STRtree
    from shapely.geometry import LineString
    from PIL import ImageFont
    d = pickle.loads(Path(ruta).read_bytes())
    d["lin"] = [LineString(c[1]) for c in d["calles"]]
    d["arbol_c"] = STRtree(d["lin"])
    d["arbol_a"] = STRtree(d["agua"])
    d["fuente"] = {t: ImageFont.truetype(str(FUENTE / "Inter-SemiBold.ttf"), t) for t in (22, 26, 30, 36)}
    _D.update(d)


ESC = 2  # se dibuja al doble y se reduce: líneas suaves


def _dibujar(t):
    from PIL import Image, ImageDraw
    from shapely.geometry import box
    z, x, y = t
    destino = SALIDA / str(z) / str(x) / f"{y}.png"
    n = 256 * 2 ** z

    def lonlat(xp, yp):
        lon = xp / n * 360 - 180
        lat = math.degrees(math.atan(math.sinh(math.pi * (1 - 2 * yp / n))))
        return lon, lat

    w, nn = lonlat(x * 256, y * 256)
    e, s = lonlat((x + 1) * 256, (y + 1) * 256)
    margen = (e - w) * .08
    caja = box(w - margen, s - margen, e + margen, nn + margen)
    img = Image.new("RGB", (256 * ESC, 256 * ESC), FONDO)
    d = ImageDraw.Draw(img)

    def a_px(lon, lat):
        X, Y = px(lat, lon, z)
        return ((X - x * 256) * ESC, (Y - y * 256) * ESC)

    for i in _D["arbol_a"].query(caja):
        g = _D["agua"][i].intersection(caja)
        for pol in getattr(g, "geoms", [g]):
            if pol.geom_type != "Polygon" or pol.is_empty:
                continue
            d.polygon([a_px(*c) for c in pol.exterior.coords], fill=AGUA)
            for hueco in pol.interiors:
                d.polygon([a_px(*c) for c in hueco.coords], fill=FONDO)

    escala = 2 ** ((z - 13) * .55)
    visibles = [(CALLES[_D["calles"][i][0]], _D["calles"][i][1]) for i in _D["arbol_c"].query(caja)
                if CALLES[_D["calles"][i][0]][0] <= z]
    visibles.sort(key=lambda v: v[0][1])
    for capa in (0, 1):  # primero bordes, luego relleno
        for (zmin, ancho, relleno, borde), pts in visibles:
            a = max(ancho * escala, .8) * ESC
            if capa == 0:
                a += 1.6 * ESC if z >= 12 else .8 * ESC
            col = borde if capa == 0 else relleno
            xy = [a_px(*c) for c in pts]
            d.line(xy, fill=col, width=max(1, round(a)), joint="curve")
            if a >= 3 * ESC:
                r = a / 2
                for px_, py_ in (xy[0], xy[-1]):
                    d.ellipse((px_ - r, py_ - r, px_ + r, py_ + r), fill=col)

    for tipo, nombre, lon, lat, pob in _D["lugares"]:
        minz = {"city": 8, "town": 10, "village": 12}[tipo]
        if z < minz or z > 15:
            continue
        cx, cy = a_px(lon, lat)
        # Se dibuja en cada mosaico que el texto alcanza (cerca de la orilla también).
        if not (-180 * ESC <= cx <= 436 * ESC and -30 * ESC <= cy <= 286 * ESC):
            continue
        tam = {"city": 36, "town": 30, "village": 22}[tipo] if z >= 11 else {"city": 30, "town": 26, "village": 22}[tipo]
        f = _D["fuente"][tam]
        d.text((cx, cy), nombre, font=f, fill=TEXTO, anchor="mm", stroke_width=5, stroke_fill=(250, 250, 248))

    img = img.resize((256, 256), Image.LANCZOS)
    destino.parent.mkdir(parents=True, exist_ok=True)
    img.save(destino, optimize=True)
    return 1


def dibujar():
    datos = preparar()
    tmp = CRUDO / "geometrias.pkl"
    tmp.write_bytes(pickle.dumps(datos))
    todos = sorted({t for bbox, zs in ZONAS for z in zs for t in tiles_de(bbox, z)})
    print(len(todos), "mosaicos;", len(datos["calles"]), "calles;", len(datos["agua"]), "cuerpos de agua")
    inicio = time.time()
    with Pool(max(2, (os.cpu_count() or 4) - 1), initializer=_iniciar, initargs=(str(tmp),)) as pool:
        for k, _ in enumerate(pool.imap_unordered(_dibujar, todos, chunksize=16)):
            if k % 1000 == 0:
                print(k, f"{time.time() - inicio:.0f}s", flush=True)
    (SALIDA / "LEEME.txt").write_text("Mosaicos generados por tool/mapa_sin_conexion.py. © OpenStreetMap contributors (ODbL).\n", encoding="utf-8")
    print("listo en", f"{time.time() - inicio:.0f}s")


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    a.add_argument("--bajar", action="store_true")
    if a.parse_args().bajar:
        bajar()
    else:
        dibujar()
