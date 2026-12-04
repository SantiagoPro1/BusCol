"""Importa un GTFS (el formato que usa Google Maps) de rutas URBANAS a BusCol.

En 2023 el Gobierno de Colima publicó las rutas urbanas de Colima, Villa de Álvarez y Manzanillo en
Google Maps; para eso se usa un archivo GTFS. Cuando la Subsecretaría de Movilidad lo comparta
(ver app/docs/solicitudes.md), este script lo convierte a app/assets/data/urbanas.json y la app
muestra las rutas urbanas como capa informativa (trazo + paradas, sin seguimiento en vivo).

Uso (desde la raíz del repo):
  python app/tool/importar_gtfs.py ruta/al/gtfs.zip            # o una carpeta con los .txt
  python app/tool/importar_gtfs.py ruta/al/gtfs.zip --fuente "Subsecretaría de Movilidad, 2026"
  python app/tool/importar_gtfs.py --vaciar                     # deja la capa vacía

Solo usa la biblioteca estándar. Archivos GTFS que lee: routes.txt, trips.txt, shapes.txt (opcional),
stops.txt, stop_times.txt, frequencies.txt (opcional).
"""
import argparse, csv, io, json, zipfile
from collections import Counter, defaultdict
from pathlib import Path

SALIDA = Path(__file__).resolve().parents[1] / "assets" / "data" / "urbanas.json"


def leer_gtfs(origen: Path) -> dict[str, list[dict]]:
    """Lee los .txt del GTFS (zip o carpeta) como listas de diccionarios."""
    tablas = {}
    if origen.is_dir():
        for f in origen.glob("*.txt"):
            tablas[f.stem] = list(csv.DictReader(f.open(encoding="utf-8-sig")))
    else:
        with zipfile.ZipFile(origen) as z:
            for n in z.namelist():
                if n.endswith(".txt"):
                    with z.open(n) as f:
                        tablas[Path(n).stem] = list(csv.DictReader(io.TextIOWrapper(f, encoding="utf-8-sig")))
    faltan = {"routes", "trips", "stops", "stop_times"} - tablas.keys()
    if faltan:
        raise SystemExit(f"GTFS incompleto: faltan {', '.join(sorted(faltan))}.txt")
    return tablas


def a_minutos(hhmmss: str) -> int:
    h, m, *_ = hhmmss.split(":")
    return int(h) * 60 + int(m)


def convertir(t: dict[str, list[dict]], fuente: str) -> dict:
    paradas = {s["stop_id"]: s for s in t["stops"]}
    tiempos = defaultdict(list)
    for st in t["stop_times"]:
        tiempos[st["trip_id"]].append(st)
    formas = defaultdict(list)
    for p in t.get("shapes", []):
        formas[p["shape_id"]].append(p)
    frecuencias = {f["trip_id"]: int(f["headway_secs"]) // 60 for f in t.get("frequencies", [])}
    viajes_por_ruta = defaultdict(list)
    for v in t["trips"]:
        viajes_por_ruta[v["route_id"]].append(v)

    rutas = []
    for r in t["routes"]:
        viajes = viajes_por_ruta.get(r["route_id"], [])
        if not viajes:
            continue
        # Viaje representativo: el patrón de paradas más común (primer sentido).
        patrones = Counter(tuple(s["stop_id"] for s in sorted(tiempos[v["trip_id"]], key=lambda s: int(s["stop_sequence"]))) for v in viajes)
        patron = patrones.most_common(1)[0][0]
        modelo = next(v for v in viajes if tuple(s["stop_id"] for s in sorted(tiempos[v["trip_id"]], key=lambda s: int(s["stop_sequence"]))) == patron)
        if modelo.get("shape_id") and formas.get(modelo["shape_id"]):
            pts = sorted(formas[modelo["shape_id"]], key=lambda p: int(p["shape_pt_sequence"]))
            trazo = [[round(float(p["shape_pt_lat"]), 6), round(float(p["shape_pt_lon"]), 6)] for p in pts]
        else:  # sin shapes.txt: se une la secuencia de paradas
            trazo = [[round(float(paradas[s]["stop_lat"]), 6), round(float(paradas[s]["stop_lon"]), 6)] for s in patron]
        # Frecuencia: frequencies.txt o, si no, intervalo típico entre salidas del mismo patrón.
        cada = frecuencias.get(modelo["trip_id"])
        if cada is None:
            salidas = sorted(a_minutos(min(tiempos[v["trip_id"]], key=lambda s: int(s["stop_sequence"]))["departure_time"]) for v in viajes)
            difs = [b - a for a, b in zip(salidas, salidas[1:]) if b > a]
            cada = sorted(difs)[len(difs) // 2] if difs else None
        nombre = r.get("route_short_name") or r.get("route_long_name") or r["route_id"]
        rutas.append({
            "id": r["route_id"],
            "nombre": nombre if nombre.lower().startswith("ruta") else f"Ruta {nombre}",
            "descripcion": r.get("route_long_name") or "",
            "color": f"#{r['route_color']}" if r.get("route_color") else None,
            "cada_min": cada,
            "trazo": trazo,
            "paradas": [{"nombre": paradas[s].get("stop_name", ""), "lat": round(float(paradas[s]["stop_lat"]), 6),
                         "lon": round(float(paradas[s]["stop_lon"]), 6)} for s in patron],
        })
    return {"fuente": fuente, "informativo": True, "rutas": rutas}


def main():
    a = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    a.add_argument("gtfs", nargs="?", type=Path, help="archivo .zip o carpeta del GTFS")
    a.add_argument("--fuente", default="GTFS de la Subsecretaría de Movilidad de Colima")
    a.add_argument("--salida", type=Path, default=SALIDA)
    a.add_argument("--vaciar", action="store_true", help="deja la capa urbana vacía")
    p = a.parse_args()
    if p.vaciar:
        datos = {"fuente": None, "informativo": True, "rutas": []}
    elif p.gtfs:
        datos = convertir(leer_gtfs(p.gtfs), p.fuente)
    else:
        a.error("indica el GTFS o --vaciar")
    p.salida.write_text(json.dumps(datos, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    print(f"{len(datos['rutas'])} rutas urbanas -> {p.salida}")


if __name__ == "__main__":
    main()
