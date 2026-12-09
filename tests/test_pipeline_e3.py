"""Pruebas del pipeline optimizado E3: equivalencia con E2, reproducibilidad, incremental y fallas."""
from __future__ import annotations

import hashlib
import shutil
import sys
from pathlib import Path

import pandas as pd
import pytest

RAIZ = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RAIZ / "pipeline"))

import e2_geoespacial as e2  # noqa: E402
import e3_optimizado as e3  # noqa: E402
import publicar_dataset  # noqa: E402


def _copiar_bronce(destino: Path, dias: int = 32) -> Path:
    shutil.copytree(RAIZ / "data" / "bronce" / "farmacias_osm", destino / "data" / "bronce" / "farmacias_osm")
    diario_dst = destino / "data" / "bronce" / "erp_simulado" / "diario"
    diario_dst.mkdir(parents=True, exist_ok=True)
    for f in sorted((RAIZ / "data" / "bronce" / "erp_simulado" / "diario").glob("*.csv"))[-dias:]:
        shutil.copy2(f, diario_dst / f.name)
    return destino


@pytest.fixture(scope="module")
def base_e3(tmp_path_factory):
    d = _copiar_bronce(tmp_path_factory.mktemp("e3_base"))
    e3.ejecutar(d, completo=True, silencioso=True)
    return d


def test_equivalencia_numerica_e2_y_e3(base_e3, tmp_path):
    r2 = _copiar_bronce(tmp_path / "e2")
    gdf_osm, df_erp, osm_name, h_osm, h_erp = e2.procesar_capa_plata(r2)
    cob2, fac2 = e2.procesar_capa_oro(gdf_osm, df_erp, osm_name, h_osm, h_erp, r2)

    cob3 = pd.read_csv(base_e3 / "data" / "oro" / "cobertura_farmacias_colima.csv")
    fac3 = pd.read_csv(base_e3 / "data" / "oro" / "factores_desabasto_oro.csv")

    cols_fac = ["id_oro", "municipio", "grupo_terapeutico", "es_fin_mes", "recetas_totales", "piezas_prescritas", "piezas_dispensadas", "vales_totales", "tasa_abasto_media_pct"]
    pd.testing.assert_frame_equal(fac2[cols_fac], fac3[cols_fac])
    cols_cob = ["id_oro", "municipio", "total_establecimientos_osm", "farmacias_osm", "clinicas_hospitales_osm", "establecimientos_radio_1km_centro"]
    pd.testing.assert_frame_equal(cob2[cols_cob], cob3[cols_cob])


def test_reproducibilidad_bit_a_bit_oro(base_e3, tmp_path):
    copia = tmp_path / "rep"
    shutil.copytree(base_e3, copia)
    huellas_antes = {
        f.name: hashlib.sha256(f.read_bytes()).hexdigest()
        for f in (copia / "data" / "oro").glob("*.csv")
    }
    e3.ejecutar(copia, completo=True, silencioso=True)
    huellas_despues = {
        f.name: hashlib.sha256(f.read_bytes()).hexdigest()
        for f in (copia / "data" / "oro").glob("*.csv")
    }
    assert huellas_antes == huellas_despues


def test_incremental_no_relee_sin_cambios(base_e3, tmp_path):
    copia = tmp_path / "inc"
    shutil.copytree(base_e3, copia)
    res = e3.ejecutar(copia, completo=False, silencioso=True)
    assert res["erp"]["archivos_leidos"] == 0


def test_aisla_falla_en_cuarentena_sin_contaminar_oro(base_e3, tmp_path):
    copia = tmp_path / "falla"
    shutil.copytree(base_e3, copia)
    ultimo = sorted((copia / "data" / "bronce" / "erp_simulado" / "diario").glob("*.csv"))[-1]
    lineas = ultimo.read_text(encoding="utf-8").splitlines()
    # Fila imposible: dispensadas > prescritas
    partes = lineas[1].split(",")
    partes[7] = str(int(partes[6]) + 100)
    lineas.append(",".join(partes))
    ultimo.write_text("\n".join(lineas) + "\n", encoding="utf-8")

    res = e3.ejecutar(copia, completo=False, silencioso=True)
    assert res["erp"]["filas_cuarentena"] == 1
    assert (copia / "data" / "cuarentena" / "diario" / f"{ultimo.stem}_rechazos.csv").exists()


def test_archivo_previamente_valido_invalidado_purga_parquet_en_plata(base_e3, tmp_path):
    copia = tmp_path / "purga"
    shutil.copytree(base_e3, copia)
    ultimo = sorted((copia / "data" / "bronce" / "erp_simulado" / "diario").glob("*.csv"))[-1]
    parquet_previo = copia / "data" / "plata" / "erp_diario" / f"{ultimo.stem}.parquet"
    assert parquet_previo.exists()

    # Ahora el archivo de Bronce llega vacío (100% inválido)
    ultimo.write_text("", encoding="utf-8")
    e3.ejecutar(copia, completo=False, silencioso=True)
    assert not parquet_previo.exists(), "Un archivo Bronce invalidado no debe dejar Parquet obsoleto en Plata"


def test_mapa_folium_y_publicar_dataset_en_copia(base_e3, tmp_path):
    copia = tmp_path / "pub"
    shutil.copytree(base_e3, copia)
    shutil.copy2(RAIZ / "data/oro/serie_mensual_oro.csv", copia / "data/oro/serie_mensual_oro.csv")
    gdf_osm, _, _, _, _ = e2.procesar_capa_plata(copia)
    cob = pd.read_csv(copia / "data/oro/cobertura_farmacias_colima.csv")
    mapa = e2.generar_mapa_folium(gdf_osm, cob, copia)
    assert mapa.exists()
    pub = publicar_dataset.publicar(copia)
    assert pub["archivos_publicados"] == 5 and (copia / "dataset/SHA256SUMS.txt").exists()
