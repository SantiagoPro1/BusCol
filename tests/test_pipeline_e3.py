"""Pruebas del pipeline optimizado (Entrega E3).

Corren sobre una copia temporal de los últimos 35 días de Bronce: no tocan los datos del repositorio.
Verifican que E3 da los mismos resultados que E2, que es reproducible e incremental, que cada falla
de Bronce queda aislada en cuarentena y que el linaje se puede recalcular desde Bronce.
"""
import hashlib
import json
import shutil
import sys
from pathlib import Path

import pandas as pd
import pyarrow as pa
import pytest

RAIZ = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RAIZ / "extractores"))

import benchmark_e3  # noqa: E402
import pipeline_e3 as p  # noqa: E402

CLAVE = ["ruta", "tipo", "es_pico", "es_fin_semana"]
METRICAS = ["total_viajes", "retraso_medio_min", "retraso_std_min", "retraso_max_min", "duracion_media_min"]


def _copiar(destino: Path, dias: int = 35) -> Path:
    for sub in ("data/bronce/paradas", "data/referencia"):
        shutil.copytree(RAIZ / sub, destino / sub)
    viajes = destino / "data/bronce/gps_simulado/viajes"
    viajes.mkdir(parents=True)
    for f in sorted((RAIZ / "data/bronce/gps_simulado/viajes").glob("*.csv"))[-dias:]:
        shutil.copy2(f, viajes / f.name)
    return destino


@pytest.fixture(scope="module")
def base(tmp_path_factory):
    d = _copiar(tmp_path_factory.mktemp("base"))
    p.ejecutar(d, completo=True, silencioso=True)
    return d


@pytest.fixture
def copia(base, tmp_path):
    d = tmp_path / "copia"
    shutil.copytree(base, d)
    return d


def _oro(d: Path, nombre: str) -> pd.DataFrame:
    return pd.read_csv(d / "data/oro" / nombre)


def test_mismos_resultados_que_e2(base, tmp_path):
    import geo_procesamiento as g
    e2 = _copiar(tmp_path / "e2")
    g.RAIZ, g.BRONCE_PARADAS = e2, e2 / "data/bronce/paradas"
    g.BRONCE_VIAJES, g.TRAZOS_FILE = e2 / "data/bronce/gps_simulado/viajes", e2 / "data/referencia/trazos_osrm.json"
    g.PLATA_DIR, g.ORO_DIR = e2 / "data/plata", e2 / "data/oro"
    paradas, rutas = g.procesar_capa_plata()
    g.procesar_capa_oro(paradas, rutas)

    f2, f3 = _oro(e2, "factores_retraso_oro.csv"), _oro(base, "factores_retraso_oro.csv")
    pd.testing.assert_frame_equal(f2[CLAVE + METRICAS + ["id_oro"]], f3[CLAVE + METRICAS + ["id_oro"]])
    cols = ["id_oro", "paradas_en_corredor_300m", "densidad_paradas_por_km", "paradas_con_refugio",
            "paradas_con_banca", "lineage_muestra_nodos_bronce"]
    pd.testing.assert_frame_equal(_oro(e2, "cobertura_rutas_paradas.csv")[cols], _oro(base, "cobertura_rutas_paradas.csv")[cols])


def test_reproducible_mismos_datos_mismos_archivos(copia):
    huella = lambda: {f.name: hashlib.sha256(f.read_bytes()).hexdigest() for f in (copia / "data/oro").glob("*.csv")}  # noqa: E731
    antes = huella()
    p.ejecutar(copia, completo=True, silencioso=True)
    assert huella() == antes


def test_incremental_solo_lee_lo_nuevo_y_da_lo_mismo(copia, base):
    assert p.ejecutar(copia, silencioso=True)["viajes"]["archivos_leidos"] == 0
    ultimo = sorted((copia / "data/bronce/gps_simulado/viajes").glob("*.csv"))[-1]
    lineas = ultimo.read_text(encoding="utf-8").splitlines()
    ultimo.write_text("\n".join(lineas[:-3]) + "\n", encoding="utf-8")  # llega una captura distinta
    rep = p.ejecutar(copia, silencioso=True)
    assert rep["viajes"]["archivos_leidos"] == 1
    incremental = _oro(copia, "factores_retraso_oro.csv")
    p.ejecutar(copia, completo=True, silencioso=True)
    pd.testing.assert_frame_equal(incremental, _oro(copia, "factores_retraso_oro.csv"))
    assert incremental["total_viajes"].sum() == _oro(base, "factores_retraso_oro.csv")["total_viajes"].sum() - 3


@pytest.mark.parametrize("falla, motivo", [
    ("fila_mal_formada", "fila_mal_formada"),
    ("fechas_invalidas", "fecha_invalida"),
    ("viajes_duplicados", "duplicado"),
    ("duracion_negativa", "duracion_fuera_de_rango"),
    ("retraso_absurdo", "retraso_fuera_de_rango"),
    ("ruta_desconocida", "ruta_desconocida"),
])
def test_filas_defectuosas_van_a_cuarentena(copia, base, falla, motivo):
    n = benchmark_e3.inyectar(copia, falla)
    rep = p.ejecutar(copia, silencioso=True)
    assert rep["viajes"]["rechazos_por_motivo"] == {motivo: n}
    archivo = sorted((copia / "data/bronce/gps_simulado/viajes").glob("*.csv"))[-5].name
    cuarentena = pd.read_csv(copia / "data/cuarentena/viajes" / archivo, dtype=str)
    assert (cuarentena["motivo"] == motivo).sum() == n
    # Nada inventado en Oro: solo faltan los registros rechazados (los duplicados no restan nada).
    total = _oro(copia, "factores_retraso_oro.csv")["total_viajes"].sum()
    esperado = _oro(base, "factores_retraso_oro.csv")["total_viajes"].sum() - (0 if falla == "viajes_duplicados" else n)
    assert total == esperado
    assert set(_oro(copia, "factores_retraso_oro.csv")["ruta"]) <= set(p.RUTAS_METADATA)


@pytest.mark.parametrize("falla", ["archivo_vacio", "columna_faltante"])
def test_archivo_inservible_se_rechaza_sin_tumbar_el_proceso(copia, falla):
    benchmark_e3.inyectar(copia, falla)
    rep = p.ejecutar(copia, silencioso=True)
    assert len(rep["viajes"]["archivos_rechazados"]) == 1
    assert list((copia / "data/cuarentena/viajes").glob("*.archivo_rechazado.txt"))


def test_captura_de_paradas_corrupta_usa_la_anterior(copia):
    benchmark_e3.inyectar(copia, "captura_paradas_corrupta")
    rep = p.ejecutar(copia, silencioso=True)
    assert len(rep["paradas"]["capturas_descartadas"]) == 1
    assert rep["paradas"]["paradas"] > 0


def test_linaje_se_recalcula_desde_bronce(base):
    cob = _oro(base, "cobertura_rutas_paradas.csv")
    for _, f in cob.iterrows():
        bronce = (base / f["lineage_archivo_bronce_paradas"]).read_bytes()
        assert hashlib.sha256(bronce).hexdigest() == f["lineage_sha256_bronce_paradas"]
        assert p.hash_cobertura(f["ruta"], f["paradas_en_corredor_300m"], f["lineage_sha256_bronce_paradas"],
                                f["lineage_sha256_referencia_trazos"]) == f["lineage_hash_sha256"]
    fac = _oro(base, "factores_retraso_oro.csv")
    ventana = sorted((base / "data/bronce/gps_simulado/viajes").glob("*.csv"))[-30:]
    sha_ventana = hashlib.sha256("".join(hashlib.sha256(a.read_bytes()).hexdigest() for a in ventana).encode()).hexdigest()
    assert (fac["lineage_sha256_ventana"] == sha_ventana).all()
    assert all(p.hash_factor(i, r, sha_ventana) == h for i, r, h in zip(fac["id_oro"], fac["ruta"], fac["lineage_hash_sha256"]))


def test_fechas_con_zona_a_utc():
    r = p.fecha_utc(pa.array(["2026-08-01T05:30-06:00", "2026-08-01T11:31:19Z", "2026-08-01T05:31:19+05:30",
                              "2026-13-45T99:00-06:00", "basura", ""])).to_pylist()
    assert [x.isoformat() if x else None for x in r] == [
        "2026-08-01T11:30:00+00:00", "2026-08-01T11:31:19+00:00", "2026-08-01T00:01:19+00:00", None, None, None]


def test_manifiesto_registra_cada_archivo(base):
    m = json.loads((base / "data/plata/_manifiesto_viajes.json").read_text(encoding="utf-8"))
    assert m["version"] == p.VERSION and len(m["archivos"]) == 35
    assert all(len(a["sha256"]) == 64 and a["estado"] == "ok" for a in m["archivos"].values())
