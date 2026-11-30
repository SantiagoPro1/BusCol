"""Publica el dataset curado de BusCol (Entrega E3) en `dataset/`.

Toma Plata y Oro ya generados por `pipeline_e3.py` y los deja en formatos abiertos, con un
Data Package de Frictionless (`datapackage.json`), diccionario de datos, licencias por archivo y
sumas SHA-256. La ficha técnica completa está en docs/E3/datasheet.md.

Uso: python extractores/pipeline_e3.py && python extractores/publicar_dataset.py [--zip]
"""
from __future__ import annotations

import argparse
import hashlib
import json
import sys
import zipfile
from pathlib import Path

import geopandas as gpd
import pandas as pd

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pipeline_e3 as p  # noqa: E402

RAIZ = p.RAIZ
DESTINO = RAIZ / "dataset"
NOMBRE = "buscol-colima-rutas-suburbanas"
VERSION_DATASET = "1.0.0"

ODBL = {"name": "ODbL-1.0", "title": "Open Data Commons Open Database License 1.0",
        "path": "https://opendatacommons.org/licenses/odbl/1-0/"}
CC_BY = {"name": "CC-BY-4.0", "title": "Creative Commons Attribution 4.0",
         "path": "https://creativecommons.org/licenses/by/4.0/"}
FUENTE_OSM = {"title": "OpenStreetMap contributors (Overpass API)", "path": "https://www.openstreetmap.org/copyright"}
FUENTE_OSRM = {"title": "OSRM sobre OpenStreetMap", "path": "https://project-osrm.org/"}
FUENTE_SIM = {"title": "Simulador BusCol (extractores/gps_simulado.py)",
              "path": "https://github.com/SantiagoPro1/BusCol/blob/main/extractores/gps_simulado.py"}

# (archivo, descripción, licencia, fuentes, {columna: (tipo frictionless, descripción)})
RECURSOS = [
    ("viajes_simulados.csv",
     "Viajes simulados limpios (Capa Plata): un registro por viaje de camión desde la Central Los Rojos. "
     "SIMULADOS: no son observaciones de GPS real.", CC_BY, [FUENTE_SIM, FUENTE_OSRM], {
         "fecha": ("date", "Día de operación (hora de Colima)."),
         "ruta": ("string", "Ruta suburbana: villa_de_alvarez, comala, coquimatlan, cuauhtemoc, ixtlahuacan, tecoman, minatitlan, manzanillo."),
         "tipo": ("string", "metropolitana (zona conurbada) o foranea (otro municipio)."),
         "unidad": ("string", "Identificador ficticio de la unidad (SIM-XXX-NN). No identifica a ningún vehículo ni chofer real."),
         "salida_programada": ("datetime", "Hora programada de salida, ISO 8601 con zona (UTC−06:00)."),
         "salida_real": ("datetime", "Hora simulada de salida real, ISO 8601 con zona."),
         "llegada_real": ("datetime", "Hora simulada de llegada al destino, ISO 8601 con zona."),
         "minutos": ("number", "Duración simulada del recorrido, en minutos."),
         "minutos_base": ("number", "Duración base sin tráfico (OSRM × 1.35 + paradas), en minutos."),
         "retraso_min": ("number", "Llegada real menos llegada programada, en minutos (negativo = adelantado)."),
         "incidente": ("integer", "1 si el simulador agregó un incidente de 10–40 min (2 % de los viajes)."),
         "simulado": ("integer", "Siempre 1: marca explícita de dato simulado."),
         "archivo_bronce": ("string", "Archivo de origen en data/bronce/gps_simulado/viajes/."),
         "sha256_bronce": ("string", "SHA-256 del archivo de origen en Bronce (linaje verificable)."),
     }),
    ("paradas_colima.csv",
     "Paradas de autobús del estado de Colima registradas en OpenStreetMap (Capa Plata).", ODBL, [FUENTE_OSM], {
         "id_parada_plata": ("string", "Identificador estable: osm_node_<id>."),
         "osm_id": ("integer", "Id del nodo en OpenStreetMap."),
         "nombre": ("string", "Nombre en OSM, o 'Parada s/n'."),
         "operador": ("string", "Etiqueta operator de OSM, o 'Sin operador asignado'."),
         "red": ("string", "Etiqueta network de OSM, o 'Transporte Colima'."),
         "tiene_refugio": ("integer", "1 si OSM marca shelter=yes."),
         "tiene_banca": ("integer", "1 si OSM marca bench=yes."),
         "latitud": ("number", "WGS84 (EPSG:4326)."),
         "longitud": ("number", "WGS84 (EPSG:4326)."),
         "origen_bronce_archivo": ("string", "Captura de Bronce de la que sale el registro."),
         "origen_bronce_id": ("string", "node/<id> en la respuesta cruda de Overpass."),
         "fecha_ingesta_utc": ("datetime", "Momento de la captura en Overpass (UTC)."),
         "sha256_bronce": ("string", "SHA-256 de la captura de Bronce."),
     }),
    ("paradas_colima.geojson", "Las mismas paradas como puntos GeoJSON (EPSG:4326).", ODBL, [FUENTE_OSM], None),
    ("rutas_suburbanas.geojson",
     "Trazo vial aproximado de las 8 rutas suburbanas desde Los Rojos (OSRM). No es el recorrido oficial.",
     ODBL, [FUENTE_OSRM, FUENTE_OSM], None),
    ("cobertura_rutas_paradas.csv",
     "Capa Oro: paradas OSM dentro de un corredor de 300 m de cada ruta, densidad por km y linaje.", ODBL,
     [FUENTE_OSM, FUENTE_OSRM], {
         "id_oro": ("string", "ORO_COB_<RUTA>."),
         "ruta": ("string", "Ruta suburbana."),
         "tipo": ("string", "metropolitana o foranea."),
         "municipio_destino": ("string", "Municipio al que llega la ruta."),
         "distancia_km": ("number", "Longitud del trazo OSRM."),
         "duracion_base_min": ("number", "Duración OSRM sin tráfico."),
         "paradas_en_corredor_300m": ("integer", "Paradas OSM a ≤ 300 m del trazo (EPSG:6369)."),
         "densidad_paradas_por_km": ("number", "paradas_en_corredor_300m / distancia_km."),
         "paradas_con_refugio": ("integer", "De esas, cuántas tienen refugio en OSM."),
         "paradas_con_banca": ("integer", "De esas, cuántas tienen banca en OSM."),
         "lineage_origen_bronce_fuente": ("string", "Fuentes de Bronce."),
         "lineage_archivo_bronce_paradas": ("string", "Captura de paradas usada."),
         "lineage_fecha_ingesta_bronce_utc": ("datetime", "Fecha de esa captura."),
         "lineage_muestra_nodos_bronce": ("string", "Hasta 5 nodos de origen (node/<id>)."),
         "lineage_total_nodos_asociados": ("integer", "Total de nodos asociados."),
         "lineage_sha256_bronce_paradas": ("string", "SHA-256 de la captura de paradas."),
         "lineage_sha256_referencia_trazos": ("string", "SHA-256 de data/referencia/trazos_osrm.json."),
         "lineage_hash_sha256": ("string", "SHA-256 de ruta|total|sha_paradas|sha_trazos|versión (recalculable)."),
         "pipeline_version": ("string", "Versión del pipeline que generó el registro."),
     }),
    ("factores_retraso.csv",
     "Capa Oro: retraso por ruta × hora pico × fin de semana en los últimos 30 días de viajes SIMULADOS.", CC_BY,
     [FUENTE_SIM], {
         "ruta": ("string", "Ruta suburbana."),
         "tipo": ("string", "metropolitana o foranea."),
         "es_pico": ("integer", "1 si la salida real cae en 7–10, 13–16 o 18–20 h (hora de Colima)."),
         "es_fin_semana": ("integer", "1 si es sábado o domingo."),
         "total_viajes": ("integer", "Viajes en la combinación."),
         "retraso_medio_min": ("number", "Media del retraso, minutos (2 decimales)."),
         "retraso_std_min": ("number", "Desviación estándar muestral del retraso."),
         "retraso_max_min": ("number", "Máximo retraso."),
         "duracion_media_min": ("number", "Duración media del recorrido."),
         "id_oro": ("string", "ORO_FAC_NNN."),
         "lineage_origen_bronce": ("string", "Carpeta de Bronce."),
         "lineage_periodos_agregados": ("string", "Días agregados (primer y último archivo)."),
         "lineage_fecha_ingesta_primer_lote": ("datetime", "Primera salida programada de la ventana."),
         "lineage_datos_hasta": ("datetime", "Última llegada de la ventana."),
         "lineage_registros_rechazados_ventana": ("integer", "Registros de la ventana enviados a cuarentena."),
         "lineage_sha256_ventana": ("string", "SHA-256 de la concatenación de los SHA-256 de los archivos de la ventana."),
         "lineage_hash_sha256": ("string", "SHA-256 de id|ruta|sha_ventana|versión (recalculable)."),
         "pipeline_version": ("string", "Versión del pipeline."),
     }),
]


def _iso(serie: pd.Series) -> pd.Series:
    return serie.map(lambda t: t.isoformat() if pd.notna(t) else "")


def _escribir(p: Path, texto: str):
    """Siempre con saltos de línea LF, para que `sha256sum -c` funcione igual en cualquier sistema."""
    p.write_bytes(texto.encode("utf-8"))


def sha256_archivo(p: Path) -> str:
    return hashlib.sha256(p.read_bytes()).hexdigest()


def publicar(crear_zip: bool = False) -> Path:
    r = p.Rutas(RAIZ)
    DESTINO.mkdir(exist_ok=True)

    viajes = p.leer_plata_viajes(r)
    for c in p.FECHAS:
        viajes[c] = _iso(viajes[c].dt.tz_convert(p.TZ_COLIMA))
    viajes = viajes[p.COLUMNAS_VIAJES + ["archivo_bronce", "sha256_bronce"]].sort_values(
        ["fecha", "ruta", "salida_programada", "unidad"]).astype({"fecha": str, "ruta": str, "tipo": str, "unidad": str})
    viajes.to_csv(DESTINO / "viajes_simulados.csv", index=False, lineterminator="\n")

    paradas = gpd.read_parquet(r.plata / "paradas_colima.parquet")
    paradas.drop(columns="geometry").to_csv(DESTINO / "paradas_colima.csv", index=False, lineterminator="\n")
    paradas[["id_parada_plata", "osm_id", "nombre", "operador", "tiene_refugio", "tiene_banca", "geometry"]].to_file(
        DESTINO / "paradas_colima.geojson", driver="GeoJSON")
    rutas = gpd.read_parquet(r.plata / "rutas_trazos.parquet")
    rutas[["ruta", "tipo", "municipio_destino", "distancia_metros", "duracion_base_minutos", "geometry"]].to_file(
        DESTINO / "rutas_suburbanas.geojson", driver="GeoJSON")
    pd.read_csv(r.oro / "cobertura_rutas_paradas.csv").to_csv(DESTINO / "cobertura_rutas_paradas.csv", index=False, lineterminator="\n")
    pd.read_csv(r.oro / "factores_retraso_oro.csv").to_csv(DESTINO / "factores_retraso.csv", index=False, lineterminator="\n")

    dicc, recursos = [], []
    for archivo, desc, lic, fuentes, campos in RECURSOS:
        ruta = DESTINO / archivo
        rec = {"name": archivo.rsplit(".", 1)[0].replace("_", "-") + ("-geojson" if archivo.endswith(".geojson") else ""),
               "path": archivo, "description": desc, "licenses": [lic], "sources": fuentes,
               "bytes": ruta.stat().st_size, "hash": "sha256:" + sha256_archivo(ruta)}
        if archivo.endswith(".csv"):
            df = pd.read_csv(ruta, nrows=0)
            assert list(df.columns) == list(campos), f"{archivo}: columnas distintas al diccionario"
            rec |= {"format": "csv", "mediatype": "text/csv", "encoding": "utf-8",
                    "schema": {"fields": [{"name": c, "type": t, "description": d} for c, (t, d) in campos.items()]}}
            rec["filas"] = sum(1 for _ in ruta.open(encoding="utf-8")) - 1
            dicc += [{"archivo": archivo, "columna": c, "tipo": t, "descripcion": d} for c, (t, d) in campos.items()]
        else:
            rec |= {"format": "geojson", "mediatype": "application/geo+json"}
        recursos.append(rec)
    pd.DataFrame(dicc).to_csv(DESTINO / "diccionario_datos.csv", index=False, lineterminator="\n")

    ejec = json.loads((r.oro / "_ejecucion.json").read_text(encoding="utf-8"))
    paquete = {
        "name": NOMBRE,
        "title": "BusCol: rutas suburbanas desde la Central Los Rojos (Colima, México)",
        "description": ("Paradas de autobús (OpenStreetMap), trazos de 8 rutas suburbanas, cobertura de paradas por "
                        "corredor de 300 m y viajes SIMULADOS con su agregación de retrasos. Ver docs/E3/datasheet.md."),
        "version": VERSION_DATASET,
        "homepage": "https://github.com/SantiagoPro1/BusCol",
        "keywords": ["transporte público", "Colima", "autobuses", "OpenStreetMap", "datos simulados"],
        "contributors": [{"title": "Joel Emiliano Salazar Figueroa", "role": "author"},
                         {"title": "Santiago García García", "role": "author"}],
        "licenses": [ODBL, CC_BY],
        "created": ejec["ejecutado_utc"],
        "pipeline_version": p.VERSION,
        "spatial": {"crs": "EPSG:4326", "bbox": [-104.8, 18.6, -103.4, 19.6]},
        "temporal": {"inicio": viajes["fecha"].min(), "fin": viajes["fecha"].max()},
        "resources": recursos,
    }
    _escribir(DESTINO / "datapackage.json", json.dumps(paquete, ensure_ascii=False, indent=2) + "\n")
    archivos = sorted(f for f in DESTINO.iterdir() if f.is_file() and f.name not in ("SHA256SUMS.txt",) and f.suffix != ".zip")
    _escribir(DESTINO / "SHA256SUMS.txt", "".join(f"{sha256_archivo(f)}  {f.name}\n" for f in archivos))
    print(f"dataset/ → {len(recursos)} recursos · {len(viajes):,} viajes · {len(paradas)} paradas · {len(rutas)} rutas")

    if crear_zip:
        z = DESTINO / f"{NOMBRE}-v{VERSION_DATASET}.zip"
        with zipfile.ZipFile(z, "w", zipfile.ZIP_DEFLATED) as zf:
            for f in sorted(DESTINO.iterdir()):
                if f.is_file() and f.suffix != ".zip":
                    zf.write(f, f"{NOMBRE}/{f.name}")
        print(f"zip → {z} ({z.stat().st_size / 1e6:.1f} MB)")
        return z
    return DESTINO


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--zip", action="store_true", help="además empaqueta dataset/ en un .zip para el release")
    publicar(ap.parse_args().zip)
