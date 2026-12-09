"""Ejecuta las capas reales sobre una captura aislada para la demo WPF."""
import csv
import json
from pathlib import Path
import shutil
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "pipeline"))
import e1_limpieza
import e3_optimizado
import publicar_dataset


def main():
    with tempfile.TemporaryDirectory(prefix="farmacia-demo-") as temp:
        demo = Path(temp)
        shutil.copytree(ROOT / "data/bronce", demo / "data/bronce")
        diario = max((demo / "data/bronce/erp_simulado/diario").glob("*.csv"))
        with diario.open(encoding="utf-8", newline="") as archivo:
            filas = list(csv.DictReader(archivo))
        invalida = dict(filas[0])
        invalida["piezas_dispensadas"] = str(int(invalida["piezas_prescritas"]) + 1)
        with diario.open("a", encoding="utf-8", newline="") as archivo:
            csv.DictWriter(archivo, fieldnames=list(invalida)).writerow(invalida)
        limpieza = e1_limpieza.ejecutar(demo)
        pipeline = e3_optimizado.ejecutar(demo, completo=True, silencioso=True)
        publicacion = publicar_dataset.publicar(demo)
        cuarentena = []
        for ruta in (demo / "data/cuarentena/diario").glob("*.csv"):
            with ruta.open(encoding="utf-8", newline="") as archivo:
                cuarentena.extend(csv.DictReader(archivo))
        with (demo / "data/oro/factores_desabasto_oro.csv").open(encoding="utf-8", newline="") as archivo:
            oro = list(csv.DictReader(archivo))
        print(json.dumps(dict(lote=diario.name, filas=len(filas)+1, limpieza=limpieza,
                              pipeline=pipeline, publicacion=publicacion, cuarentena=cuarentena,
                              oro=oro, hashes=(demo / "dataset/SHA256SUMS.txt").read_text())))


if __name__ == "__main__":
    main()
