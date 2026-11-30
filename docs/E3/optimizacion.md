# Optimización medida del pipeline (E3)

**Proyecto:** BusCol: observatorio de rutas suburbanas de Colima
**Antes:** `extractores/geo_procesamiento.py` (E2-v1.0) · **Después:** `extractores/pipeline_e3.py` (E3-v1.0)
**Cómo se midió:** `python extractores/benchmark_e3.py --repeticiones 7` → [benchmark.md](benchmark.md) y [benchmark.json](benchmark.json) (datos crudos, mínimos y máximos)

Los dos pipelines producen **las mismas tablas Oro**: mismas 32 combinaciones de factores y mismas coberturas por ruta. La prueba `tests/test_pipeline_e3.py::test_mismos_resultados_que_e2` lo verifica. Lo que cambia es cómo se llega a ellas.

---

## 1. Qué se cambió y por qué

| # | Problema en E2 (medido o encontrado en el código) | Cambio en E3 |
|---|---|---|
| 1 | Cada ejecución relee y reprocesa los 30 días aunque solo haya llegado uno nuevo. | **Ingesta incremental.** Un manifiesto (`data/plata/_manifiesto_viajes.json`) guarda el SHA-256 de cada archivo de Bronce, y como el índice de Git solo lo recalcula si cambia el tamaño o la fecha. Se procesan únicamente los días nuevos o modificados. |
| 2 | Las columnas de texto quedan como un objeto Python por fila. Se agregan dos columnas de texto por viaje (`origen_archivo_viaje`, `dia_semana`) y las banderas se calculan con `apply(lambda)`. | **Lectura y validación en Arrow (C++):** fechas, números y reglas se evalúan por lote, no por fila. **Plata particionada por día** (`data/plata/viajes/AAAA-MM-DD.parquet`). Oro lee solo las particiones y columnas de su ventana, con los textos como categorías. Banderas vectorizadas y cruce espacial con un solo `sjoin`. |
| 3 | `pd.to_datetime(..., errors="coerce")` convierte en silencio una fecha mala en NaT, y la fila se cuenta como "valle, entre semana". Duplicados, rutas inventadas y valores imposibles llegan directo a Oro. | **9 reglas de calidad con cuarentena** (`data/cuarentena/viajes/`): fecha inválida, número inválido, ruta desconocida, tipo incoherente, fecha distinta al archivo, duración fuera de rango, retraso fuera de rango, llegada antes de salida y duplicado. Más las filas mal formadas y los archivos inservibles. |
| 4 | Un archivo vacío o una captura de paradas cortada tumban todo el pipeline. | El archivo se rechaza con su motivo y el resto sigue. Para las paradas se usa la última captura válida. |
| 5 | Los hashes de linaje incluyen la hora de ejecución: con los mismos datos, cada corrida da archivos Oro distintos y nadie puede recalcular la firma. | **Linaje reproducible:** las firmas dependen solo del contenido de Bronce (`lineage_sha256_bronce_paradas`, `lineage_sha256_ventana`) y se recalculan en las pruebas. La hora de ejecución va aparte, en `data/oro/_ejecucion.json`. |
| 6 | `lineage_fecha_ingesta_primer_lote` estaba fijo en el código (`2026-08-01T05:30:00`), aunque la ventana empieza el 31 de octubre. | Se calcula de los datos: primera salida de la ventana y `lineage_datos_hasta`. |
| 7 | Arrow usa por omisión mimalloc, que reserva bloques y no los devuelve: con lotes chicos triplicaba el pico de memoria. | Se usa el administrador de memoria del sistema (13.6 MB → 6.1 MB en la corrida incremental, sin perder velocidad). |
| 8 | Captura de paradas sin reintentos: **4 de 59 capturas** de la bitácora se perdieron por `HTTP 502 Bad Gateway`. | `extractores/paradas.py` reintenta con espera (10 s, 30 s) ante 429/5xx o red caída y, si el servidor principal sigue fallando, usa un espejo público de Overpass. La prueba `--test` simula dos 502 y un servidor caído. |

---

## 2. Tiempo y memoria (mediana de 7 corridas)

Cada medición corre en un proceso nuevo sobre una copia de Bronce. Antes de medir se inicializan las librerías que ambos cargan la primera vez (proyecciones de pyproj, Parquet). Eso cuesta unos 2.5 s, es idéntico en los dos y se reporta aparte como "proceso completo". El pico de RSS se lee del sistema operativo (`peak_wset`). `tracemalloc` corre en una pasada separada porque frena la ejecución.

| Escenario | Tiempo | Pico RSS | Pico memoria Python | Proceso completo |
|---|---:|---:|---:|---:|
| **Operación diaria** (llega un día nuevo, 121 días en Bronce) | | | | |
| E2 · relee los 30 días | 0.363 s | 7.2 MB | 4.6 MB | 2.67 s |
| E3 · incremental | 0.342 s | 8.8 MB | **1.3 MB** | 2.60 s |
| **Con 10× camiones** (72,729 viajes en 30 días, como con GPS real en más unidades) | | | | |
| E2 · relee los 30 días | 0.761 s | 30.4 MB | 28.5 MB | 3.04 s |
| E3 · incremental | **0.388 s** | **18.0 MB** | **9.9 MB** | 2.64 s |
| **Reconstrucción completa** (sin manifiesto) | | | | |
| E2 · 30 días | 0.344 s | 7.3 MB | 4.4 MB | 2.63 s |
| E3 · 30 días | 1.027 s | 11.8 MB | 3.0 MB | 3.36 s |
| E3 · toda la historia (121 días, 30,751 viajes) | 2.335 s | 15.0 MB | 3.5 MB | 4.62 s |

**Resultado:**

- **Con 10× camiones**, en la operación diaria la E3 tarda **−49 %**, usa **−41 % de RSS** y **−65 % de memoria Python**. El costo de la E2 crece con el tamaño de su ventana; el de la E3 crece con lo que llega nuevo.
- **Con el volumen actual** (≈ 250 viajes por día), la operación diaria empata en tiempo (−6 %). La memoria Python baja **−71 %** y el RSS sube 1.6 MB. Con datos tan chicos dominan los costos fijos: las paradas, el cruce espacial y la escritura de archivos son iguales en los dos.
- **La reconstrucción completa es más lenta en la E3** (+198 % con 30 días). Valida 9 reglas, escribe una partición por día y guarda Plata de viajes y la cuarentena, productos que la E2 no generaba. En Windows cada archivo nuevo además pasa por el antivirus. Solo ocurre al cambiar de versión del pipeline o con `--completo`, no en la operación diaria. Con ella la E3 procesa **toda la historia** (121 días), cuando la E2 solo podía con 30.

---

## 3. Reducción de errores

### 3.1 Fallas inyectadas en Bronce

Cada falla se mete en una copia limpia de Bronce y se corren ambos pipelines. "Llegan a Oro" son los registros defectuosos que quedan agregados en las métricas.

| Falla | Registros afectados | E2 | E3 |
|---|---:|---|---|
| Archivo vacío (0 bytes) | 207 | ❌ se cae (`EmptyDataError`) | ✅ archivo rechazado · 0 llegan a Oro |
| Falta la columna `retraso_min` | 207 | ⚠️ termina · 207 llegan a Oro (15 combinaciones alteradas) | ✅ archivo rechazado · 0 llegan a Oro |
| Filas con un campo de más | 20 | ⚠️ termina · las columnas se recorren (84 combinaciones alteradas) | ✅ 20 filas a cuarentena · 0 llegan a Oro |
| Fechas imposibles (`2026-13-45T99:00`) | 20 | ⚠️ termina · se cuentan como "valle, entre semana" | ✅ 20 a cuarentena · 0 |
| Viajes duplicados | 20 | ⚠️ termina · se cuentan dos veces | ✅ 20 a cuarentena · 0 |
| Duración negativa | 20 | ⚠️ termina · bajan la duración media | ✅ 20 a cuarentena · 0 |
| Retraso de 999 min | 20 | ⚠️ termina · disparan el retraso medio y el máximo | ✅ 20 a cuarentena · 0 |
| Ruta inexistente | 20 | ⚠️ termina · aparecen combinaciones de una ruta fantasma | ✅ 20 a cuarentena · 0 |
| Captura de paradas cortada (JSON truncado) | 161 | ❌ se cae (`JSONDecodeError`) | ✅ usa la captura válida anterior · 0 |

| Indicador | E2 | E3 | Cambio |
|---|---:|---:|---:|
| Caídas del pipeline (de 9 fallas) | 2 | **0** | −100 % |
| Registros defectuosos que llegan a Oro | 327 | **0** | −100 % |
| Archivos Oro idénticos entre dos corridas con los mismos datos | 0 de 2 | **2 de 2** | reproducible |
| Firmas de linaje recalculables desde Bronce | 0 % | **100 %** | verificable |
| Capturas de paradas perdidas por 502 (bitácora, 59 corridas) | 4 | con reintento y espejo | prueba simulada: se recupera en los 2 escenarios (502 pasajero y servidor caído) |

### 3.2 Calidad de los datos reales

Con los 121 días reales de Bronce (30,751 viajes y 161 paradas), la E3 rechaza **0 registros**. El simulador ya genera datos limpios, así que la validación funciona como contrato: si algún día llega una captura mala o el GPS real, no contamina Oro. Las 15 pruebas de `tests/test_pipeline_e3.py` y las 9 previas del repositorio pasan (24 en total).

---

## 4. Cómo reproducirlo

```bash
pip install geopandas shapely pyarrow pandas psutil pytest
python extractores/pipeline_e3.py --completo   # reconstruye Plata y Oro
python extractores/pipeline_e3.py              # corrida diaria (incremental)
python extractores/benchmark_e3.py             # ~10 min: escribe docs/E3/benchmark.{md,json}
python -m pytest tests -q
```

Los tiempos absolutos dependen del equipo. Estos se midieron en un AMD Ryzen (Family 23 Model 104), Windows 11, Python 3.12.10, pandas 2.3.3 y pyarrow 26.0.1. La comparación relativa es lo que importa, y por eso los dos pipelines se midieron en la misma máquina, con los mismos datos y en la misma sesión.
