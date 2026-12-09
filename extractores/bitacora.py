"""Bitácora de ejecuciones de captura: una fila por corrida y fuente (data/bronce/bitacora.csv)."""
from __future__ import annotations

import csv
import datetime as dt
import time
from pathlib import Path
from typing import Callable

RAIZ = Path(__file__).resolve().parent.parent
BITACORA = RAIZ / "data" / "bronce" / "bitacora.csv"


def registrar(fuente: str, fn: Callable[[], int], bitacora: Path = BITACORA) -> int:
    """Ejecuta fn() y registra inicio UTC, fuente, estado, registros nuevos, duración y error."""
    bitacora.parent.mkdir(parents=True, exist_ok=True)
    inicio = dt.datetime.now(dt.UTC)
    t0 = time.monotonic()
    estado, registros, error = "ok", 0, ""
    try:
        registros = int(fn() or 0)
        return registros
    except Exception as e:
        estado = "error"
        error = f"{type(e).__name__}: {e}"[:300]
        raise
    finally:
        nuevo = not bitacora.exists()
        with bitacora.open("a", newline="", encoding="utf-8") as f:
            w = csv.writer(f)
            if nuevo:
                w.writerow(["inicio_utc", "fuente", "estado", "registros_nuevos", "segundos", "error"])
            w.writerow(
                [
                    inicio.isoformat(timespec="seconds"),
                    fuente,
                    estado,
                    registros,
                    round(time.monotonic() - t0, 2),
                    error,
                ]
            )
