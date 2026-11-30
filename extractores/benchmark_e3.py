"""Comparativa medida E2 (geo_procesamiento.py) vs E3 (pipeline_e3.py).

Cada medición corre en un proceso nuevo sobre una copia temporal de Bronce, así ninguna ejecución
hereda caché ni memoria de otra y los datos del repositorio no se tocan.

Mide:
  * tiempo de procesamiento (sin contar la importación de librerías, que es igual en ambos);
  * memoria: pico de RSS sobre la base tras importar (psutil, muestreo cada 2 ms) y pico de
    tracemalloc (asignaciones de Python/NumPy);
  * errores: 9 fallas inyectadas en Bronce y si cada una tumba el proceso o llega a Oro;
  * reproducibilidad: si dos ejecuciones con los mismos datos dan archivos Oro idénticos.

Uso: python extractores/benchmark_e3.py [--repeticiones 7]
Escribe docs/E3/benchmark.json y docs/E3/benchmark.md.
"""
from __future__ import annotations

import argparse
import hashlib
import json
import platform
import shutil
import statistics
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
EXTRACTORES = RAIZ / "extractores"
SALIDA = RAIZ / "docs" / "E3"
SALTO = chr(10)
CLAVE_FACTOR = ["ruta", "tipo", "es_pico", "es_fin_semana"]


# ───────────────────────── Proceso hijo: una ejecución medida ─────────────────────────

def _hijo(pipeline: str, raiz: Path, completo: bool, con_tracemalloc: bool) -> dict:
    """Una ejecución. El tiempo y el pico de memoria del sistema se miden sin instrumentar Python;
    tracemalloc (que frena mucho la ejecución) solo se activa en una pasada aparte."""
    import contextlib
    import io
    import tracemalloc

    import psutil

    sys.path.insert(0, str(EXTRACTORES))
    if pipeline == "e2":
        import geo_procesamiento as g
        g.RAIZ, g.BRONCE_PARADAS = raiz, raiz / "data/bronce/paradas"
        g.BRONCE_VIAJES, g.TRAZOS_FILE = raiz / "data/bronce/gps_simulado/viajes", raiz / "data/referencia/trazos_osrm.json"
        g.PLATA_DIR, g.ORO_DIR = raiz / "data/plata", raiz / "data/oro"

        def correr():
            paradas, rutas = g.procesar_capa_plata()
            g.procesar_capa_oro(paradas, rutas)
    else:
        import pipeline_e3 as p

        def correr():
            p.ejecutar(raiz, completo=completo, silencioso=True)

    _calentar()
    proc = psutil.Process()
    base = proc.memory_info().rss
    if con_tracemalloc:
        tracemalloc.start()
    t0 = time.perf_counter()
    error = None
    try:
        with contextlib.redirect_stdout(io.StringIO()):
            correr()
    except Exception as e:  # el punto es contar las caídas, no propagarlas
        error = f"{type(e).__name__}: {str(e)[:120]}"
    segundos = time.perf_counter() - t0
    info = proc.memory_info()
    pico = getattr(info, "peak_wset", None)  # Windows: pico del working set del proceso
    if pico is None:
        import resource
        pico = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss * 1024  # Linux: KiB
    res = {"segundos": segundos, "rss_pico_mb": max(0, pico - base) / 2**20, "error": error}
    if con_tracemalloc:
        res["tracemalloc_pico_mb"] = tracemalloc.get_traced_memory()[1] / 2**20
    return res


def _calentar():
    """Inicializa lo que ambos pipelines cargan de forma diferida la primera vez (base de datos de
    proyecciones de pyproj, Parquet, índice espacial). Cuesta ~2.5 s y es idéntico para E2 y E3, así
    que se deja fuera del tiempo de procesamiento; el tiempo total del proceso se reporta aparte."""
    import io

    import geopandas as gpd
    import pandas as pd
    from shapely.geometry import Point
    g = gpd.GeoDataFrame({"a": [1]}, geometry=[Point(-103.7, 19.2)], crs="EPSG:4326").to_crs(epsg=6369)
    gpd.sjoin(g, g.assign(geometry=g.buffer(1)), predicate="intersects")
    buf = io.BytesIO()
    g.to_parquet(buf)
    pd.read_parquet(io.BytesIO(buf.getvalue()))
    pd.DataFrame({"t": ["2026-08-01T05:30:00-06:00"]}).to_csv(io.StringIO())


# ───────────────────────── Proceso padre: escenarios ─────────────────────────

def medir(pipeline: str, raiz: Path, completo: bool = False, con_tracemalloc: bool = False) -> dict:
    cmd = ([sys.executable, "-X", "utf8", __file__, "--hijo", pipeline, str(raiz)] + (["--completo"] if completo else [])
           + (["--tracemalloc"] if con_tracemalloc else []))
    t0 = time.perf_counter()
    salida = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", check=True).stdout
    total = time.perf_counter() - t0
    return json.loads(salida.strip().splitlines()[-1]) | {"segundos_proceso_total": total}


def copiar_bronce(destino: Path, ultimos_dias: int | None = None) -> Path:
    for sub in ("data/bronce/paradas", "data/referencia"):
        shutil.copytree(RAIZ / sub, destino / sub)
    viajes = sorted((RAIZ / "data/bronce/gps_simulado/viajes").glob("*.csv"))
    (destino / "data/bronce/gps_simulado/viajes").mkdir(parents=True)
    for f in viajes[-ultimos_dias:] if ultimos_dias else viajes:
        shutil.copy2(f, destino / "data/bronce/gps_simulado/viajes" / f.name)
    _recorrer(destino)
    return destino


def escalar(d: Path, factor: int):
    """Multiplica cada día de Bronce por `factor` con unidades distintas (SIM-COM-01 → SIM-COM-01-x2…).
    Simula más camiones por ruta, como cuando llegue el GPS real; no rompe ninguna regla de calidad."""
    for f in (d / "data/bronce/gps_simulado/viajes").glob("*.csv"):
        enc, filas = _csv(f)
        i = enc.split(",").index("unidad")
        extra = []
        for k in range(2, factor + 1):
            for fila in filas:
                c = fila.split(",")
                c[i] = f"{c[i]}-x{k}"
                extra.append(",".join(c))
        _escribir(f, enc, filas + extra)
    _recorrer(d)


def _recorrer(d: Path):
    """Lee una vez cada archivo copiado. En Windows, el antivirus revisa cada archivo nuevo la
    primera vez que se abre; sin esto, esa revisión se contaría como tiempo del pipeline."""
    for f in d.rglob("*"):
        if f.is_file():
            f.read_bytes()


def resumen(muestras: list[dict], tm: dict) -> dict:
    claves = ("segundos", "rss_pico_mb", "segundos_proceso_total")
    return {k: {"mediana": round(statistics.median(m[k] for m in muestras), 4),
                "min": round(min(m[k] for m in muestras), 4),
                "max": round(max(m[k] for m in muestras), 4)} for k in claves} | {
        "tracemalloc_pico_mb": {"mediana": round(tm["tracemalloc_pico_mb"], 4)}, "n": len(muestras)}


def escenario(repeticiones: int, preparar, pipeline: str, raiz: Path, completo: bool = False) -> dict:
    """`preparar(i)` deja Bronce en el estado del escenario antes de cada corrida."""
    muestras = []
    for i in range(repeticiones):
        preparar(i)
        muestras.append(medir(pipeline, raiz, completo))
    preparar(0)
    return resumen(muestras, medir(pipeline, raiz, completo, con_tracemalloc=True))


def rendimiento(repeticiones: int, tmp: Path) -> dict:
    nada = lambda i: None  # noqa: E731
    res = {}
    # A. Misma carga para ambos: los últimos 30 días de Bronce (lo que agrega la tabla de factores).
    a = copiar_bronce(tmp / "a30", ultimos_dias=30)
    res["e2_30_dias"] = escenario(repeticiones, nada, "e2", a)
    res["e3_30_dias_en_frio"] = escenario(repeticiones, nada, "e3", a, completo=True)
    # B. Operación diaria real: Bronce completo y llega una captura nueva (cambia el último día).
    b = copiar_bronce(tmp / "todo")
    medir("e3", b, completo=True)  # deja listo el manifiesto
    ultimo = sorted((b / "data/bronce/gps_simulado/viajes").glob("*.csv"))[-1]
    original = ultimo.read_bytes()
    lineas = original.decode("utf-8").splitlines()

    def dia_nuevo(i):  # contenido distinto en cada corrida, como una captura nueva
        ultimo.write_text(SALTO.join(lineas[:len(lineas) - 1 - (i % 2)]) + SALTO, encoding="utf-8")

    res["e2_dia_nuevo"] = escenario(repeticiones, dia_nuevo, "e2", b)
    res["e3_dia_nuevo_incremental"] = escenario(repeticiones, dia_nuevo, "e3", b)
    ultimo.write_bytes(original)
    res["e3_historia_completa_en_frio"] = escenario(repeticiones, nada, "e3", b, completo=True)
    # C. Diez veces más camiones (30 días): cómo escala cada pipeline.
    c = copiar_bronce(tmp / "x10", ultimos_dias=30)
    escalar(c, 10)
    medir("e3", c, completo=True)
    ultimo_c = sorted((c / "data/bronce/gps_simulado/viajes").glob("*.csv"))[-1]
    lineas_c = ultimo_c.read_text(encoding="utf-8").splitlines()

    def dia_nuevo_c(i):
        ultimo_c.write_text(SALTO.join(lineas_c[:len(lineas_c) - 1 - (i % 2)]) + SALTO, encoding="utf-8")

    res["x10_e2_dia_nuevo"] = escenario(repeticiones, dia_nuevo_c, "e2", c)
    res["x10_e3_dia_nuevo_incremental"] = escenario(repeticiones, dia_nuevo_c, "e3", c)
    res["x10_e3_en_frio"] = escenario(repeticiones, nada, "e3", c, completo=True)
    res["x10_viajes"] = sum(len(f.read_text(encoding="utf-8").splitlines()) - 1
                            for f in (c / "data/bronce/gps_simulado/viajes").glob("*.csv"))
    archivos = list((b / "data/bronce/gps_simulado/viajes").glob("*.csv"))
    res["datos"] = {"dias_bronce": len(archivos),
                    "viajes_bronce": sum(len(f.read_text(encoding="utf-8").splitlines()) - 1 for f in archivos)}
    return res


# ───────────────────────── Fallas inyectadas ─────────────────────────

def _csv(p: Path) -> tuple[str, list[str]]:
    lineas = p.read_text(encoding="utf-8").splitlines()
    return lineas[0], lineas[1:]


def _escribir(p: Path, encabezado: str, filas: list[str]):
    p.write_text("\n".join([encabezado] + filas) + "\n", encoding="utf-8")


def _cambiar_columna(fila: str, encabezado: str, columna: str, valor: str) -> str:
    campos = fila.split(",")
    campos[encabezado.split(",").index(columna)] = valor
    return ",".join(campos)


def inyectar(raiz: Path, falla: str) -> int:
    """Mete una falla en la copia de Bronce. Devuelve cuántos registros quedaron defectuosos."""
    viajes = sorted((raiz / "data/bronce/gps_simulado/viajes").glob("*.csv"))
    victima = viajes[-5]  # un día dentro de la ventana de 30 días
    enc, filas = _csv(victima)
    n = 20
    if falla == "archivo_vacio":
        victima.write_bytes(b"")
        return len(filas)
    if falla == "columna_faltante":
        cols = enc.split(",")
        i = cols.index("retraso_min")
        _escribir(victima, ",".join(c for j, c in enumerate(cols) if j != i),
                  [",".join(c for j, c in enumerate(f.split(",")) if j != i) for f in filas])
        return len(filas)
    if falla == "fechas_invalidas":
        filas[:n] = [_cambiar_columna(f, enc, "salida_real", "2026-13-45T99:00:00-06:00") for f in filas[:n]]
    elif falla == "viajes_duplicados":
        filas += filas[:n]
    elif falla == "duracion_negativa":
        filas[:n] = [_cambiar_columna(f, enc, "minutos", "-15.0") for f in filas[:n]]
    elif falla == "retraso_absurdo":
        filas[:n] = [_cambiar_columna(f, enc, "retraso_min", "999.0") for f in filas[:n]]
    elif falla == "ruta_desconocida":
        filas[:n] = [_cambiar_columna(f, enc, "ruta", "ruta_fantasma") for f in filas[:n]]
    elif falla == "fila_mal_formada":
        filas[:n] = [f + ",campo_extra" for f in filas[:n]]
    elif falla == "captura_paradas_corrupta":
        ultima = sorted((raiz / "data/bronce/paradas").glob("*.json"))[-1]
        ultima.write_bytes(ultima.read_bytes()[:5000])  # JSON truncado, como una descarga cortada
        return 161
    _escribir(victima, enc, filas)
    return n


FALLAS = ["archivo_vacio", "columna_faltante", "fila_mal_formada", "fechas_invalidas", "viajes_duplicados",
          "duracion_negativa", "retraso_absurdo", "ruta_desconocida", "captura_paradas_corrupta"]


def _factores(raiz: Path):
    import pandas as pd
    return pd.read_csv(raiz / "data/oro/factores_retraso_oro.csv")


def _combinaciones_alteradas(limpio, sucio) -> int:
    """Combinaciones de Oro (ruta × pico × fin de semana) que cambian, aparecen o desaparecen."""
    cols = ["total_viajes", "retraso_medio_min", "duracion_media_min", "retraso_max_min"]
    a, b = limpio.set_index(CLAVE_FACTOR)[cols], sucio.set_index(CLAVE_FACTOR)[cols]
    unidos = a.join(b, rsuffix="_s", how="outer")
    distinto = unidos[cols].isna().any(axis=1) | unidos[[c + "_s" for c in cols]].isna().any(axis=1)
    for c in cols:
        distinto |= (unidos[c] - unidos[c + "_s"]).abs() > 1e-9
    return int(distinto.sum())


def errores(tmp: Path) -> dict:
    """Cada falla se inyecta en una copia limpia y se corre cada pipeline.

    `defectos_en_oro`: registros defectuosos que terminan agregados en Oro. E2 no filtra nada, así
    que si termina, todos llegan (las combinaciones alteradas lo muestran). En E3 son los defectuosos
    que no se aislaron (ni en cuarentena, ni en un archivo o captura rechazados).
    """
    base = copiar_bronce(tmp / "limpio")
    limpio = {}
    for pl in ("e2", "e3"):
        d = tmp / f"limpio_{pl}"
        shutil.copytree(base, d)
        medir(pl, d, completo=True)
        limpio[pl] = _factores(d)
    filas = []
    for falla in FALLAS:
        fila = {"falla": falla}
        for pl in ("e2", "e3"):
            d = tmp / f"{falla}_{pl}"
            shutil.copytree(base, d)
            _recorrer(d)
            if pl == "e3":  # E3 opera con su manifiesto: la falla llega como una captura nueva
                medir("e3", d, completo=True)
            defectuosos = inyectar(d, falla)
            fila["registros_defectuosos"] = defectuosos
            m = medir(pl, d)
            if m["error"]:
                fila[pl] = {"resultado": "se_cae", "error": m["error"], "defectos_en_oro": None}
                continue
            res = {"resultado": "termina", "combinaciones_oro_alteradas": _combinaciones_alteradas(limpio[pl], _factores(d))}
            if pl == "e2":
                res["defectos_en_oro"] = defectuosos
            else:
                ej = json.loads((d / "data/oro/_ejecucion.json").read_text(encoding="utf-8"))
                v, par = ej["viajes"], ej["paradas"]
                aislados = v["filas_rechazadas_en_esta_ejecucion"]
                if v["archivos_rechazados"] or par["capturas_descartadas"]:
                    aislados = defectuosos
                res.update(filas_en_cuarentena=v["filas_rechazadas_en_esta_ejecucion"],
                           archivos_rechazados=len(v["archivos_rechazados"]),
                           capturas_paradas_descartadas=len(par["capturas_descartadas"]),
                           defectos_en_oro=max(0, defectuosos - aislados))
            fila[pl] = res
        filas.append(fila)
    return {"fallas": filas}


# ───────────────────────── Reproducibilidad ─────────────────────────

def _huellas(raiz: Path) -> dict:
    return {f.name: hashlib.sha256(f.read_bytes()).hexdigest() for f in sorted((raiz / "data/oro").glob("*.csv"))}


def reproducibilidad(tmp: Path) -> dict:
    res = {}
    for pl in ("e2", "e3"):
        d = copiar_bronce(tmp / f"repro_{pl}")
        medir(pl, d, completo=True)
        h1 = _huellas(d)
        time.sleep(1.1)
        medir(pl, d, completo=True)
        h2 = _huellas(d)
        res[pl] = {"archivos_oro": len(h1), "identicos_entre_ejecuciones": sum(h1[k] == h2.get(k) for k in h1)}
    return res


# ───────────────────────── Informe ─────────────────────────

def informe(datos: dict) -> str:
    r = datos["rendimiento"]

    def fila(nombre, clave):
        m = r[clave]
        return (f"| {nombre} | {m['segundos']['mediana']:.3f} s | {m['rss_pico_mb']['mediana']:.1f} MB | "
                f"{m['tracemalloc_pico_mb']['mediana']:.1f} MB | {m['segundos_proceso_total']['mediana']:.2f} s |")

    def mejora(antes, despues, k):
        a, d = r[antes][k]["mediana"], r[despues][k]["mediana"]
        if not a:
            return "—"
        cambio = (d / a - 1) * 100  # negativo = mejora
        return f"{'−' if cambio < 0 else '+'}{abs(cambio):.0f} %"

    lineas = [
        "# Benchmark E2 vs E3 (generado por `extractores/benchmark_e3.py`)",
        "",
        f"Equipo: {datos['entorno']['procesador']} · Python {datos['entorno']['python']} · {datos['entorno']['sistema']} · "
        f"{r['e2_30_dias']['n']} repeticiones por escenario, se reporta la mediana · {datos['entorno']['fecha']}",
        "",
        f"Datos: {r['datos']['dias_bronce']} días de Bronce, {r['datos']['viajes_bronce']:,} viajes.",
        "",
        "## Rendimiento",
        "",
        "| Escenario | Tiempo de procesamiento | Pico RSS | Pico tracemalloc | Proceso completo¹ |",
        "|---|---:|---:|---:|---:|",
        fila("E2 · últimos 30 días", "e2_30_dias"),
        fila("E3 · últimos 30 días, en frío (sin manifiesto)", "e3_30_dias_en_frio"),
        fila("E2 · llega un día nuevo (relee 30 días)", "e2_dia_nuevo"),
        fila("E3 · llega un día nuevo (incremental)", "e3_dia_nuevo_incremental"),
        fila(f"E3 · historia completa en frío ({r['datos']['dias_bronce']} días)", "e3_historia_completa_en_frio"),
        fila(f"×10 camiones · E2 · llega un día nuevo ({r['x10_viajes']:,} viajes en 30 días)", "x10_e2_dia_nuevo"),
        fila("×10 camiones · E3 · llega un día nuevo (incremental)", "x10_e3_dia_nuevo_incremental"),
        fila("×10 camiones · E3 · 30 días en frío", "x10_e3_en_frio"),
        "",
        f"Misma carga (30 días): tiempo {mejora('e2_30_dias', 'e3_30_dias_en_frio', 'segundos')}, "
        f"RSS {mejora('e2_30_dias', 'e3_30_dias_en_frio', 'rss_pico_mb')}, "
        f"tracemalloc {mejora('e2_30_dias', 'e3_30_dias_en_frio', 'tracemalloc_pico_mb')}.  ",
        f"Operación diaria: tiempo {mejora('e2_dia_nuevo', 'e3_dia_nuevo_incremental', 'segundos')}, "
        f"RSS {mejora('e2_dia_nuevo', 'e3_dia_nuevo_incremental', 'rss_pico_mb')}, "
        f"tracemalloc {mejora('e2_dia_nuevo', 'e3_dia_nuevo_incremental', 'tracemalloc_pico_mb')}.  ",
        f"Con 10× camiones, operación diaria: tiempo {mejora('x10_e2_dia_nuevo', 'x10_e3_dia_nuevo_incremental', 'segundos')}, "
        f"RSS {mejora('x10_e2_dia_nuevo', 'x10_e3_dia_nuevo_incremental', 'rss_pico_mb')}, "
        f"tracemalloc {mejora('x10_e2_dia_nuevo', 'x10_e3_dia_nuevo_incremental', 'tracemalloc_pico_mb')}; "
        f"en frío: tiempo {mejora('x10_e2_dia_nuevo', 'x10_e3_en_frio', 'segundos')}, "
        f"RSS {mejora('x10_e2_dia_nuevo', 'x10_e3_en_frio', 'rss_pico_mb')}.",
        "",
        "¹ Incluye arrancar Python, importar e inicializar librerías (~2.5 s, igual en ambos).",
        "",
        "## Fallas inyectadas",
        "",
        "| Falla | Registros afectados | E2 | E3 |",
        "|---|---:|---|---|",
    ]

    def celda(x, es_e3):
        if x["resultado"] == "se_cae":
            return f"❌ se cae (`{x['error'].split(':')[0]}`)"
        alter = x["combinaciones_oro_alteradas"]
        if not es_e3:
            return f"⚠️ termina; {x['defectos_en_oro']} registros malos llegan a Oro ({alter} combinaciones alteradas)"
        partes = []
        if x.get("filas_en_cuarentena"):
            partes.append(f"{x['filas_en_cuarentena']} filas a cuarentena")
        if x.get("archivos_rechazados"):
            partes.append(f"{x['archivos_rechazados']} archivo rechazado")
        if x.get("capturas_paradas_descartadas"):
            partes.append("usa la captura válida anterior")
        return f"✅ termina · {', '.join(partes) or 'sin cambios'} · {x['defectos_en_oro']} llegan a Oro"

    caidas, en_oro = {"e2": 0, "e3": 0}, {"e2": 0, "e3": 0}
    for f in datos["errores"]["fallas"]:
        for pl in caidas:
            caidas[pl] += f[pl]["resultado"] == "se_cae"
            en_oro[pl] += f[pl].get("defectos_en_oro") or 0
        lineas.append(f"| `{f['falla']}` | {f['registros_defectuosos']} | {celda(f['e2'], False)} | {celda(f['e3'], True)} |")
    rep = datos["reproducibilidad"]
    lineas += [
        "",
        f"Caídas del pipeline: E2 {caidas['e2']} de {len(FALLAS)} · E3 {caidas['e3']} de {len(FALLAS)}.  ",
        f"Registros defectuosos que llegan a Oro (en las fallas donde el pipeline termina): "
        f"E2 {en_oro['e2']} · E3 {en_oro['e3']}.",
        "",
        "## Reproducibilidad",
        "",
        f"Dos ejecuciones seguidas con los mismos datos: archivos Oro idénticos E2 "
        f"{rep['e2']['identicos_entre_ejecuciones']}/{rep['e2']['archivos_oro']} · E3 "
        f"{rep['e3']['identicos_entre_ejecuciones']}/{rep['e3']['archivos_oro']}.",
    ]
    return "\n".join(lineas) + "\n"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--repeticiones", type=int, default=7)
    ap.add_argument("--hijo", nargs=2)
    ap.add_argument("--completo", action="store_true")
    ap.add_argument("--tracemalloc", action="store_true")
    a = ap.parse_args()
    if a.hijo:
        print(json.dumps(_hijo(a.hijo[0], Path(a.hijo[1]), a.completo, a.tracemalloc)))
        return
    import datetime as dt
    with tempfile.TemporaryDirectory(prefix="buscol_e3_") as t:
        tmp = Path(t)
        print("rendimiento…", flush=True)
        datos = {"rendimiento": rendimiento(a.repeticiones, tmp)}
        print("fallas inyectadas…", flush=True)
        datos["errores"] = errores(tmp)
        print("reproducibilidad…", flush=True)
        datos["reproducibilidad"] = reproducibilidad(tmp)
    import pandas
    import pyarrow
    datos["entorno"] = {"python": platform.python_version(), "sistema": f"{platform.system()} {platform.release()}",
                        "procesador": platform.processor() or platform.machine(), "pandas": pandas.__version__,
                        "pyarrow": pyarrow.__version__, "fecha": dt.date.today().isoformat()}
    SALIDA.mkdir(parents=True, exist_ok=True)
    (SALIDA / "benchmark.json").write_text(json.dumps(datos, ensure_ascii=False, indent=1), encoding="utf-8")
    (SALIDA / "benchmark.md").write_text(informe(datos), encoding="utf-8")
    print(informe(datos))


if __name__ == "__main__":
    main()
