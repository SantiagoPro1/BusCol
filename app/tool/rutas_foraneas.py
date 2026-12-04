"""Trazos de las corridas SIMULADAS que salen de la Central de Autobuses Foránea de Colima.

Igual que extractores/gps_simulado.py: pide el trazo a OSRM UNA sola vez y lo guarda.
Las frecuencias y horarios son de demostración (no hay horarios oficiales publicados);
la app los marca como simulados.

Uso (desde la raíz del repo):  python app/tool/rutas_foraneas.py
Escribe: app/assets/data/rutas_foraneas.json
"""
import json, time, urllib.request
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[2]
SALIDA = RAIZ / "app" / "assets" / "data" / "rutas_foraneas.json"
UA = "BusCol/1.0 (proyecto escolar; github.com/SantiagoPro1/BusCol)"
OSRM = "https://router.project-osrm.org/route/v1/driving/{},{};{},{}?overview=simplified&geometries=geojson"
FORANEA = (19.23328, -103.70386)  # OpenStreetMap way 346637788

# id: (nombre, destino lat, lon, cada_min, primera, última, unidades)  — horarios de demostración
CORRIDAS = {
    "foranea_guadalajara": ("Guadalajara", 20.6597, -103.3496, 60, "05:00", "22:00", 8),
    "foranea_manzanillo": ("Manzanillo (autopista)", 19.0506, -104.3159, 60, "05:30", "22:30", 6),
    "foranea_cd_guzman": ("Ciudad Guzmán", 19.7046, -103.4617, 120, "05:30", "20:30", 3),
}


def main():
    rutas = []
    for clave, (nombre, lat, lon, cada, primera, ultima, unidades) in CORRIDAS.items():
        req = urllib.request.Request(OSRM.format(FORANEA[1], FORANEA[0], lon, lat), headers={"User-Agent": UA})
        with urllib.request.urlopen(req, timeout=30) as r:
            ruta = json.load(r)["routes"][0]
        rutas.append({
            "id": clave, "nombre": nombre, "tipo": "foranea", "cada_min": cada, "primera": primera, "ultima": ultima,
            "unidades": unidades, "minutos_osrm": round(ruta["duration"] / 60, 2), "metros": round(ruta["distance"], 1),
            "destino": [lat, lon], "trazo": [[round(la, 5), round(lo, 5)] for lo, la in ruta["geometry"]["coordinates"]],
        })
        print(f"{nombre}: {ruta['distance'] / 1000:.0f} km, {ruta['duration'] / 60:.0f} min, {len(rutas[-1]['trazo'])} puntos")
        time.sleep(1.5)  # cortesía con el servidor de demostración de OSRM
    SALIDA.write_text(json.dumps({"terminal": "foranea", "fuente": "OSRM sobre OpenStreetMap (ODbL)",
                                  "simulado": True, "rutas": rutas}, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")


if __name__ == "__main__":
    main()
