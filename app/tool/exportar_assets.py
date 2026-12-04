"""Exporta los datos reales del repo BusCol a JSON para la app Flutter.

Uso (desde la raíz del repo):  python app/tool/exportar_assets.py
Lee:   data/referencia/trazos_osrm.json, data/plata/paradas_colima.csv, data/oro/*.csv
Escribe: app/assets/data/{rutas,paradas,oro_factores,oro_cobertura}.json
"""
import csv, json, math, sys
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(RAIZ / "extractores"))
from gps_simulado import RUTAS, ROJOS  # misma configuración que el simulador Python

SALIDA = RAIZ / "app" / "assets" / "data"
CORREDOR_M = 300  # mismo buffer que la capa Oro

NOMBRES = {"villa_de_alvarez": "Villa de Álvarez", "comala": "Comala", "coquimatlan": "Coquimatlán",
           "cuauhtemoc": "Cuauhtémoc", "ixtlahuacan": "Ixtlahuacán", "tecoman": "Tecomán",
           "minatitlan": "Minatitlán", "manzanillo": "Manzanillo"}


def a_metros(lat, lon, lat0):
    """Proyección equirectangular local (suficiente para distancias < 100 km)."""
    k = 111_320
    return lon * k * math.cos(math.radians(lat0)), lat * k


def proyectar(p, coords):
    """Distancia mínima (m) de p a la polilínea y fracción de avance (0–1) del punto más cercano."""
    lat0 = p[0]
    px, py = a_metros(p[0], p[1], lat0)
    pts = [a_metros(lat, lon, lat0) for lon, lat in coords]
    largos = [math.dist(a, b) for a, b in zip(pts, pts[1:])]
    total = sum(largos)
    mejor, avance, acumulado = float("inf"), 0.0, 0.0
    for (a, b), d in zip(zip(pts, pts[1:]), largos):
        t = 0.0 if d == 0 else max(0, min(1, ((px - a[0]) * (b[0] - a[0]) + (py - a[1]) * (b[1] - a[1])) / d**2))
        qx, qy = a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])
        dist = math.hypot(px - qx, py - qy)
        if dist < mejor:
            mejor, avance = dist, (acumulado + t * d) / total
        acumulado += d
    return mejor, avance


def main():
    SALIDA.mkdir(parents=True, exist_ok=True)
    trazos = json.loads((RAIZ / "data/referencia/trazos_osrm.json").read_text(encoding="utf-8"))["rutas"]

    rutas = []
    for clave, (lat, lon, tipo, cada, primera, ultima, unidades) in RUTAS.items():
        t = trazos[clave]
        rutas.append({"id": clave, "nombre": NOMBRES[clave], "tipo": tipo, "cada_min": cada,
                      "primera": primera, "ultima": ultima, "unidades": unidades,
                      "minutos_osrm": round(t["minutos"], 2), "metros": round(t["metros"], 1),
                      "destino": [lat, lon],
                      "trazo": [[round(la, 6), round(lo, 6)] for lo, la in t["coordenadas"]]})

    paradas = []
    with (RAIZ / "data/plata/paradas_colima.csv").open(encoding="utf-8") as f:
        for fila in csv.DictReader(f):
            p = (float(fila["latitud"]), float(fila["longitud"]))
            pasan = []
            for clave in RUTAS:
                dist, avance = proyectar(p, trazos[clave]["coordenadas"])
                if dist <= CORREDOR_M:
                    pasan.append({"ruta": clave, "avance": round(avance, 4), "dist_m": round(dist)})
            paradas.append({"id": fila["id_parada_plata"], "osm_id": fila["osm_id"],
                            "nombre": fila["nombre"], "lat": p[0], "lon": p[1],
                            "refugio": fila["tiene_refugio"] == "1", "banca": fila["tiene_banca"] == "1",
                            "rutas": sorted(pasan, key=lambda r: r["ruta"])})

    def csv_json(nombre, numericos):
        with (RAIZ / f"data/oro/{nombre}.csv").open(encoding="utf-8") as f:
            filas = list(csv.DictReader(f))
        for fila in filas:
            for c in numericos:
                fila[c] = float(fila[c])
        return filas

    factores = csv_json("factores_retraso_oro", ["es_pico", "es_fin_semana", "total_viajes", "retraso_medio_min",
                                                 "retraso_std_min", "retraso_max_min", "duracion_media_min"])
    cobertura = csv_json("cobertura_rutas_paradas", ["distancia_km", "duracion_base_min", "paradas_en_corredor_300m",
                                                     "densidad_paradas_por_km", "paradas_con_refugio",
                                                     "paradas_con_banca"])

    escribir = lambda n, d: (SALIDA / n).write_text(json.dumps(d, ensure_ascii=False, separators=(",", ":")),
                                                    encoding="utf-8")
    escribir("rutas.json", {"central": {"nombre": 'Central "Los Rojos"', "lat": ROJOS[0], "lon": ROJOS[1]},
                            "fuente": "OSRM sobre OpenStreetMap (ODbL)", "rutas": rutas})
    escribir("paradas.json", paradas)
    escribir("oro_factores.json", factores)
    escribir("oro_cobertura.json", cobertura)
    con_ruta = sum(1 for p in paradas if p["rutas"])
    print(f"{len(rutas)} rutas, {len(paradas)} paradas ({con_ruta} en algún corredor), "
          f"{len(factores)} factores, {len(cobertura)} coberturas")


if __name__ == "__main__":
    main()
