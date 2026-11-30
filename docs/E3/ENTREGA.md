# Entrega E3 · BusCol: observatorio de rutas suburbanas de Colima

**Entrega:** [E3] Trusted Data Lab: Capa Oro, optimización y dataset publicado (15 % de la Unidad 4)
**Equipo:** Joel Emiliano Salazar Figueroa (@EmiSalazarrrr) · Santiago García García (@SantiagoPro1)
**Etiqueta de Git:** `e3`
**Repositorio:** [https://github.com/SantiagoPro1/BusCol](https://github.com/SantiagoPro1/BusCol)
**Fecha de entrega:** 29 de noviembre de 2026

---

## Resumen en tres líneas

1. **Optimizamos el pipeline y lo medimos contra el de E2.** Con 10× camiones, la corrida diaria tarda **−49 %**, usa **−41 % de RSS** y **−65 % de memoria Python**. Las caídas ante fallas en Bronce bajan de **2 de 9 a 0 de 9**, y los registros defectuosos que llegan a Oro de **327 a 0**. Las mismas entradas dan los mismos archivos Oro (antes nunca).
2. **Publicamos el dataset limpio** en [`dataset/`](../../dataset/) y en el release `e3`, como Frictionless Data Package con diccionario de datos y sumas SHA-256. Licencias: **ODbL 1.0** para lo derivado de OpenStreetMap y **CC BY 4.0** para lo simulado.
3. **Documentamos el dataset** con una ficha técnica estándar ([datasheet.md](datasheet.md)): motivación, composición, recolección, preprocesamiento, usos recomendados y no recomendados, distribución y mantenimiento.

---

## Matriz de cumplimiento

| Entregable pedido | Evidencia | Ubicación |
|---|---|---|
| **1. Optimización medida:** tiempo de ejecución | Mediana de 7 corridas por escenario en procesos aislados: operación diaria, 10× datos y reconstrucción completa | [optimizacion.md §2](optimizacion.md#2-tiempo-y-memoria-mediana-de-7-corridas) · [benchmark.md](benchmark.md) · [benchmark.json](benchmark.json) |
| **1. Optimización medida:** uso de memoria | Pico de RSS del sistema operativo (`peak_wset`) y pico de `tracemalloc`, medidos por separado | Mismo lugar |
| **1. Optimización medida:** reducción de errores | 9 fallas inyectadas (caídas y registros malos en Oro), reproducibilidad entre corridas, linaje recalculable y reintentos de captura (4 capturas perdidas por 502 en la bitácora) | [optimizacion.md §3](optimizacion.md#3-reducción-de-errores) |
| Código optimizado | Pipeline incremental con Arrow, particiones diarias, cuarentena y linaje reproducible | [`extractores/pipeline_e3.py`](../../extractores/pipeline_e3.py) |
| Medición reproducible | Script del benchmark (antes y después en el mismo equipo y con los mismos datos) | [`extractores/benchmark_e3.py`](../../extractores/benchmark_e3.py) |
| Pruebas | 15 pruebas nuevas: equivalencia con E2, reproducibilidad, incremental, cada falla y linaje. Con las previas, 24 en total, todas pasan | [`tests/test_pipeline_e3.py`](../../tests/test_pipeline_e3.py) |
| Captura más robusta | Reintentos con espera y espejo de Overpass, con prueba simulada | [`extractores/paradas.py`](../../extractores/paradas.py) |
| **2. Dataset limpio con licencia abierta** | 6 recursos en CSV y GeoJSON, `datapackage.json`, diccionario, `LICENSE.md` y `SHA256SUMS.txt` | [`dataset/`](../../dataset/) · release `e3` en GitHub · [`extractores/publicar_dataset.py`](../../extractores/publicar_dataset.py) |
| **2. Ficha técnica (Datasheet for Datasets)** | Motivación, composición, recolección, preprocesamiento, usos recomendados y no recomendados, distribución y mantenimiento | [`docs/E3/datasheet.md`](datasheet.md) |
| **3. Ficha de entrega y relatoría** | Este documento y la relatoría de la etapa | [`docs/E3/ENTREGA.md`](ENTREGA.md) · [`docs/relatoria-E3.md`](../relatoria-E3.md) |
| **Etiqueta** | Tag `e3` en el repositorio remoto | `git checkout e3` |

---

## Resultados principales

| Indicador | E2 | E3 |
|---|---:|---:|
| Corrida diaria con 10× camiones: tiempo | 0.761 s | **0.388 s** (−49 %) |
| Corrida diaria con 10× camiones: pico de RSS | 30.4 MB | **18.0 MB** (−41 %) |
| Corrida diaria con 10× camiones: pico de memoria Python | 28.5 MB | **9.9 MB** (−65 %) |
| Corrida diaria con datos actuales: memoria Python | 4.6 MB | **1.3 MB** (−71 %) |
| Caídas ante 9 fallas inyectadas | 2 | **0** |
| Registros defectuosos que llegan a Oro | 327 | **0** |
| Archivos Oro idénticos entre dos corridas con los mismos datos | 0 de 2 | **2 de 2** |
| Días de historia que puede procesar | 30 | **121, todos** |

**Lo que no mejoró, dicho con claridad.**

- *Volumen actual:* la corrida diaria empata en tiempo (−6 %) y usa 1.6 MB más de RSS. Dominan los costos fijos (paradas, cruce espacial, escritura).
- *Reconstrucción completa:* es más lenta que en la E2. Valida, escribe una partición por día y genera productos nuevos (Plata de viajes, cuarentena, manifiesto). Ocurre una sola vez por versión del pipeline. Detalle en [optimizacion.md](optimizacion.md).

---

## Arquitectura E3

```
[ Bronce: crudo e inmutable ]
├── data/bronce/gps_simulado/viajes/AAAA-MM-DD.csv     121 días, 30,751 viajes (simulados)
├── data/bronce/paradas/AAAA-MM-DD.json                capturas diarias de Overpass (161 paradas)
└── data/referencia/trazos_osrm.json                   8 trazos OSRM
              │  pipeline_e3.py: manifiesto SHA-256 → solo lo nuevo · Arrow · 9 reglas
              ▼
[ Plata ]                                              [ Cuarentena ]
├── data/plata/viajes/AAAA-MM-DD.parquet  (por día)    └── data/cuarentena/viajes/  (filas y archivos
├── data/plata/paradas_colima.parquet                        rechazados, con su motivo)
├── data/plata/rutas_trazos.parquet
└── data/plata/_manifiesto_viajes.json
              │  sjoin 300 m (EPSG:6369) · agregación de 30 días · linaje recalculable
              ▼
[ Oro ]
├── data/oro/cobertura_rutas_paradas.parquet/csv
├── data/oro/factores_retraso_oro.parquet/csv
└── data/oro/_ejecucion.json      (reporte de la corrida: tiempos, rechazos)
              │  publicar_dataset.py
              ▼
[ Dataset publicado ]  dataset/ + release e3 (.zip)
```

---

## Cómo reproducir y evaluar

```bash
git clone https://github.com/SantiagoPro1/BusCol.git
cd BusCol
git checkout e3
pip install geopandas shapely pyarrow pandas psutil pytest

python extractores/pipeline_e3.py --completo   # Plata y Oro desde Bronce
python extractores/publicar_dataset.py         # dataset/
python -m pytest tests -q                      # 24 pruebas
python extractores/benchmark_e3.py             # ~10 min; regenera docs/E3/benchmark.md
cd dataset && sha256sum -c SHA256SUMS.txt      # integridad del dataset publicado
```

Ejecución de las pruebas:

```text
$ python -m pytest tests -q
........................                                                 [100%]
24 passed in 19.01s
```
