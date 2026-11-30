"""Pipeline optimizado Bronce → Plata → Oro (Entrega E3)
Proyecto: BusCol - Observatorio de rutas suburbanas de Colima
Equipo: Joel Emiliano Salazar Figueroa · Santiago García García

Mismos productos que `geo_procesamiento.py` (E2), con cuatro cambios medidos en docs/E3/optimizacion.md:

1. **Ingesta incremental y particionada:** un manifiesto con el SHA-256 de cada archivo de Bronce.
   Solo se procesan los días nuevos o modificados, uno a la vez, y Plata queda en una partición
   Parquet por día (`data/plata/viajes/`). Oro lee solo las particiones de su ventana.
2. **Lectura y cálculo vectorizados:** CSV leído y validado en Arrow (C++), columnas tipadas
   (`category`, fechas UTC), banderas de hora pico y fin de semana sin `apply`, cruce espacial con
   `sjoin` en lugar de un ciclo por ruta.
3. **Validación con cuarentena:** cada registro pasa 9 reglas. Lo que falla va a
   `data/cuarentena/` con su motivo, en vez de llegar a Oro o tumbar el proceso.
4. **Linaje reproducible:** los hashes se calculan sobre el contenido de Bronce y no sobre la hora
   de ejecución. Los mismos datos dan los mismos archivos Oro, y cualquiera puede recalcular el hash.

Uso: python extractores/pipeline_e3.py [--completo] [--dias 30]
"""
from __future__ import annotations

import argparse
import datetime as dt
import hashlib
import json
import time
from pathlib import Path

import geopandas as gpd
import numpy as np
import pandas as pd
import pyarrow as pa
import pyarrow.compute as pc
import pyarrow.csv as pacsv
import pyarrow.parquet as pq
from shapely.geometry import LineString

# Arrow usa por omisión mimalloc, que reserva bloques y no los devuelve al sistema: con lotes chicos
# como los de BusCol triplica el pico de memoria sin ganar velocidad (medido en docs/E3/optimizacion.md).
pa.set_memory_pool(pa.system_memory_pool())

VERSION = "E3-v1.0"
RAIZ = Path(__file__).resolve().parent.parent
TZ_COLIMA = dt.timezone(dt.timedelta(hours=-6))  # Colima: UTC−6 todo el año (sin horario de verano)
HORAS_PICO = [7, 8, 9, 13, 14, 15, 18, 19]  # 7–10, 13–16 y 18–20 h, igual que E2
CAJA_COLIMA = (18.6, 19.6, -104.8, -103.4)  # lat_min, lat_max, lon_min, lon_max
BUFFER_M = 300.0

RUTAS_METADATA = {
    "villa_de_alvarez": {"tipo": "metropolitana", "municipio": "Villa de Álvarez"},
    "comala":           {"tipo": "metropolitana", "municipio": "Comala"},
    "coquimatlan":      {"tipo": "metropolitana", "municipio": "Coquimatlán"},
    "cuauhtemoc":       {"tipo": "metropolitana", "municipio": "Cuauhtémoc"},
    "ixtlahuacan":      {"tipo": "foranea",       "municipio": "Ixtlahuacán"},
    "tecoman":          {"tipo": "foranea",       "municipio": "Tecomán"},
    "minatitlan":       {"tipo": "foranea",       "municipio": "Minatitlán"},
    "manzanillo":       {"tipo": "foranea",       "municipio": "Manzanillo"},
}
COLUMNAS_VIAJES = ["fecha", "ruta", "tipo", "unidad", "salida_programada", "salida_real", "llegada_real",
                   "minutos", "minutos_base", "retraso_min", "incidente", "simulado"]
FECHAS = ["salida_programada", "salida_real", "llegada_real"]
NUMEROS = ["minutos", "minutos_base", "retraso_min", "incidente", "simulado"]
MAX_MINUTOS = 300.0  # ninguna ruta suburbana tarda 5 h
MAX_RETRASO = 180.0


class Rutas:
    """Ubicación de cada capa. Se puede apuntar a otra raíz (pruebas y benchmark)."""

    def __init__(self, raiz: Path = RAIZ):
        self.raiz = Path(raiz)
        self.viajes = self.raiz / "data" / "bronce" / "gps_simulado" / "viajes"
        self.paradas = self.raiz / "data" / "bronce" / "paradas"
        self.trazos = self.raiz / "data" / "referencia" / "trazos_osrm.json"
        self.plata = self.raiz / "data" / "plata"
        self.oro = self.raiz / "data" / "oro"
        self.cuarentena = self.raiz / "data" / "cuarentena"
        self.manifiesto = self.plata / "_manifiesto_viajes.json"

    def rel(self, p: Path) -> str:
        return p.relative_to(self.raiz).as_posix()


def sha256(datos: bytes) -> str:
    return hashlib.sha256(datos).hexdigest()


# ───────────────────────────── Validación (en Arrow) ─────────────────────────────

_TIPOS_TEXTO = pacsv.ConvertOptions(column_types={c: pa.string() for c in COLUMNAS_VIAJES},
                                    strings_can_be_null=False, quoted_strings_can_be_null=False)
_NUMERO = r"^-?\d+(\.\d+)?([eE][-+]?\d+)?$"
_CON_ZONA = r"[+-]\d{2}:\d{2}$"


def fecha_utc(col: pa.Array) -> pa.Array:
    """ISO 8601 con zona ('2026-08-01T05:31:19-06:00', '2026-08-01T05:30-06:00' o '...Z') a
    timestamp UTC; lo que no se entiende queda nulo.

    Todo ocurre en C++ (Arrow compute): se separa la zona, se interpreta el resto con dos formatos
    estrictos y se resta el desfase. Evita el analizador lento de pandas para fechas con zona.
    """
    col = pa.array(col, pa.string()) if not isinstance(col, (pa.Array, pa.ChunkedArray)) else col
    es_z = pc.ends_with(col, "Z")
    con_zona = pc.match_substring_regex(col, _CON_ZONA)
    cuerpo = pc.if_else(es_z, pc.utf8_slice_codeunits(col, 0, -1), pc.utf8_slice_codeunits(col, 0, -6))
    local = pc.coalesce(pc.strptime(cuerpo, format="%Y-%m-%dT%H:%M:%S", unit="s", error_is_null=True),
                        pc.strptime(cuerpo, format="%Y-%m-%dT%H:%M", unit="s", error_is_null=True))
    zona = pc.if_else(con_zona, pc.utf8_slice_codeunits(col, -6), "+00:00")
    signo = pc.if_else(pc.starts_with(zona, "-"), -1, 1)
    segundos = pc.multiply(signo, pc.add(pc.multiply(pc.cast(pc.utf8_slice_codeunits(zona, 1, 3), pa.int64()), 3600),
                                         pc.multiply(pc.cast(pc.utf8_slice_codeunits(zona, 4, 6), pa.int64()), 60)))
    utc = pc.subtract(local, pc.cast(segundos, pa.duration("s")))
    utc = pc.if_else(pc.or_(es_z, con_zona), utc, pa.scalar(None, utc.type))
    return pc.cast(utc, pa.timestamp("s", tz="UTC"))


def _numero(col) -> pa.Array:
    valido = pc.match_substring_regex(col, _NUMERO)
    return pc.if_else(valido, pc.cast(pc.if_else(valido, col, "0"), pa.float64()), pa.scalar(None, pa.float64()))


def validar_viajes(tabla: pa.Table) -> tuple[pd.DataFrame, pd.DataFrame]:
    """Aplica las 9 reglas de calidad a viajes leídos como texto (con columna `archivo_bronce`).
    Se valida todo el lote de una vez: el costo de Arrow es por llamada, no por fila.

    Devuelve (válidos tipados, rechazados en texto con columna `motivo`). Cada fila recibe el primer
    motivo que la invalida, en el orden de las reglas.
    """
    n = tabla.num_rows
    fechas = {c: fecha_utc(tabla[c]) for c in FECHAS}
    numeros = {c: _numero(tabla[c]) for c in NUMEROS}
    ruta, tipo = tabla["ruta"], tabla["tipo"]
    tipo_ok = pa.array([False] * n)
    for k, m in RUTAS_METADATA.items():
        tipo_ok = pc.or_(tipo_ok, pc.and_(pc.equal(ruta, k), pc.equal(tipo, m["tipo"])))
    minutos, retraso = numeros["minutos"], numeros["retraso_min"]

    def np_(x):
        return pc.fill_null(x, False).to_numpy(zero_copy_only=False)

    reglas = [  # (filas que fallan, motivo)
        (np_(pc.or_kleene(pc.or_kleene(pc.is_null(fechas[FECHAS[0]]), pc.is_null(fechas[FECHAS[1]])),
                          pc.is_null(fechas[FECHAS[2]]))), "fecha_invalida"),
        (np_(pc.or_kleene(pc.or_kleene(pc.or_kleene(pc.or_kleene(pc.is_null(numeros["minutos"]), pc.is_null(numeros["minutos_base"])),
                                                    pc.is_null(numeros["retraso_min"])), pc.is_null(numeros["incidente"])),
                          pc.is_null(numeros["simulado"]))), "numero_invalido"),
        (np_(pc.invert(pc.is_in(ruta, value_set=pa.array(list(RUTAS_METADATA))))), "ruta_desconocida"),
        (np_(pc.invert(tipo_ok)), "tipo_incoherente"),
        (np_(pc.not_equal(tabla["fecha"], pc.utf8_slice_codeunits(tabla["archivo_bronce"], 0, 10))),
         "fecha_distinta_al_archivo"),
        (np_(pc.or_(pc.less_equal(minutos, 0), pc.greater(minutos, MAX_MINUTOS))), "duracion_fuera_de_rango"),
        (np_(pc.greater(pc.abs(retraso), MAX_RETRASO)), "retraso_fuera_de_rango"),
        (np_(pc.less_equal(fechas["llegada_real"], fechas["salida_real"])), "llegada_antes_de_salida"),
    ]
    motivo = np.full(n, None, dtype=object)
    for falla, texto in reglas:
        motivo[falla & (motivo == None)] = texto  # noqa: E711 (comparación elemento a elemento)

    tipada = pa.table({
        "fecha": tabla["fecha"], "ruta": ruta, "tipo": tipo, "unidad": tabla["unidad"],
        "archivo_bronce": tabla["archivo_bronce"],
        **fechas,
        **{c: numeros[c] for c in ("minutos", "minutos_base", "retraso_min")},
        "incidente": pc.cast(pc.fill_null(numeros["incidente"], 0), pa.int8()),
        "simulado": pc.cast(pc.fill_null(numeros["simulado"], 0), pa.int8()),
    })
    df = tipada.to_pandas()
    dup = df.duplicated(["ruta", "unidad", "salida_programada"]).to_numpy()
    motivo[dup & (motivo == None)] = "duplicado"  # noqa: E711
    malas = motivo != None  # noqa: E711
    rechazados = tabla.filter(pa.array(malas)).to_pandas().assign(motivo=motivo[malas])
    validos = df[~malas].reset_index(drop=True)
    for c in ("fecha", "ruta", "tipo", "unidad", "archivo_bronce"):
        validos[c] = validos[c].astype("category")
    return validos, rechazados


def _leer_texto(archivo: Path) -> tuple[pa.Table, list[str]]:
    """Lee un CSV de Bronce como texto con el lector de Arrow (C++).

    Las filas con un número de campos distinto al encabezado se saltan y se devuelven (no tumban el
    archivo). Lanza ValueError si el archivo entero no se puede usar.
    """
    malas = []
    lectura = pacsv.ParseOptions(invalid_row_handler=lambda fila: malas.append(fila.text) or "skip")
    try:
        tabla = pacsv.read_csv(archivo, parse_options=lectura, convert_options=_TIPOS_TEXTO,
                               read_options=pacsv.ReadOptions(use_threads=False))
    except pa.ArrowInvalid as e:
        raise ValueError("archivo_vacio" if "Empty CSV" in str(e) else f"csv_mal_formado: {str(e)[:80]}")
    faltan = [c for c in COLUMNAS_VIAJES if c not in tabla.column_names]
    if faltan:
        raise ValueError(f"columnas_faltantes: {','.join(faltan)}")
    tabla = tabla.select(COLUMNAS_VIAJES)
    return tabla.append_column("archivo_bronce", pa.array([archivo.name] * tabla.num_rows, pa.string())), malas


# ───────────────────────────── Bronce → Plata ─────────────────────────────

def _borrar(*rutas: Path):
    for p in rutas:
        p.unlink(missing_ok=True)


def plata_viajes(r: Rutas, completo: bool = False) -> dict:
    """Capa Plata de viajes con una partición Parquet por día (`data/plata/viajes/AAAA-MM-DD.parquet`).

    Incremental: solo lee los archivos de Bronce nuevos o modificados (según su SHA-256) y solo
    escribe sus particiones. La validación se hace por lotes de un mes (el costo de Arrow es por
    llamada, no por fila) y así en memoria nunca hay más de un mes. Lo rechazado queda en
    `data/cuarentena/viajes/` (un CSV por día con su motivo).
    """
    dir_plata, dir_cuar = r.plata / "viajes", r.cuarentena / "viajes"
    dir_plata.mkdir(parents=True, exist_ok=True)
    dir_cuar.mkdir(parents=True, exist_ok=True)
    previo = json.loads(r.manifiesto.read_text(encoding="utf-8")) if r.manifiesto.exists() and not completo else {}
    previos = previo.get("archivos", {}) if previo.get("version") == VERSION else {}
    if not previos:  # reconstrucción completa: se parte de cero
        for p in list(dir_plata.glob("*.parquet")) + list(dir_cuar.glob("*")):
            p.unlink()

    # Como el índice de Git: si tamaño y fecha de modificación no cambiaron, se reutiliza el SHA-256
    # guardado; si cambiaron, se recalcula y se compara (un `git checkout` no provoca reprocesos).
    actuales, firmas = {}, {}
    for f in sorted(r.viajes.glob("*.csv")):
        st = f.stat()
        firma = [st.st_size, st.st_mtime_ns]
        ant = previos.get(f.name, {})
        actuales[f.name] = ant["sha256"] if ant.get("firma") == firma else sha256(f.read_bytes())
        firmas[f.name] = firma
    cambiados = [n for n, sha in actuales.items() if previos.get(n, {}).get("sha256") != sha]
    retirados = [n for n in previos if n not in actuales]
    manifiesto = {n: previos[n] | {"firma": firmas[n]} for n in actuales if n not in cambiados}

    # Se trabaja un mes a la vez: en memoria nunca hay más de un mes de viajes.
    quitar = set(cambiados) | set(retirados)
    errores_archivo, motivos, ok, rech = {}, {}, {}, {}
    for mes in sorted({n[:7] for n in quitar}):
        tablas, mal_formadas = [], []
        for nombre in (n for n in cambiados if n[:7] == mes):
            dia = nombre[:-4]
            _borrar(dir_cuar / f"{dia}.csv", dir_cuar / f"{dia}.archivo_rechazado.txt")
            try:
                tabla, malas = _leer_texto(r.viajes / nombre)
            except ValueError as e:
                errores_archivo[nombre] = str(e)
                (dir_cuar / f"{dia}.archivo_rechazado.txt").write_text(str(e) + "\n", encoding="utf-8")
                continue
            tablas.append(tabla)
            mal_formadas += [{"texto_original": t, "motivo": "fila_mal_formada", "archivo_bronce": nombre} for t in malas]
        for nombre in (n for n in quitar if n[:7] == mes):
            _borrar(dir_plata / f"{nombre[:-4]}.parquet")
        rechazados = pd.DataFrame(mal_formadas)
        if tablas:
            validos, rech_mes = validar_viajes(pa.concat_tables(tablas))
            rechazados = pd.concat([rech_mes, rechazados], ignore_index=True)
            if len(validos):
                validos["sha256_bronce"] = validos["archivo_bronce"].astype(str).map(actuales)
                t = pa.Table.from_pandas(validos.astype({c: str for c in ("fecha", "ruta", "tipo", "unidad", "archivo_bronce",
                                                                          "sha256_bronce")}), preserve_index=False)
                t = t.sort_by([("fecha", "ascending"), ("ruta", "ascending"), ("salida_programada", "ascending"),
                               ("unidad", "ascending")])
                for nombre, k in validos["archivo_bronce"].value_counts().items():
                    if k:  # una partición por día de Bronce
                        ok[nombre] = int(k)
                        pq.write_table(t.filter(pc.equal(t["archivo_bronce"], nombre)), dir_plata / f"{nombre[:-4]}.parquet")
        if len(rechazados):
            for nombre, g in rechazados.groupby("archivo_bronce"):
                g.to_csv(dir_cuar / f"{nombre[:-4]}.csv", index=False)
                rech[nombre] = len(g)
            for m, k in rechazados["motivo"].value_counts().items():
                motivos[m] = motivos.get(m, 0) + int(k)
    for n in retirados:
        _borrar(dir_cuar / f"{n[:-4]}.csv", dir_cuar / f"{n[:-4]}.archivo_rechazado.txt")

    for nombre in cambiados:
        manifiesto[nombre] = {"sha256": actuales[nombre], "firma": firmas[nombre],
                              "estado": "rechazado" if nombre in errores_archivo else "ok",
                              "motivo": errores_archivo.get(nombre), "filas_ok": int(ok.get(nombre, 0)),
                              "filas_rechazadas": int(rech.get(nombre, 0))}
    manifiesto = dict(sorted(manifiesto.items()))
    r.manifiesto.write_text(json.dumps({"version": VERSION, "archivos": manifiesto}, ensure_ascii=False, indent=1),
                            encoding="utf-8")
    return {
        "archivos_bronce": len(actuales),
        "archivos_leidos": len(cambiados),
        "archivos_rechazados": errores_archivo,
        "filas_validas": sum(m["filas_ok"] for m in manifiesto.values()),
        "filas_rechazadas_en_esta_ejecucion": int(sum(motivos.values())),
        "rechazos_por_motivo": {k: int(v) for k, v in motivos.items()},
    }


def leer_plata_viajes(r: Rutas, archivos: list[str] | None = None, columnas: list[str] | None = None) -> pd.DataFrame:
    """Lee de Plata los días pedidos (todos si `archivos` es None): solo abre esas particiones y esas
    columnas, y los textos llegan como categorías (sin crear un objeto Python por fila)."""
    partes = sorted((r.plata / "viajes").glob("*.parquet"))
    if archivos is not None:
        quiero = {a[:-4] for a in archivos}
        partes = [p for p in partes if p.stem in quiero]
    textos = ["fecha", "ruta", "tipo", "unidad", "archivo_bronce", "sha256_bronce"]
    if not partes:
        return pd.DataFrame(columns=columnas or COLUMNAS_VIAJES + ["archivo_bronce", "sha256_bronce"])
    df = pa.concat_tables([pq.read_table(p, columns=columnas, read_dictionary=textos) for p in partes]).to_pandas()
    for c in textos:
        if c in df:  # mismas categorías en orden alfabético, para que groupby ordene como E2
            df[c] = df[c].cat.reorder_categories(sorted(df[c].cat.categories))
    return df


def plata_paradas(r: Rutas) -> tuple[gpd.GeoDataFrame, dict]:
    """Toma la captura de paradas más reciente que sea JSON válido y tenga nodos."""
    reporte = {"capturas_descartadas": {}}
    for archivo in sorted(r.paradas.glob("*.json"), reverse=True):
        datos = archivo.read_bytes()
        try:
            crudo = json.loads(datos)
            elementos = crudo["respuesta"]["elements"]
            capturado = crudo["capturado_utc"]
        except (json.JSONDecodeError, KeyError, TypeError) as e:
            reporte["capturas_descartadas"][archivo.name] = f"{type(e).__name__}"
            continue
        nodos = pd.DataFrame([e for e in elementos if e.get("type") == "node"])
        if nodos.empty:
            reporte["capturas_descartadas"][archivo.name] = "sin_nodos"
            continue
        break
    else:
        raise FileNotFoundError("No hay ninguna captura de paradas utilizable en data/bronce/paradas/")

    for c in ("lat", "lon"):
        nodos[c] = pd.to_numeric(nodos.get(c), errors="coerce")
    lat0, lat1, lon0, lon1 = CAJA_COLIMA
    fuera = ~(nodos["lat"].between(lat0, lat1) & nodos["lon"].between(lon0, lon1))
    duplicado = nodos.duplicated("id")
    reporte.update(archivo=archivo.name, nodos_sin_coordenadas_o_fuera_de_colima=int(fuera.sum()),
                   nodos_duplicados=int((duplicado & ~fuera).sum()))
    nodos = nodos[~fuera & ~duplicado]
    tags = pd.json_normalize(nodos["tags"].map(lambda t: t if isinstance(t, dict) else {}).tolist()).reindex(
        columns=["name", "operator", "shelter", "bench", "network"])
    tags.index = nodos.index
    df = pd.DataFrame({
        "id_parada_plata": "osm_node_" + nodos["id"].astype(str),
        "osm_id": nodos["id"],
        "nombre": tags["name"].fillna("Parada s/n"),
        "operador": tags["operator"].fillna("Sin operador asignado"),
        "red": tags["network"].fillna("Transporte Colima"),
        "tiene_refugio": (tags["shelter"] == "yes").astype(int),
        "tiene_banca": (tags["bench"] == "yes").astype(int),
        "latitud": nodos["lat"],
        "longitud": nodos["lon"],
        "origen_bronce_archivo": r.rel(archivo),
        "origen_bronce_id": "node/" + nodos["id"].astype(str),
        "fecha_ingesta_utc": capturado,
        "sha256_bronce": sha256(datos),
    }).reset_index(drop=True)
    gdf = gpd.GeoDataFrame(df, geometry=gpd.points_from_xy(df["longitud"], df["latitud"]), crs="EPSG:4326")
    r.plata.mkdir(parents=True, exist_ok=True)
    gdf.to_parquet(r.plata / "paradas_colima.parquet", index=False)
    gdf.to_csv(r.plata / "paradas_colima.csv", index=False)
    reporte["paradas"] = len(gdf)
    return gdf, reporte


def plata_rutas(r: Rutas) -> gpd.GeoDataFrame:
    datos = r.trazos.read_bytes()
    trazos = json.loads(datos)
    filas = []
    for ruta, info in trazos.get("rutas", {}).items():
        coords = info.get("coordenadas", [])
        meta = RUTAS_METADATA.get(ruta, {"tipo": "desconocido", "municipio": "Colima"})
        filas.append({
            "ruta": ruta, "tipo": meta["tipo"], "municipio_destino": meta["municipio"],
            "distancia_metros": round(info.get("metros", 0.0), 2),
            "duracion_base_minutos": round(info.get("minutos", 0.0), 2),
            "num_puntos_trazo": len(coords), "origen_nodo": "Central Los Rojos",
            "origen_referencia_archivo": r.rel(r.trazos), "sha256_referencia": sha256(datos),
            "geometry": LineString(coords) if len(coords) >= 2 else None,
        })
    gdf = gpd.GeoDataFrame(filas, crs="EPSG:4326")
    gdf.to_parquet(r.plata / "rutas_trazos.parquet", index=False)
    gdf.to_csv(r.plata / "rutas_trazos.csv", index=False)
    return gdf


# ───────────────────────────── Plata → Oro ─────────────────────────────

def oro_cobertura(r: Rutas, paradas: gpd.GeoDataFrame, rutas: gpd.GeoDataFrame) -> pd.DataFrame:
    """Paradas dentro de un corredor de 300 m por ruta, con un solo cruce espacial (sjoin)."""
    paradas_m = paradas.to_crs(epsg=6369)
    corredores = rutas.to_crs(epsg=6369)[["ruta", "geometry"]].copy()
    corredores["geometry"] = corredores.geometry.buffer(BUFFER_M)
    cruce = gpd.sjoin(paradas_m, corredores, predicate="intersects", how="inner").sort_index(kind="stable")
    por_ruta = cruce.groupby("ruta")
    sha_paradas = paradas["sha256_bronce"].iloc[0]
    filas = []
    for _, ruta in rutas.iterrows():
        nombre = ruta["ruta"]
        grupo = por_ruta.get_group(nombre) if nombre in por_ruta.groups else cruce.iloc[0:0]
        total = len(grupo)
        ids = grupo["origen_bronce_id"].tolist()
        km = round(ruta["distancia_metros"] / 1000.0, 2)
        filas.append({
            "id_oro": f"ORO_COB_{nombre.upper()}",
            "ruta": nombre,
            "tipo": ruta["tipo"],
            "municipio_destino": ruta["municipio_destino"],
            "distancia_km": km,
            "duracion_base_min": ruta["duracion_base_minutos"],
            "paradas_en_corredor_300m": total,
            "densidad_paradas_por_km": round(total / km, 2) if km > 0 else 0,
            "paradas_con_refugio": int(grupo["tiene_refugio"].sum()),
            "paradas_con_banca": int(grupo["tiene_banca"].sum()),
            "lineage_origen_bronce_fuente": "OpenStreetMap_Overpass (paradas) + OSRM (trazos)",
            "lineage_archivo_bronce_paradas": paradas["origen_bronce_archivo"].iloc[0],
            "lineage_fecha_ingesta_bronce_utc": paradas["fecha_ingesta_utc"].iloc[0],
            "lineage_muestra_nodos_bronce": ",".join(ids[:5]) + (f" (+{total - 5} más)" if total > 5 else ""),
            "lineage_total_nodos_asociados": total,
            "lineage_sha256_bronce_paradas": sha_paradas,
            "lineage_sha256_referencia_trazos": ruta["sha256_referencia"],
            "lineage_hash_sha256": hash_cobertura(nombre, total, sha_paradas, ruta["sha256_referencia"]),
            "pipeline_version": VERSION,
        })
    df = pd.DataFrame(filas)
    r.oro.mkdir(parents=True, exist_ok=True)
    df.to_parquet(r.oro / "cobertura_rutas_paradas.parquet", index=False)
    df.to_csv(r.oro / "cobertura_rutas_paradas.csv", index=False)
    return df


def hash_cobertura(ruta: str, total: int, sha_paradas: str, sha_trazos: str) -> str:
    """Firma de linaje recalculable: solo depende del contenido de Bronce (no de la hora)."""
    return sha256(f"{ruta}|{total}|{sha_paradas}|{sha_trazos}|{VERSION}".encode())


def hash_factor(id_oro: str, ruta: str, sha_ventana: str) -> str:
    return sha256(f"{id_oro}|{ruta}|{sha_ventana}|{VERSION}".encode())


def oro_factores(r: Rutas, dias: int = 30) -> pd.DataFrame:
    """Retraso por ruta × hora pico × fin de semana, sobre los últimos `dias` archivos de Bronce.
    Solo lee las particiones de Plata de esa ventana."""
    archivos = sorted(r.viajes.glob("*.csv"))[-dias:]
    nombres = [a.name for a in archivos]
    v = leer_plata_viajes(r, nombres, columnas=["ruta", "tipo", "salida_programada", "salida_real", "llegada_real",
                                                "minutos", "retraso_min"])
    salida = v["salida_real"].dt.tz_convert(TZ_COLIMA)  # hora local de Colima, como en E2
    v = v.assign(es_pico=salida.dt.hour.isin(HORAS_PICO).astype("int64"),
                 es_fin_semana=(salida.dt.dayofweek >= 5).astype("int64"))
    f = v.groupby(["ruta", "tipo", "es_pico", "es_fin_semana"], observed=True, sort=True).agg(
        total_viajes=("minutos", "count"),
        retraso_medio_min=("retraso_min", "mean"),
        retraso_std_min=("retraso_min", "std"),
        retraso_max_min=("retraso_min", "max"),
        duracion_media_min=("minutos", "mean"),
    ).reset_index()
    for c in ("ruta", "tipo"):
        f[c] = f[c].astype(str)
    f["retraso_medio_min"] = f["retraso_medio_min"].round(2)
    f["duracion_media_min"] = f["duracion_media_min"].round(2)
    f["id_oro"] = [f"ORO_FAC_{i + 1:03d}" for i in range(len(f))]
    manifiesto = json.loads(r.manifiesto.read_text(encoding="utf-8"))["archivos"]
    sha_ventana = sha256("".join(manifiesto[n]["sha256"] for n in nombres).encode())
    rechazadas = sum(manifiesto[n].get("filas_rechazadas", 0) for n in nombres)
    f["lineage_origen_bronce"] = r.rel(r.viajes) + "/"
    f["lineage_periodos_agregados"] = f"{len(nombres)} dias ({nombres[0]} a {nombres[-1]})"
    f["lineage_fecha_ingesta_primer_lote"] = v["salida_programada"].min().tz_convert(TZ_COLIMA).isoformat() if len(v) else None
    f["lineage_datos_hasta"] = v["llegada_real"].max().tz_convert(TZ_COLIMA).isoformat() if len(v) else None
    f["lineage_registros_rechazados_ventana"] = rechazadas
    f["lineage_sha256_ventana"] = sha_ventana
    f["lineage_hash_sha256"] = [hash_factor(i, ru, sha_ventana) for i, ru in zip(f["id_oro"], f["ruta"])]
    f["pipeline_version"] = VERSION
    f.to_parquet(r.oro / "factores_retraso_oro.parquet", index=False)
    f.to_csv(r.oro / "factores_retraso_oro.csv", index=False)
    return f


def ejecutar(raiz: Path = RAIZ, completo: bool = False, dias: int = 30, silencioso: bool = False) -> dict:
    r = Rutas(raiz)
    t0 = time.perf_counter()
    rep_viajes = plata_viajes(r, completo=completo)
    paradas, rep_paradas = plata_paradas(r)
    rutas = plata_rutas(r)
    cobertura = oro_cobertura(r, paradas, rutas)
    factores = oro_factores(r, dias=dias)
    reporte = {
        "pipeline_version": VERSION,
        "ejecutado_utc": dt.datetime.now(dt.timezone.utc).isoformat(timespec="seconds"),
        "segundos": round(time.perf_counter() - t0, 3),
        "viajes": rep_viajes,
        "paradas": rep_paradas,
        "rutas": len(rutas),
        "oro": {"cobertura": len(cobertura), "factores": len(factores)},
    }
    (r.oro / "_ejecucion.json").write_text(json.dumps(reporte, ensure_ascii=False, indent=1), encoding="utf-8")
    if not silencioso:
        v = rep_viajes
        print(f"[Plata] viajes: {v['filas_validas']} válidos · leídos {v['archivos_leidos']}/{v['archivos_bronce']} archivos"
              f" · rechazados {v['filas_rechazadas_en_esta_ejecucion']} filas, {len(v['archivos_rechazados'])} archivos")
        print(f"[Plata] paradas: {rep_paradas['paradas']} ({rep_paradas['archivo']}) · rutas: {len(rutas)}")
        print(f"[Oro] cobertura: {len(cobertura)} rutas · factores: {len(factores)} combinaciones · {reporte['segundos']} s")
    return reporte


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("--completo", action="store_true", help="ignora el manifiesto y reprocesa todo Bronce")
    ap.add_argument("--dias", type=int, default=30, help="días (archivos) que agrega la tabla de factores")
    a = ap.parse_args()
    ejecutar(completo=a.completo, dias=a.dias)
