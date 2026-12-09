"""Pipeline E2 (Baseline): Integración geoespacial (GeoPandas + Folium) y linaje Bronce → Plata → Oro.

Procesa los últimos 30 días de operación diaria ERP (releyendo todos los CSV en pandas)
y realiza el cruce espacial en EPSG:6369 (UTM 13N) sobre las farmacias y unidades médicas de
Colima (OpenStreetMap, ODbL 1.0) generando el mapa cartográfico interactivo.
"""
from __future__ import annotations

import datetime as dt
import hashlib
import json
import sys
from pathlib import Path

import folium
import geopandas as gpd
import pandas as pd
from folium.plugins import MarkerCluster

RAIZ = Path(__file__).resolve().parent.parent
EPSG_WGS84 = 4326
EPSG_UTM13N = 6369
BUFFER_M = 1000.0
DIAS_VENTANA = 30

MUNICIPIOS_COORD = {
    "Colima": (19.2433, -103.7250),
    "Villa de Alvarez": (19.2670, -103.7380),
    "Manzanillo": (19.0544, -104.3188),
    "Tecoman": (18.9103, -103.8753),
}

NORM_MUNICIPIO = {
    "Colima": "Colima",
    "Villa de Álvarez": "Villa de Alvarez",
    "Villa de Alvarez": "Villa de Alvarez",
    "Manzanillo": "Manzanillo",
    "Tecomán": "Tecoman",
    "Tecoman": "Tecoman",
}


def sha256_bytes(data: bytes) -> str:
    return hashlib.sha256(data).hexdigest()


def procesar_capa_plata(raiz: Path = RAIZ) -> tuple[gpd.GeoDataFrame, pd.DataFrame, str, str, str]:
    """Lee OSM más reciente y los últimos 30 archivos diarios ERP (modo baseline E2 sin incremental)."""
    bronce_osm_dir = raiz / "data" / "bronce" / "farmacias_osm"
    bronce_erp_dir = raiz / "data" / "bronce" / "erp_simulado" / "diario"
    plata_dir = raiz / "data" / "plata"
    plata_dir.mkdir(parents=True, exist_ok=True)

    archivos_osm = sorted(bronce_osm_dir.glob("*.json"))
    if not archivos_osm:
        raise FileNotFoundError("No hay capturas de farmacias_osm en Bronce.")
    osm_file = archivos_osm[-1]
    osm_bytes = osm_file.read_bytes()
    osm_doc = json.loads(osm_bytes.decode("utf-8"))
    hash_osm = sha256_bytes(osm_bytes)

    df_osm = pd.DataFrame(osm_doc["establecimientos"])
    df_osm["municipio_norm"] = df_osm["municipio"].map(lambda m: NORM_MUNICIPIO.get(m, m))
    df_osm["lineage_archivo_bronce_osm"] = f"data/bronce/farmacias_osm/{osm_file.name}"
    df_osm["lineage_fecha_ingesta_osm_utc"] = osm_doc.get("capturado_utc", "")
    df_osm["lineage_hash_sha256_osm"] = hash_osm

    gdf_osm = gpd.GeoDataFrame(
        df_osm,
        geometry=gpd.points_from_xy(df_osm["lon"], df_osm["lat"]),
        crs=f"EPSG:{EPSG_WGS84}",
    )
    gdf_osm.to_parquet(plata_dir / "establecimientos_salud_colima.parquet", index=False)

    archivos_erp = sorted(bronce_erp_dir.glob("*.csv"))[-DIAS_VENTANA:]
    if not archivos_erp:
        raise FileNotFoundError("No hay archivos diarios de erp_simulado en Bronce.")

    frames = []
    hasher_ventana = hashlib.sha256()
    for p in archivos_erp:
        raw_b = p.read_bytes()
        hasher_ventana.update(p.name.encode("utf-8"))
        hasher_ventana.update(sha256_bytes(raw_b).encode("utf-8"))
        df_d = pd.read_csv(p)
        df_d["lineage_archivo_bronce"] = f"data/bronce/erp_simulado/diario/{p.name}"
        frames.append(df_d)

    df_erp = pd.concat(frames, ignore_index=True)
    df_erp["fecha"] = pd.to_datetime(df_erp["fecha"], errors="coerce")
    df_erp["es_fin_semana"] = df_erp["fecha"].dt.day_of_week.ge(5).astype(int)
    df_erp["es_fin_mes"] = df_erp["fecha"].dt.day.ge(25).astype(int)
    hash_erp = hasher_ventana.hexdigest()
    return gdf_osm, df_erp, osm_file.name, hash_osm, hash_erp


def procesar_capa_oro(
    gdf_osm: gpd.GeoDataFrame,
    df_erp: pd.DataFrame,
    osm_filename: str,
    hash_osm: str,
    hash_erp: str,
    raiz: Path = RAIZ,
) -> tuple[pd.DataFrame, pd.DataFrame]:
    """Calcula cobertura espacial (buffer 1 km en EPSG:6369) y factores de desabasto en Capa Oro."""
    oro_dir = raiz / "data" / "oro"
    oro_dir.mkdir(parents=True, exist_ok=True)

    # 1. Cobertura espacial por municipio de interés
    gdf_utm = gdf_osm.to_crs(epsg=EPSG_UTM13N)
    farmacias_utm = gdf_utm[gdf_utm["categoria"] == "pharmacy"]
    clinicas_utm = gdf_utm[gdf_utm["categoria"].isin(["clinic", "hospital"])]

    centros = gpd.GeoDataFrame(
        [{"municipio": m, "lat": lat, "lon": lon} for m, (lat, lon) in MUNICIPIOS_COORD.items()],
        geometry=gpd.points_from_xy([v[1] for v in MUNICIPIOS_COORD.values()], [v[0] for v in MUNICIPIOS_COORD.values()]),
        crs=f"EPSG:{EPSG_WGS84}",
    ).to_crs(epsg=EPSG_UTM13N)
    centros["buffer_1km"] = centros.geometry.buffer(BUFFER_M)

    cobertura_rows = []
    for _, c in centros.iterrows():
        mun = c["municipio"]
        en_mun = gdf_utm[gdf_utm["municipio_norm"] == mun]
        farm_mun = farmacias_utm[farmacias_utm["municipio_norm"] == mun]
        clin_mun = clinicas_utm[clinicas_utm["municipio_norm"] == mun]
        cerca_centro = int(gdf_utm[gdf_utm.geometry.within(c["buffer_1km"])].shape[0])
        cobertura_rows.append(
            {
                "id_oro": f"COB-{mun[:3].upper()}",
                "municipio": mun,
                "total_establecimientos_osm": int(len(en_mun)),
                "farmacias_osm": int(len(farm_mun)),
                "clinicas_hospitales_osm": int(len(clin_mun)),
                "establecimientos_radio_1km_centro": cerca_centro,
                "lineage_archivo_bronce_osm": f"data/bronce/farmacias_osm/{osm_filename}",
                "lineage_hash_sha256_osm": hash_osm,
            }
        )
    df_cob = pd.DataFrame(cobertura_rows)
    df_cob.to_parquet(oro_dir / "cobertura_farmacias_colima.parquet", index=False)
    df_cob.to_csv(oro_dir / "cobertura_farmacias_colima.csv", index=False)

    # 2. Tabla Oro de factores operativos (municipio × grupo × fin_mes) con linaje a Bronce
    df_erp["tasa_abasto_dia_pct"] = (
        100.0 * df_erp["piezas_dispensadas"] / df_erp["piezas_prescritas"].clip(lower=1)
    )
    fac = (
        df_erp.groupby(["municipio", "grupo_terapeutico", "es_fin_mes"], as_index=False)
        .agg(
            observaciones_dias=("fecha", "count"),
            recetas_totales=("recetas_atendidas", "sum"),
            piezas_prescritas=("piezas_prescritas", "sum"),
            piezas_dispensadas=("piezas_dispensadas", "sum"),
            vales_totales=("vales_emitidos", "sum"),
            tasa_abasto_media_pct=("tasa_abasto_dia_pct", "mean"),
            tiempo_medio_seg=("tiempo_atencion_seg", "mean"),
        )
        .sort_values(["municipio", "grupo_terapeutico", "es_fin_mes"])
        .reset_index(drop=True)
    )
    fac["id_oro"] = [f"FAC-{i+1:03d}" for i in range(len(fac))]
    fac["tasa_abasto_media_pct"] = fac["tasa_abasto_media_pct"].round(2)
    fac["tiempo_medio_seg"] = fac["tiempo_medio_seg"].round(2)
    fac["lineage_ventana_dias"] = DIAS_VENTANA
    fac["lineage_hash_sha256_bronce_erp"] = hash_erp
    fac["lineage_fecha_procesamiento_utc"] = dt.datetime.now(dt.UTC).isoformat(timespec="seconds")
    fac["simulado"] = 1

    fac.to_parquet(oro_dir / "factores_desabasto_oro.parquet", index=False)
    fac.to_csv(oro_dir / "factores_desabasto_oro.csv", index=False)
    return df_cob, fac


def generar_mapa_folium(gdf_osm: gpd.GeoDataFrame, df_cob: pd.DataFrame, raiz: Path = RAIZ) -> Path:
    """Genera mapa interactivo HTML en docs/E2/mapa_farmacias_colima.html."""
    out_html = raiz / "docs" / "E2" / "mapa_farmacias_colima.html"
    out_html.parent.mkdir(parents=True, exist_ok=True)

    mapa = folium.Map(location=[19.18, -103.88], zoom_start=10, tiles="OpenStreetMap")
    cluster = MarkerCluster(name="Farmacias y Unidades Médicas (OSM ODbL)").add_to(mapa)

    colores = {"pharmacy": "red", "hospital": "darkblue", "clinic": "green", "salud": "purple"}
    for _, row in gdf_osm.iterrows():
        cat = row["categoria"]
        popup = (
            f"<b>{row['nombre']}</b><br>"
            f"Categoría: {cat}<br>"
            f"Municipio: {row['municipio_norm']}<br>"
            f"Fuente: OSM ({row['osm_id']})"
        )
        folium.Marker(
            location=[row["lat"], row["lon"]],
            popup=popup,
            icon=folium.Icon(color=colores.get(cat, "gray"), icon="plus-sign"),
        ).add_to(cluster)

    for _, c in df_cob.iterrows():
        lat, lon = MUNICIPIOS_COORD[c["municipio"]]
        folium.Circle(
            location=[lat, lon],
            radius=BUFFER_M,
            color="#722E3B",
            fill=True,
            fill_opacity=0.12,
            tooltip=f"{c['municipio']}: {c['establecimientos_radio_1km_centro']} unidades en radio 1 km",
        ).add_to(mapa)

    folium.LayerControl().add_to(mapa)
    mapa.save(str(out_html))
    return out_html


def ejecutar(raiz: Path = RAIZ) -> dict:
    gdf_osm, df_erp, osm_name, h_osm, h_erp = procesar_capa_plata(raiz)
    df_cob, fac = procesar_capa_oro(gdf_osm, df_erp, osm_name, h_osm, h_erp, raiz)
    mapa_path = generar_mapa_folium(gdf_osm, df_cob, raiz)
    return {
        "establecimientos_osm": len(gdf_osm),
        "filas_erp_30d": len(df_erp),
        "coberturas_oro": len(df_cob),
        "factores_oro": len(fac),
        "mapa_html": str(mapa_path.relative_to(raiz)),
    }


if __name__ == "__main__":
    if "--test" in sys.argv:
        assert NORM_MUNICIPIO["Villa de Álvarez"] == "Villa de Alvarez"
        print("ok")
    else:
        print(json.dumps(ejecutar(), indent=2, ensure_ascii=False))
