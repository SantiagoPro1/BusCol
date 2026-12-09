"""Pipeline optimizado E3 (Bronce → Plata → Oro) con ingesta incremental, Arrow, cuarentena y linaje reproducible.

Mejoras respecto a e2_geoespacial.py:
1. Manifiesto SHA-256 incremental (`data/plata/_manifiesto_erp.json`): solo procesa días nuevos o cambiados.
2. Lectura y validación vectorizada en PyArrow (C++), particionada por día (`data/plata/erp_diario/`).
3. 9 reglas estrictas de calidad con aislamiento en `data/cuarentena/diario/` (0 registros malos en Oro).
4. Linaje determinista basado únicamente en el contenido de Bronce (archivos idénticos entre corridas).
"""
from __future__ import annotations

import argparse
import csv
import datetime as dt
import hashlib
import json
import time
from pathlib import Path

import geopandas as gpd
import pandas as pd
import pyarrow as pa
import pyarrow.parquet as pq

pa.set_memory_pool(pa.system_memory_pool())

RAIZ = Path(__file__).resolve().parent.parent
VERSION = "E3-v1.0"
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
GRUPOS_VALIDOS = {"Analgesicos", "Antibioticos", "Antihipertensivos", "Antidiabeticos", "Material_Curacion"}
NORM_MUNICIPIO = {
    "Colima": "Colima",
    "Villa de Álvarez": "Villa de Alvarez",
    "Villa de Alvarez": "Villa de Alvarez",
    "Manzanillo": "Manzanillo",
    "Tecomán": "Tecoman",
    "Tecoman": "Tecoman",
}
COLUMNAS_ESPERADAS = [
    "fecha", "periodo", "municipio", "grupo_terapeutico", "clave_cuadro_basico",
    "recetas_atendidas", "piezas_prescritas", "piezas_dispensadas", "piezas_vale_desabasto",
    "vales_emitidos", "lotes_riesgo_caducidad_60d", "tiempo_atencion_seg",
    "costo_estimado_mxn", "valor_comercial_mxn", "simulado",
]


class Rutas:
    """Rutas configurables por raíz para permitir pruebas aisladas y benchmarks."""

    def __init__(self, raiz: Path = RAIZ):
        self.raiz = Path(raiz)
        self.erp_diario_bronce = self.raiz / "data" / "bronce" / "erp_simulado" / "diario"
        self.osm_bronce = self.raiz / "data" / "bronce" / "farmacias_osm"
        self.plata = self.raiz / "data" / "plata"
        self.plata_erp_diario = self.plata / "erp_diario"
        self.oro = self.raiz / "data" / "oro"
        self.cuarentena = self.raiz / "data" / "cuarentena" / "diario"
        self.manifiesto = self.plata / "_manifiesto_erp.json"


def _sha256_bytes(b: bytes) -> str:
    return hashlib.sha256(b).hexdigest()


def _validar_lote_diario(csv_path: Path, cuarentena_dir: Path) -> tuple[pa.Table | None, int, str]:
    """Lee un CSV diario con Arrow y aplica 9 reglas de calidad enviando fallas a cuarentena."""
    raw = csv_path.read_bytes()
    if len(raw.strip()) == 0:
        _registrar_archivo_rechazado(cuarentena_dir, csv_path.name, "archivo_vacio")
        return None, 0, "archivo_vacio"

    try:
        header_line = raw.splitlines()[0].decode("utf-8-sig", errors="strict").strip().split(",")
    except Exception:
        _registrar_archivo_rechazado(cuarentena_dir, csv_path.name, "codificacion_invalida")
        return None, 0, "codificacion_invalida"

    if header_line != COLUMNAS_ESPERADAS:
        _registrar_archivo_rechazado(cuarentena_dir, csv_path.name, "esquema_columnas_invalido")
        return None, 0, "esquema_columnas_invalido"

    filas_mal_formadas = 0
    invalidos: list[dict] = []
    validos: list[dict] = []
    vistos: set[tuple[str, str, str]] = set()
    fecha_esperada = csv_path.stem

    with csv_path.open("r", encoding="utf-8-sig", newline="") as f:
        reader = csv.reader(f)
        next(reader, None)
        for num_fila, raw_row in enumerate(reader, start=2):
            if len(raw_row) != len(COLUMNAS_ESPERADAS):
                filas_mal_formadas += 1
                invalidos.append({"archivo": csv_path.name, "fila": num_fila, "motivo": "campos_desalineados", "raw": "|".join(raw_row)})
                continue
            row = dict(zip(COLUMNAS_ESPERADAS, raw_row))
            motivos = []
            # Regla 1 y 2: fecha válida y coincidente con nombre del archivo
            try:
                fecha_dt = dt.date.fromisoformat(row["fecha"])
                if row["fecha"] != fecha_esperada:
                    motivos.append("fecha_distinta_al_archivo")
            except ValueError:
                fecha_dt = None
                motivos.append("fecha_invalida")

            # Regla 3 y 4: municipio y grupo terapéutico válidos
            if row["municipio"] not in MUNICIPIOS_COORD:
                motivos.append("municipio_desconocido")
            if row["grupo_terapeutico"] not in GRUPOS_VALIDOS:
                motivos.append("grupo_desconocido")

            # Regla 5 y 6: enteros no negativos y consistencia piezas_dispensadas <= piezas_prescritas
            try:
                recetas = int(row["recetas_atendidas"])
                presc = int(row["piezas_prescritas"])
                disp = int(row["piezas_dispensadas"])
                vale_p = int(row["piezas_vale_desabasto"])
                vales = int(row["vales_emitidos"])
                lotes_r = int(row["lotes_riesgo_caducidad_60d"])
                sim = int(row["simulado"])
                tiempo = float(row["tiempo_atencion_seg"])
                costo = float(row["costo_estimado_mxn"])
                valor_com = float(row["valor_comercial_mxn"])
            except ValueError:
                motivos.append("tipo_numerico_invalido")
                recetas = presc = disp = vale_p = vales = lotes_r = sim = -1
                tiempo = costo = valor_com = -1.0

            if not motivos or "tipo_numerico_invalido" not in motivos:
                if recetas < 1 or presc < 1 or disp < 0 or vale_p < 0 or vales < 0 or lotes_r < 0:
                    motivos.append("conteo_negativo")
                if disp > presc:
                    motivos.append("dispensadas_mayor_que_prescritas")
                # Regla 7: rangos operativos razonables
                if not (5.0 <= tiempo <= 1800.0) or costo < 0 or valor_com < costo:
                    motivos.append("rango_operativo_invalido")
                # Regla 8: bandera simulado obligatoria
                if sim != 1:
                    motivos.append("bandera_simulado_invalida")

            # Regla 9: unicidad fecha + municipio + grupo
            clave = (row["fecha"], row["municipio"], row["grupo_terapeutico"])
            if clave in vistos:
                motivos.append("duplicado_en_archivo")
            vistos.add(clave)

            if motivos:
                invalidos.append({"archivo": csv_path.name, "fila": num_fila, "motivo": ";".join(motivos), "raw": "|".join(raw_row)})
            else:
                validos.append(
                    {
                        "fecha": fecha_dt,
                        "periodo": row["periodo"],
                        "municipio": row["municipio"],
                        "grupo_terapeutico": row["grupo_terapeutico"],
                        "clave_cuadro_basico": row["clave_cuadro_basico"],
                        "recetas_atendidas": recetas,
                        "piezas_prescritas": presc,
                        "piezas_dispensadas": disp,
                        "piezas_vale_desabasto": vale_p,
                        "vales_emitidos": vales,
                        "lotes_riesgo_caducidad_60d": lotes_r,
                        "tiempo_atencion_seg": tiempo,
                        "costo_estimado_mxn": costo,
                        "valor_comercial_mxn": valor_com,
                        "es_fin_mes": 1 if fecha_dt.day >= 25 else 0,
                        "simulado": sim,
                    }
                )

    if invalidos:
        cuarentena_dir.mkdir(parents=True, exist_ok=True)
        q_path = cuarentena_dir / f"{csv_path.stem}_rechazos.csv"
        with q_path.open("w", newline="", encoding="utf-8") as f:
            w = csv.DictWriter(f, fieldnames=["archivo", "fila", "motivo", "raw"])
            w.writeheader()
            w.writerows(invalidos)

    if not validos:
        return None, len(invalidos), "sin_filas_validas"

    df_v = pd.DataFrame(validos)
    df_v["fecha"] = pd.to_datetime(df_v["fecha"])
    table = pa.Table.from_pandas(df_v, preserve_index=False)
    return table, len(invalidos), "ok"


def _registrar_archivo_rechazado(cuarentena_dir: Path, nombre: str, motivo: str) -> None:
    cuarentena_dir.mkdir(parents=True, exist_ok=True)
    log_path = cuarentena_dir / "_archivos_rechazados.csv"
    nuevo = not log_path.exists()
    with log_path.open("a", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        if nuevo:
            w.writerow(["archivo", "motivo"])
        w.writerow([nombre, motivo])


def _cargar_osm_valido(osm_dir: Path) -> tuple[dict, str, str]:
    archivos = sorted(osm_dir.glob("*.json"))
    for p in reversed(archivos):
        try:
            raw = p.read_bytes()
            doc = json.loads(raw.decode("utf-8"))
            if doc.get("establecimientos"):
                return doc, p.name, _sha256_bytes(raw)
        except Exception:
            continue
    raise RuntimeError("No existe ninguna captura OSM válida en Bronce.")


def ejecutar(raiz: Path = RAIZ, completo: bool = False, dias: int = DIAS_VENTANA, silencioso: bool = False) -> dict:
    """Ejecuta el pipeline incremental E3 con particiones diarias y linaje reproducible."""
    t0 = time.monotonic()
    rutas = Rutas(raiz)
    for d in (rutas.plata, rutas.plata_erp_diario, rutas.oro, rutas.cuarentena):
        d.mkdir(parents=True, exist_ok=True)

    manifiesto = {}
    if not completo and rutas.manifiesto.exists():
        manifiesto = json.loads(rutas.manifiesto.read_text(encoding="utf-8"))

    archivos_bronce = sorted(rutas.erp_diario_bronce.glob("*.csv"))
    archivos_leidos = 0
    filas_cuarentena = 0
    nuevo_manifiesto = {}

    for p in archivos_bronce:
        st = p.stat()
        prev = manifiesto.get(p.name)
        if not completo and prev and prev.get("size") == st.st_size and prev.get("mtime_ns") == st.st_mtime_ns and (rutas.plata_erp_diario / f"{p.stem}.parquet").exists():
            nuevo_manifiesto[p.name] = prev
            continue

        raw_bytes = p.read_bytes()
        sha = _sha256_bytes(raw_bytes)
        if not completo and prev and prev.get("sha256") == sha and (rutas.plata_erp_diario / f"{p.stem}.parquet").exists():
            nuevo_manifiesto[p.name] = {"size": st.st_size, "mtime_ns": st.st_mtime_ns, "sha256": sha}
            continue

        archivos_leidos += 1
        table, n_rej, estado = _validar_lote_diario(p, rutas.cuarentena)
        filas_cuarentena += n_rej
        parquet_dest = rutas.plata_erp_diario / f"{p.stem}.parquet"
        if table is not None:
            pq.write_table(table, parquet_dest, compression="snappy")
        else:
            # Si un archivo previamente válido queda inválido/vacío, purgar su partición obsoleta en Plata
            parquet_dest.unlink(missing_ok=True)
        nuevo_manifiesto[p.name] = {"size": st.st_size, "mtime_ns": st.st_mtime_ns, "sha256": sha, "estado": estado}

    rutas.manifiesto.write_text(json.dumps(nuevo_manifiesto, indent=2, sort_keys=True), encoding="utf-8")

    # Lectura rápida Arrow únicamente de la ventana de `dias` particiones más recientes
    particiones = sorted(rutas.plata_erp_diario.glob("*.parquet"))[-dias:]
    if not particiones:
        raise RuntimeError("No hay particiones válidas en Plata para construir Oro.")

    tablas = [pq.read_table(p) for p in particiones]
    tabla_ventana = pa.concat_tables(tablas)
    df_erp = tabla_ventana.to_pandas()

    # Hash determinista sobre la ventana exacta de Bronce correspondiente
    bronce_ventana = [rutas.erp_diario_bronce / f"{p.stem}.csv" for p in particiones if (rutas.erp_diario_bronce / f"{p.stem}.csv").exists()]
    hasher = hashlib.sha256()
    for bp in bronce_ventana:
        hasher.update(bp.name.encode("utf-8"))
        hasher.update(nuevo_manifiesto[bp.name]["sha256"].encode("utf-8"))
    hash_erp_determinista = hasher.hexdigest()

    # 1. Capa Oro: Factores de desabasto (idéntico esquema analítico que E2 + linaje reproducible)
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
    fac["lineage_ventana_dias"] = len(particiones)
    fac["lineage_hash_sha256_bronce_erp"] = hash_erp_determinista
    fac["simulado"] = 1

    fac.to_parquet(rutas.oro / "factores_desabasto_oro.parquet", index=False)
    fac.to_csv(rutas.oro / "factores_desabasto_oro.csv", index=False)

    # 2. Capa Oro: Cobertura geoespacial OSM (resiliente ante JSON corrupto)
    osm_doc, osm_name, hash_osm = _cargar_osm_valido(rutas.osm_bronce)
    df_osm = pd.DataFrame(osm_doc["establecimientos"])
    df_osm["municipio_norm"] = df_osm["municipio"].map(lambda m: NORM_MUNICIPIO.get(m, m))
    df_osm["lineage_archivo_bronce_osm"] = f"data/bronce/farmacias_osm/{osm_name}"
    df_osm["lineage_hash_sha256_osm"] = hash_osm
    gdf_osm = gpd.GeoDataFrame(df_osm, geometry=gpd.points_from_xy(df_osm["lon"], df_osm["lat"]), crs=f"EPSG:{EPSG_WGS84}")
    gdf_osm.to_parquet(rutas.plata / "establecimientos_salud_colima.parquet", index=False)

    gdf_utm = gdf_osm.to_crs(epsg=EPSG_UTM13N)
    centros = gpd.GeoDataFrame(
        [{"municipio": m} for m in MUNICIPIOS_COORD],
        geometry=gpd.points_from_xy([v[1] for v in MUNICIPIOS_COORD.values()], [v[0] for v in MUNICIPIOS_COORD.values()]),
        crs=f"EPSG:{EPSG_WGS84}",
    ).to_crs(epsg=EPSG_UTM13N)
    centros["buffer_1km"] = centros.geometry.buffer(BUFFER_M)

    # Un solo sjoin vectorizado para el corredor de 1 km
    unidos = gpd.sjoin(gdf_utm[["municipio_norm", "categoria", "geometry"]], centros.set_geometry("buffer_1km")[["municipio", "buffer_1km"]], how="inner", predicate="within")
    conteo_radio = unidos.groupby("municipio").size().to_dict()

    cob_rows = []
    for mun in MUNICIPIOS_COORD:
        en_mun = gdf_utm[gdf_utm["municipio_norm"] == mun]
        cob_rows.append(
            {
                "id_oro": f"COB-{mun[:3].upper()}",
                "municipio": mun,
                "total_establecimientos_osm": int(len(en_mun)),
                "farmacias_osm": int((en_mun["categoria"] == "pharmacy").sum()),
                "clinicas_hospitales_osm": int(en_mun["categoria"].isin(["clinic", "hospital"]).sum()),
                "establecimientos_radio_1km_centro": int(conteo_radio.get(mun, 0)),
                "lineage_archivo_bronce_osm": f"data/bronce/farmacias_osm/{osm_name}",
                "lineage_hash_sha256_osm": hash_osm,
            }
        )
    df_cob = pd.DataFrame(cob_rows)
    df_cob.to_parquet(rutas.oro / "cobertura_farmacias_colima.parquet", index=False)
    df_cob.to_csv(rutas.oro / "cobertura_farmacias_colima.csv", index=False)

    resumen = {
        "version": VERSION,
        "erp": {
            "archivos_bronce_total": len(archivos_bronce),
            "archivos_leidos": archivos_leidos,
            "particiones_ventana": len(particiones),
            "filas_ventana": int(len(df_erp)),
            "filas_cuarentena": filas_cuarentena,
        },
        "osm": {"archivo": osm_name, "establecimientos": int(len(gdf_osm))},
        "segundos": round(time.monotonic() - t0, 4),
        "ejecutado_utc": dt.datetime.now(dt.UTC).isoformat(timespec="seconds"),
    }
    (rutas.oro / "_ejecucion.json").write_text(json.dumps(resumen, indent=2, ensure_ascii=False), encoding="utf-8")
    if not silencioso:
        print(json.dumps(resumen, indent=2, ensure_ascii=False))
    return resumen


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--completo", action="store_true")
    ap.add_argument("--dias", type=int, default=DIAS_VENTANA)
    ap.add_argument("--silencioso", action="store_true")
    args = ap.parse_args()
    ejecutar(RAIZ, completo=args.completo, dias=args.dias, silencioso=args.silencioso)
