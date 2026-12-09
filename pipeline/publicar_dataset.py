"""Publicador de Dataset Curado (E3): Frictionless Data Package con licencias abiertas y SHA-256."""
from __future__ import annotations

import csv
import hashlib
import json
import shutil
from pathlib import Path

import geopandas as gpd

RAIZ = Path(__file__).resolve().parent.parent

DICCIONARIO = [
    ("serie_mensual_oro.csv", "periodo", "string", "Mes de observación en formato AAAA-MM (2023-01 a 2026-11)"),
    ("serie_mensual_oro.csv", "grupo_terapeutico", "string", "Grupo terapéutico del Cuadro Básico (5 categorías)"),
    ("serie_mensual_oro.csv", "macro_categoria", "string", "Jerarquía conceptual de nivel superior"),
    ("serie_mensual_oro.csv", "recetas_atendidas", "integer", "Total de recetas atendidas en el mes (simulado=1)"),
    ("serie_mensual_oro.csv", "piezas_prescritas", "integer", "Piezas solicitadas en receta (simulado=1)"),
    ("serie_mensual_oro.csv", "piezas_dispensadas", "integer", "Piezas efectivamente entregadas (simulado=1)"),
    ("serie_mensual_oro.csv", "vales_emitidos", "integer", "Vales generados por desabasto parcial o total (simulado=1)"),
    ("serie_mensual_oro.csv", "tasa_abasto_pct", "number", "Porcentaje de piezas dispensadas sobre prescritas"),
    ("serie_mensual_oro.csv", "tiempo_atencion_medio_seg", "number", "Tiempo promedio de atención en ventanilla (segundos)"),
    ("serie_mensual_oro.csv", "costo_estimado_mxn", "number", "Costo estimado de salida indexado al INPC (MXN)"),
    ("serie_mensual_oro.csv", "valor_comercial_mxn", "number", "Valor comercial equivalente de salida (MXN)"),
    ("serie_mensual_oro.csv", "inpc_general", "number", "INPC General mensual real (INEGI, base 2q jul 2018=100)"),
    ("serie_mensual_oro.csv", "inpc_mercancias", "number", "INPC subíndice Mercancías mensual real (INEGI)"),
    ("serie_mensual_oro.csv", "temp_media_c", "number", "Temperatura media mensual real en Colima (°C, Open-Meteo)"),
    ("serie_mensual_oro.csv", "precipitacion_mm_mes", "number", "Precipitación mensual acumulada real en Colima (mm, Open-Meteo)"),
    ("serie_mensual_oro.csv", "simulado", "integer", "Indicador de origen operativo simulado (1=simulado, 0=real)"),
    ("factores_desabasto_oro.csv", "id_oro", "string", "Identificador único de celda factorial en Capa Oro"),
    ("factores_desabasto_oro.csv", "municipio", "string", "Municipio de Colima analizado"),
    ("factores_desabasto_oro.csv", "grupo_terapeutico", "string", "Grupo terapéutico"),
    ("factores_desabasto_oro.csv", "es_fin_mes", "integer", "1 si día >= 25 (cierre de mes), 0 resto del mes"),
    ("factores_desabasto_oro.csv", "tasa_abasto_media_pct", "number", "Tasa media de surtido (%) en la ventana de 30 días"),
    ("factores_desabasto_oro.csv", "tiempo_medio_seg", "number", "Tiempo medio de atención en ventanilla (segundos)"),
    ("factores_desabasto_oro.csv", "lineage_hash_sha256_bronce_erp", "string", "Firma SHA-256 determinista de los archivos Bronce origen"),
    ("cobertura_farmacias_colima.csv", "id_oro", "string", "Identificador de cobertura municipal"),
    ("cobertura_farmacias_colima.csv", "municipio", "string", "Municipio de Colima"),
    ("cobertura_farmacias_colima.csv", "total_establecimientos_osm", "integer", "Total de farmacias, clínicas y hospitales OSM"),
    ("cobertura_farmacias_colima.csv", "farmacias_osm", "integer", "Conteo de farmacias OSM"),
    ("cobertura_farmacias_colima.csv", "clinicas_hospitales_osm", "integer", "Conteo de clínicas y hospitales OSM"),
    ("cobertura_farmacias_colima.csv", "establecimientos_radio_1km_centro", "integer", "Unidades dentro de buffer 1 km (EPSG:6369)"),
    ("establecimientos_salud_colima.geojson", "nombre", "string", "Nombre público del establecimiento en OpenStreetMap"),
    ("establecimientos_salud_colima.geojson", "categoria", "string", "pharmacy, clinic, hospital o salud"),
    ("establecimientos_salud_colima.geojson", "municipio_norm", "string", "Municipio normalizado"),
    ("establecimientos_salud_colima.geojson", "lat", "number", "Latitud WGS84 (EPSG:4326)"),
    ("establecimientos_salud_colima.geojson", "lon", "number", "Longitud WGS84 (EPSG:4326)"),
]


def publicar(raiz: Path = RAIZ) -> dict:
    oro = raiz / "data" / "oro"
    plata = raiz / "data" / "plata"
    ds = raiz / "dataset"
    ds.mkdir(parents=True, exist_ok=True)

    for fname in ("serie_mensual_oro.csv", "factores_desabasto_oro.csv", "cobertura_farmacias_colima.csv"):
        shutil.copy2(oro / fname, ds / fname)

    gdf = gpd.read_parquet(plata / "establecimientos_salud_colima.parquet")
    gdf.to_file(ds / "establecimientos_salud_colima.geojson", driver="GeoJSON")

    # Diccionario de datos
    with (ds / "diccionario_datos.csv").open("w", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        w.writerow(["archivo", "columna", "tipo", "descripcion"])
        w.writerows(DICCIONARIO)

    # Licencias explícitas
    lic_md = (
        "# Licencias del Dataset — FarmaControl Observatorio\n\n"
        "- **`establecimientos_salud_colima.geojson` y métricas derivadas OSM (`cobertura_farmacias_colima.csv`):** "
        "**ODbL 1.0** (*Open Data Commons Open Database License*, © OpenStreetMap contributors).\n"
        "- **`serie_mensual_oro.csv` (componentes INPC INEGI y Open-Meteo):** Datos abiertos INEGI y Open-Meteo (**CC BY 4.0**).\n"
        "- **Métricas operativas farmacéuticas (`simulado=1`) y documentación:** **CC BY 4.0** (*Creative Commons Attribution 4.0 International*).\n"
    )
    (ds / "LICENSE.md").write_text(lic_md, encoding="utf-8")

    readme_ds = (
        "# Dataset publicado — FarmaControl Observatorio\n\n"
        "Paquete Frictionless Data Package con datos públicos abiertos de precios/clima (reales), "
        "infraestructura de salud geoespacial de Colima (OSM ODbL 1.0) y operación farmacéutica "
        "simulada (`simulado=1`, Cero PII).\n\n"
        "Ver ficha técnica completa en [`../docs/E3/datasheet.md`](../docs/E3/datasheet.md).\n"
    )
    (ds / "README.md").write_text(readme_ds, encoding="utf-8")

    archivos_pub = [
        "serie_mensual_oro.csv",
        "factores_desabasto_oro.csv",
        "cobertura_farmacias_colima.csv",
        "establecimientos_salud_colima.geojson",
        "diccionario_datos.csv",
    ]
    recursos = []
    sums = []
    for name in archivos_pub:
        p = ds / name
        raw = p.read_bytes()
        sha = hashlib.sha256(raw).hexdigest()
        sums.append(f"{sha}  {name}")
        lic = "ODbL-1.0" if "colima" in name else "CC-BY-4.0"
        recursos.append({"name": name.split(".")[0], "path": name, "bytes": len(raw), "hash": f"sha256:{sha}", "license": lic})

    pkg = {
        "name": "farmacias-erp-observatorio-colima",
        "title": "FarmaControl Observatorio: abasto, precios INPC y red de salud en Colima",
        "version": "1.0.0",
        "description": "Dataset multimodal integrado: INEGI INPC, Open-Meteo Colima, OpenStreetMap (ODbL) y operación ERP simulada (simulado=1, Cero PII).",
        "licenses": [
            {"name": "CC-BY-4.0", "title": "Creative Commons Attribution 4.0"},
            {"name": "ODbL-1.0", "title": "Open Data Commons Open Database License 1.0"},
        ],
        "resources": recursos,
    }
    (ds / "datapackage.json").write_text(json.dumps(pkg, indent=2, ensure_ascii=False), encoding="utf-8")
    (ds / "SHA256SUMS.txt").write_text("\n".join(sums) + "\n", encoding="utf-8")
    return {"archivos_publicados": len(archivos_pub), "recursos": [r["path"] for r in recursos]}


if __name__ == "__main__":
    print(json.dumps(publicar(), indent=2, ensure_ascii=False))
