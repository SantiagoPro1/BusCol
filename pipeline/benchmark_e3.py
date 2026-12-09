"""Benchmark reproducible E2 vs E3: tiempo, memoria (RSS absoluto/delta y tracemalloc en N corridas) y 9 fallas inyectadas.

Cada medición se ejecuta en un subproceso Python aislado sobre una copia temporal de Bronce
para evitar efectos de caché de módulos o mutación de los datos del repositorio.
"""
from __future__ import annotations

import argparse
import datetime as dt
import json
import shutil
import statistics
import subprocess
import sys
import tempfile
import textwrap
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent

WORKER_CODE = textwrap.dedent("""
    import json, sys, time, tracemalloc, psutil
    from pathlib import Path
    raiz = Path(sys.argv[1])
    modo = sys.argv[2]
    completo = sys.argv[3] == "1"
    sys.path.insert(0, str(Path(sys.argv[4])))

    proc = psutil.Process()
    def pico_rss():
        if sys.platform == "win32":
            return proc.memory_info().peak_wset
        import resource
        pico = resource.getrusage(resource.RUSAGE_SELF).ru_maxrss
        return pico if sys.platform == "darwin" else pico * 1024
    mem_ini = proc.memory_info()
    rss_antes = pico_rss()
    if modo == "e2":
        import e2_geoespacial as m
        tracemalloc.start()
        t0 = time.monotonic()
        gdf_osm, df_erp, osm_name, h_osm, h_erp = m.procesar_capa_plata(raiz)
        m.procesar_capa_oro(gdf_osm, df_erp, osm_name, h_osm, h_erp, raiz)
        seg = time.monotonic() - t0
        _, tm_pico = tracemalloc.get_traced_memory()
        tracemalloc.stop()
    else:
        import e3_optimizado as m
        tracemalloc.start()
        t0 = time.monotonic()
        m.ejecutar(raiz, completo=completo, silencioso=True)
        seg = time.monotonic() - t0
        _, tm_pico = tracemalloc.get_traced_memory()
        tracemalloc.stop()

    mem_fin = proc.memory_info()
    rss_pico = pico_rss()

    print(json.dumps({
        "segundos": round(seg, 4),
        "rss_pico_mb": round(rss_pico / (1024 * 1024), 2),
        "rss_delta_mb": round((rss_pico - rss_antes) / (1024 * 1024), 2),
        "tracemalloc_pico_mb": round(tm_pico / (1024 * 1024), 2),
    }))
""")


def _copiar_bronce(destino: Path, factor_escala: int = 1) -> Path:
    for sub in ("data/bronce/farmacias_osm", "data/bronce/inegi_inpc", "data/bronce/clima"):
        src = RAIZ / sub
        if src.exists():
            shutil.copytree(src, destino / sub, dirs_exist_ok=True)
    diario_dst = destino / "data" / "bronce" / "erp_simulado" / "diario"
    diario_dst.mkdir(parents=True, exist_ok=True)
    archivos = sorted((RAIZ / "data" / "bronce" / "erp_simulado" / "diario").glob("*.csv"))[-35:]
    for idx_f, f in enumerate(archivos):
        shutil.copy2(f, diario_dst / f.name)
        if factor_escala > 1:
            lines = f.read_text(encoding="utf-8").splitlines()
            hdr, body = lines[0], lines[1:]
            for k in range(1, factor_escala):
                # Fechas históricas únicas por (k, idx_f) para construir ~140 días reales sin sobrescribir
                fecha_extra = dt.date(2025, 1, 1) + dt.timedelta(days=(k - 1) * len(archivos) + idx_f)
                extra_name = f"{fecha_extra.isoformat()}.csv"
                extra_rows = [hdr]
                for row in body:
                    parts = row.split(",")
                    parts[0] = fecha_extra.isoformat()
                    parts[1] = fecha_extra.strftime("%Y-%m")
                    extra_rows.append(",".join(parts))
                (diario_dst / extra_name).write_text("\n".join(extra_rows) + "\n", encoding="utf-8")
    return destino


def _medir_corrida(raiz: Path, modo: str, completo: bool = False) -> dict:
    res = subprocess.run(
        [sys.executable, "-c", WORKER_CODE, str(raiz), modo, "1" if completo else "0", str(RAIZ / "pipeline")],
        capture_output=True,
        text=True,
        check=True,
    )
    return json.loads(res.stdout.strip().splitlines()[-1])


def _resumir(muestras: list[dict]) -> dict:
    return {
        k: {
            "mediana": round(statistics.median(m[k] for m in muestras), 4),
            "min": round(min(m[k] for m in muestras), 4),
            "max": round(max(m[k] for m in muestras), 4),
        }
        for k in ("segundos", "rss_pico_mb", "rss_delta_mb", "tracemalloc_pico_mb")
    } | {"corridas": len(muestras)}


def medir_fallas_inyectadas() -> list[dict]:
    """Inyecta 9 fallas reales en copias de Bronce y compara E2 vs E3."""
    import e2_geoespacial as e2
    import e3_optimizado as e3

    casos = [
        ("Archivo diario vacío (0 bytes)", "vacio"),
        ("Falta columna piezas_dispensadas", "sin_columna"),
        ("Filas con campo extra desalineado", "campo_extra"),
        ("Fecha imposible 2026-13-45", "fecha_mala"),
        ("Registros duplicados en día", "duplicado"),
        ("Conteo negativo (-5 piezas)", "negativo"),
        ("Dispensadas > prescritas", "disp_mayor"),
        ("Tiempo de atención fuera de rango (9999 s)", "tiempo_extremo"),
        ("JSON OSM truncado (respaldo previo)", "osm_truncado"),
    ]
    resultados = []
    for nombre, codigo in casos:
        with tempfile.TemporaryDirectory() as td:
            base = Path(td)
            r2 = _copiar_bronce(base / "e2")
            r3 = _copiar_bronce(base / "e3")
            for root in (r2, r3):
                ultimo = sorted((root / "data/bronce/erp_simulado/diario").glob("*.csv"))[-1]
                lines = ultimo.read_text(encoding="utf-8").splitlines()
                if codigo == "vacio":
                    ultimo.write_text("", encoding="utf-8")
                elif codigo == "sin_columna":
                    rows = [line.split(",") for line in lines]
                    rows = [[c for i, c in enumerate(r) if i != 7] for r in rows]
                    ultimo.write_text("\n".join(",".join(r) for r in rows) + "\n", encoding="utf-8")
                elif codigo == "campo_extra":
                    lines[1] = lines[1] + ",EXTRA"
                    ultimo.write_text("\n".join(lines) + "\n", encoding="utf-8")
                elif codigo == "fecha_mala":
                    parts = lines[1].split(",")
                    parts[0] = "2026-13-45"
                    lines[1] = ",".join(parts)
                    ultimo.write_text("\n".join(lines) + "\n", encoding="utf-8")
                elif codigo == "duplicado":
                    lines.append(lines[1])
                    ultimo.write_text("\n".join(lines) + "\n", encoding="utf-8")
                elif codigo == "negativo":
                    parts = lines[1].split(",")
                    parts[7] = "-5"
                    lines[1] = ",".join(parts)
                    ultimo.write_text("\n".join(lines) + "\n", encoding="utf-8")
                elif codigo == "disp_mayor":
                    parts = lines[1].split(",")
                    parts[7] = str(int(parts[6]) + 50)
                    lines[1] = ",".join(parts)
                    ultimo.write_text("\n".join(lines) + "\n", encoding="utf-8")
                elif codigo == "tiempo_extremo":
                    parts = lines[1].split(",")
                    parts[11] = "9999.0"
                    lines[1] = ",".join(parts)
                    ultimo.write_text("\n".join(lines) + "\n", encoding="utf-8")
                elif codigo == "osm_truncado":
                    osm_dir = root / "data/bronce/farmacias_osm"
                    (osm_dir / "2099-01-01.json").write_text("{corrupto", encoding="utf-8")

            e2_estado = "ok"
            try:
                gdf_osm, df_erp, osm_n, h_osm, h_erp = e2.procesar_capa_plata(r2)
                e2.procesar_capa_oro(gdf_osm, df_erp, osm_n, h_osm, h_erp, r2)
            except Exception as ex:
                e2_estado = f"caida ({type(ex).__name__})"

            e3_estado = "ok"
            cuarentena = 0
            try:
                e3.ejecutar(r3, completo=True, silencioso=True)
                q_files = list((r3 / "data/cuarentena/diario").glob("*.csv"))
                cuarentena = sum(max(0, sum(1 for _ in q.open(encoding="utf-8")) - 1) for q in q_files)
            except Exception as ex:
                e3_estado = f"caida ({type(ex).__name__})"

            resultados.append({"falla": nombre, "e2": e2_estado, "e3": e3_estado, "registros_en_cuarentena_e3": cuarentena})
    return resultados


def ejecutar_benchmark(repeticiones: int = 5, raiz: Path = RAIZ) -> dict:
    """Ejecuta el benchmark completo y guarda docs/E3/benchmark.json y docs/E3/benchmark.md."""
    sys.path.insert(0, str(RAIZ / "pipeline"))
    with tempfile.TemporaryDirectory() as td:
        tmp = Path(td)
        # Escenario A: operación diaria incremental (35 días)
        r_e2_base = _copiar_bronce(tmp / "e2_base")
        r_e3_inc = _copiar_bronce(tmp / "e3_inc")
        _medir_corrida(r_e3_inc, "e3", completo=True)  # calentamiento de manifiesto previo

        muestras_e2_diario, muestras_e3_diario = [], []
        for i in range(repeticiones):
            # Simular llegada real de un día nuevo (contenido y fecha nuevos) para que E3 sí procese el delta
            fecha_nueva = (dt.date(2026, 12, 10) + dt.timedelta(days=i)).isoformat()
            plantilla = sorted((r_e3_inc / "data/bronce/erp_simulado/diario").glob("*.csv"))[-1]
            lines = plantilla.read_text(encoding="utf-8").splitlines()
            nuevas = [lines[0]]
            for row in lines[1:]:
                p = row.split(",")
                p[0] = fecha_nueva
                p[1] = fecha_nueva[:7]
                nuevas.append(",".join(p))
            (r_e3_inc / "data/bronce/erp_simulado/diario" / f"{fecha_nueva}.csv").write_text("\n".join(nuevas) + "\n", encoding="utf-8")
            shutil.copy2(r_e3_inc / "data/bronce/erp_simulado/diario" / f"{fecha_nueva}.csv", r_e2_base / "data/bronce/erp_simulado/diario" / f"{fecha_nueva}.csv")
            muestras_e2_diario.append(_medir_corrida(r_e2_base, "e2", completo=False))
            muestras_e3_diario.append(_medir_corrida(r_e3_inc, "e3", completo=False))

        # Escenario B: volumen ampliado (~140 días históricos distintos)
        r_e2_hist = _copiar_bronce(tmp / "e2_hist", factor_escala=4)
        r_e3_hist = _copiar_bronce(tmp / "e3_hist", factor_escala=4)
        _medir_corrida(r_e3_hist, "e3", completo=True)
        muestras_e2_hist, muestras_e3_hist = [], []
        for i in range(repeticiones):
            fecha_nueva = (dt.date(2026, 12, 10) + dt.timedelta(days=i)).isoformat()
            plantilla = sorted((r_e3_hist / "data/bronce/erp_simulado/diario").glob("*.csv"))[-1]
            lines = plantilla.read_text(encoding="utf-8").splitlines()
            nuevas = [lines[0]]
            for row in lines[1:]:
                p = row.split(",")
                p[0] = fecha_nueva
                p[1] = fecha_nueva[:7]
                nuevas.append(",".join(p))
            (r_e3_hist / "data/bronce/erp_simulado/diario" / f"{fecha_nueva}.csv").write_text("\n".join(nuevas) + "\n", encoding="utf-8")
            shutil.copy2(r_e3_hist / "data/bronce/erp_simulado/diario" / f"{fecha_nueva}.csv", r_e2_hist / "data/bronce/erp_simulado/diario" / f"{fecha_nueva}.csv")
            muestras_e2_hist.append(_medir_corrida(r_e2_hist, "e2", completo=False))
            muestras_e3_hist.append(_medir_corrida(r_e3_hist, "e3", completo=False))

    fallas = medir_fallas_inyectadas()
    reporte = {
        "repeticiones": repeticiones,
        "escenario_diario_actual": {"e2": _resumir(muestras_e2_diario), "e3_incremental": _resumir(muestras_e3_diario)},
        "escenario_volumen_ampliado": {"e2": _resumir(muestras_e2_hist), "e3_incremental": _resumir(muestras_e3_hist)},
        "fallas_inyectadas": fallas,
    }

    e3_docs = raiz / "docs" / "E3"
    e3_docs.mkdir(parents=True, exist_ok=True)
    (e3_docs / "benchmark.json").write_text(json.dumps(reporte, indent=2, ensure_ascii=False), encoding="utf-8")

    e2d = reporte["escenario_diario_actual"]["e2"]
    e3d = reporte["escenario_diario_actual"]["e3_incremental"]
    e2h = reporte["escenario_volumen_ampliado"]["e2"]
    e3h = reporte["escenario_volumen_ampliado"]["e3_incremental"]

    md = [
        "# Benchmark reproducible E2 vs E3",
        "",
        f"Mediana de **{repeticiones} corridas** en subprocesos aislados (incluyendo tiempo, pico RSS absoluto/delta y `tracemalloc` por corrida).",
        "",
        "## 1. Rendimiento medido",
        "Ambos algoritmos reciben el mismo día nuevo antes de cada medición. La ventana analítica es de 30 días en ambos escenarios; el ampliado almacena aproximadamente 140 archivos históricos, no procesa todos en cada corrida. El calentamiento del manifiesto E3 queda fuera de la medición incremental. RSS es el máximo del proceso (incluye importaciones); tracemalloc cubre asignaciones Python del pipeline.",
        "",
        "| Escenario | Tiempo (s) | RSS pico (MB) | RSS delta (MB) | `tracemalloc` pico (MB) |",
        "|---|---:|---:|---:|---:|",
        f"| Diario actual · E2 (relee 30 días) | {e2d['segundos']['mediana']} | {e2d['rss_pico_mb']['mediana']} | {e2d['rss_delta_mb']['mediana']} | {e2d['tracemalloc_pico_mb']['mediana']} |",
        f"| Diario actual · E3 incremental | {e3d['segundos']['mediana']} | {e3d['rss_pico_mb']['mediana']} | {e3d['rss_delta_mb']['mediana']} | {e3d['tracemalloc_pico_mb']['mediana']} |",
        f"| Volumen ampliado · E2 | {e2h['segundos']['mediana']} | {e2h['rss_pico_mb']['mediana']} | {e2h['rss_delta_mb']['mediana']} | {e2h['tracemalloc_pico_mb']['mediana']} |",
        f"| Volumen ampliado · E3 incremental | {e3h['segundos']['mediana']} | {e3h['rss_pico_mb']['mediana']} | {e3h['rss_delta_mb']['mediana']} | {e3h['tracemalloc_pico_mb']['mediana']} |",
        "",
        "## 2. Resiliencia ante 9 fallas inyectadas",
        "",
        "| Falla inyectada | Resultado E2 | Resultado E3 | Registros aislados en cuarentena |",
        "|---|---|---|---:|",
    ]
    for f in fallas:
        md.append(f"| {f['falla']} | {f['e2']} | {f['e3']} | {f['registros_en_cuarentena_e3']} |")
    (e3_docs / "benchmark.md").write_text("\n".join(md) + "\n", encoding="utf-8")
    return reporte


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--repeticiones", type=int, default=5)
    args = ap.parse_args()
    res = ejecutar_benchmark(repeticiones=args.repeticiones)
    print(json.dumps(res["escenario_diario_actual"], indent=2, ensure_ascii=False))
