"""Pruebas de extractores éticos, bitácora, INEGI, clima, Cero PII y determinismo."""
from __future__ import annotations

import datetime as dt
import io
import json
import sys
import zipfile
from pathlib import Path

import pytest

RAIZ = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RAIZ / "extractores"))

import base  # noqa: E402
import bitacora  # noqa: E402
import clima_colima  # noqa: E402
import erp_simulado  # noqa: E402
import farmacias_osm  # noqa: E402
import inegi_inpc  # noqa: E402


@pytest.mark.parametrize("nombre,operador", [
    ("Dr. Ernesto Ficticio Ruiz", "Dra. Ana Lopez"),
    ("Juan Perez Lopez", "Maria Garcia Ruiz"),
    ("Farmacia Juan Perez", "Empresa de Maria Garcia"),
])
def test_farmacias_osm_elimina_pii_y_nombres_medicos(nombre, operador):
    crudo = {
        "type": "node",
        "id": 999,
        "lat": 19.25,
        "lon": -103.72,
        "tags": {
            "amenity": "clinic",
            "name": nombre,
            "phone": "3121234567",
            "email": "contacto@prueba.mx",
            "operator": operador,
        },
    }
    dep = farmacias_osm.depurar_elemento_osm(crudo)
    assert dep is not None
    assert set(dep.keys()) == farmacias_osm.CAMPOS_PERMITIDOS
    assert "Gustavo" not in dep["nombre"] and "Dr." not in dep["nombre"]
    assert dep["operador"] == "No especificado"
    assert dep["nombre"] == f"Establecimiento clinic ({dep['municipio']})"


def test_erp_simulado_determinista_y_genera_historico(tmp_path):
    r1 = erp_simulado.generar_fila_dia(dt.date(2026, 11, 10), "Colima", "Antibioticos", {}, {})
    r2 = erp_simulado.generar_fila_dia(dt.date(2026, 11, 10), "Colima", "Antibioticos", {}, {})
    assert r1 == r2 and r1["simulado"] == 1
    assert r1["piezas_dispensadas"] <= r1["piezas_prescritas"]

    n = erp_simulado.generar_historico(
        inicio_diario=dt.date(2026, 11, 1),
        fin_diario=dt.date(2026, 11, 3),
        inicio_mensual=dt.date(2026, 10, 1),
        fin_mensual=dt.date(2026, 11, 30),
        destino_dir=tmp_path,
    )
    assert n == 60
    assert (tmp_path / "historico_mensual.csv").exists()


def test_inegi_y_clima_extractores_y_bitacora(tmp_path):
    # Clima
    n_c = clima_colima.guardar_respuesta(
        {"daily": {"time": ["2026-11-01", "2026-11-02"], "temperature_2m_mean": [25.0, 26.0], "precipitation_sum": [0.0, 1.2]}},
        "http://test",
        tmp_path / "clima",
    )
    assert n_c == 2 and (tmp_path / "clima" / "colima_diario.csv").exists()

    # INEGI ZIP en memoria
    buf = io.BytesIO()
    with zipfile.ZipFile(buf, "w") as zf:
        zf.writestr(
            "conjunto_de_datos/conjunto_de_datos_inpc_mensual.csv",
            "COBERTURA,PERIODICIDAD,FECHA,CONCEPTO,VALOR,UNIDAD_MEDIDA,ESTATUS\n"
            'Nacional,Mensual,01/11/2026,"INPC, Subyacente, Mercancías",142.5,Índice,Cifras definitivas\n',
        )
    n_i = inegi_inpc.extraer_desde_zip(buf.getvalue(), tmp_path / "inpc")
    assert n_i == 1 and json.loads((tmp_path / "inpc" / "metadatos.json").read_text(encoding="utf-8"))["registros"] == 1

    # Bitácora registra ok y error
    log_csv = tmp_path / "bitacora.csv"
    assert bitacora.registrar("fuente_ok", lambda: 5, bitacora=log_csv) == 5
    with pytest.raises(RuntimeError):
        bitacora.registrar("fuente_err", lambda: (_ for _ in ()).throw(RuntimeError("fallo")), bitacora=log_csv)
    txt = log_csv.read_text(encoding="utf-8")
    assert "fuente_ok,ok,5" in txt and "fuente_err,error,0" in txt


def test_extractor_etico_bloquea_robots_y_reintenta(monkeypatch):
    ext = base.ExtractorEtico(pausa=0.0)

    class ReglaBloqueo:
        def can_fetch(self, ua, url):
            return False

        def crawl_delay(self, ua):
            return 0

    monkeypatch.setattr(ext, "_reglas", lambda url: ReglaBloqueo())
    with pytest.raises(PermissionError):
        ext.get("https://ejemplo.local/privado", respetar_robots=True)

    intentos = []

    class RespOk:
        def __init__(self, code):
            self.status_code = code

        def raise_for_status(self):
            return None

    def fake_get(url, timeout=30):
        intentos.append(url)
        return RespOk(503 if len(intentos) == 1 else 200)

    monkeypatch.setattr(ext.sesion, "get", fake_get)
    r = ext.get("https://ejemplo.local/ok", intentos=2, respetar_robots=False)
    assert r.status_code == 200 and len(intentos) == 2
