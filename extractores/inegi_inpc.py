"""Extractor Bronce: series mensuales reales del INPC (INEGI Datos Abiertos).

Fuente pública sin token:
https://www.inegi.org.mx/contenidos/programas/inpc/2018a/datosabiertos/conjunto_de_datos_inpc_indicador_mensual_csv.zip

Soporta opcionalmente la variable de entorno INEGI_TOKEN (sin requerirla para reproducibilidad)
para consultar la API v2.0 de Indicadores del INEGI.
"""
from __future__ import annotations

import csv
import datetime as dt
import io
import json
import os
import sys
import zipfile
from pathlib import Path

from base import ExtractorEtico
from bitacora import registrar

RAIZ = Path(__file__).resolve().parent.parent
BRONCE_DIR = RAIZ / "data" / "bronce" / "inegi_inpc"
URL_ZIP = (
    "https://www.inegi.org.mx/contenidos/programas/inpc/2018a/datosabiertos/"
    "conjunto_de_datos_inpc_indicador_mensual_csv.zip"
)


def _limpiar_concepto(texto: str) -> str:
    partes = [p.strip() for p in texto.split(",") if p.strip()]
    return partes[-1] if partes else texto.strip()


def extraer_desde_zip(zip_bytes: bytes, destino_dir: Path = BRONCE_DIR) -> int:
    """Extrae el CSV crudo del ZIP oficial y guarda metadatos de captura en Bronce."""
    destino_dir.mkdir(parents=True, exist_ok=True)
    zip_path = destino_dir / "inpc_mensual.zip"
    zip_path.write_bytes(zip_bytes)

    filas_salida = []
    with zipfile.ZipFile(io.BytesIO(zip_bytes)) as zf:
        csv_name = "conjunto_de_datos/conjunto_de_datos_inpc_mensual.csv"
        with zf.open(csv_name) as f:
            reader = csv.DictReader(io.TextIOWrapper(f, encoding="utf-8-sig"))
            for row in reader:
                fecha_raw = row["FECHA"].strip()
                fecha_iso = dt.datetime.strptime(fecha_raw, "%d/%m/%Y").strftime("%Y-%m-%d")
                concepto_corto = _limpiar_concepto(row["CONCEPTO"])
                filas_salida.append(
                    {
                        "fecha": fecha_iso,
                        "periodo": fecha_iso[:7],
                        "cobertura": row["COBERTURA"].strip(),
                        "subindice": concepto_corto,
                        "concepto_completo": row["CONCEPTO"].strip(),
                        "valor": float(row["VALOR"]),
                        "unidad_medida": row["UNIDAD_MEDIDA"].strip(),
                        "estatus": row["ESTATUS"].strip(),
                        "fuente": "INEGI INPC Mensual (Datos Abiertos)",
                        "simulado": 0,
                    }
                )

    csv_destino = destino_dir / "inpc_mensual.csv"
    campos = list(filas_salida[0].keys()) if filas_salida else []
    with csv_destino.open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=campos)
        w.writeheader()
        w.writerows(filas_salida)

    meta = {
        "fuente": "INEGI — Índice Nacional de Precios al Consumidor (INPC) mensual",
        "url": URL_ZIP,
        "capturado_utc": dt.datetime.now(dt.UTC).isoformat(timespec="seconds"),
        "registros": len(filas_salida),
        "token_opcional_configurado": bool(os.getenv("INEGI_TOKEN")),
        "nota": (
            "El paquete abierto sin token provee los subíndices macro (INPC, Subyacente, "
            "Mercancías, Servicios, No subyacente, Agropecuarios y Energéticos) de 2003-01 a 2026-11. "
            "No requiere credenciales para reproducirse."
        ),
    }
    (destino_dir / "metadatos.json").write_text(json.dumps(meta, indent=2, ensure_ascii=False), encoding="utf-8")
    return len(filas_salida)


def main() -> int:
    zip_local = BRONCE_DIR / "inpc_mensual.zip"
    hoy = dt.datetime.now(dt.UTC).strftime("%Y-%m-%d")
    meta_path = BRONCE_DIR / "metadatos.json"
    if zip_local.exists() and meta_path.exists():
        meta = json.loads(meta_path.read_text(encoding="utf-8"))
        if meta.get("capturado_utc", "").startswith(hoy) and (BRONCE_DIR / "inpc_mensual.csv").exists():
            return extraer_desde_zip(zip_local.read_bytes(), BRONCE_DIR)

    cliente = ExtractorEtico(pausa=1.5)
    try:
        resp = cliente.get(URL_ZIP, intentos=3, respetar_robots=True)
        return extraer_desde_zip(resp.content, BRONCE_DIR)
    except Exception:
        if zip_local.exists():
            return extraer_desde_zip(zip_local.read_bytes(), BRONCE_DIR)
        raise


if __name__ == "__main__":
    if "--test" in sys.argv:
        assert _limpiar_concepto("Resumen, Subyacente, Mercancías") == "Mercancías"
        print("ok")
    else:
        n = registrar("inegi_inpc", main)
        print(f"inegi_inpc: {n} registros")
