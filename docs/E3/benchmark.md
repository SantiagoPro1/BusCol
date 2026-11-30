# Benchmark E2 vs E3 (generado por `extractores/benchmark_e3.py`)

Equipo: AMD64 Family 23 Model 104 Stepping 1, AuthenticAMD · Python 3.12.10 · Windows 11 · 7 repeticiones por escenario, se reporta la mediana · 2026-11-29

Datos: 121 días de Bronce, 30,751 viajes.

## Rendimiento

| Escenario | Tiempo de procesamiento | Pico RSS | Pico tracemalloc | Proceso completo¹ |
|---|---:|---:|---:|---:|
| E2 · últimos 30 días | 0.344 s | 7.3 MB | 4.4 MB | 2.63 s |
| E3 · últimos 30 días, en frío (sin manifiesto) | 1.027 s | 11.8 MB | 3.0 MB | 3.36 s |
| E2 · llega un día nuevo (relee 30 días) | 0.363 s | 7.2 MB | 4.6 MB | 2.67 s |
| E3 · llega un día nuevo (incremental) | 0.342 s | 8.8 MB | 1.3 MB | 2.60 s |
| E3 · historia completa en frío (121 días) | 2.335 s | 15.0 MB | 3.5 MB | 4.62 s |
| ×10 camiones · E2 · llega un día nuevo (72,729 viajes en 30 días) | 0.761 s | 30.4 MB | 28.5 MB | 3.04 s |
| ×10 camiones · E3 · llega un día nuevo (incremental) | 0.388 s | 18.0 MB | 9.9 MB | 2.64 s |
| ×10 camiones · E3 · 30 días en frío | 2.183 s | 67.6 MB | 28.7 MB | 4.48 s |

Misma carga (30 días): tiempo +198 %, RSS +61 %, tracemalloc −32 %.  
Operación diaria: tiempo −6 %, RSS +21 %, tracemalloc −71 %.  
Con 10× camiones, operación diaria: tiempo −49 %, RSS −41 %, tracemalloc −65 %; en frío: tiempo +187 %, RSS +123 %.

¹ Incluye arrancar Python, importar e inicializar librerías (~2.5 s, igual en ambos).

## Fallas inyectadas

| Falla | Registros afectados | E2 | E3 |
|---|---:|---|---|
| `archivo_vacio` | 207 | ❌ se cae (`EmptyDataError`) | ✅ termina · 1 archivo rechazado · 0 llegan a Oro |
| `columna_faltante` | 207 | ⚠️ termina; 207 registros malos llegan a Oro (15 combinaciones alteradas) | ✅ termina · 1 archivo rechazado · 0 llegan a Oro |
| `fila_mal_formada` | 20 | ⚠️ termina; 20 registros malos llegan a Oro (84 combinaciones alteradas) | ✅ termina · 20 filas a cuarentena · 0 llegan a Oro |
| `fechas_invalidas` | 20 | ⚠️ termina; 20 registros malos llegan a Oro (2 combinaciones alteradas) | ✅ termina · 20 filas a cuarentena · 0 llegan a Oro |
| `viajes_duplicados` | 20 | ⚠️ termina; 20 registros malos llegan a Oro (2 combinaciones alteradas) | ✅ termina · 20 filas a cuarentena · 0 llegan a Oro |
| `duracion_negativa` | 20 | ⚠️ termina; 20 registros malos llegan a Oro (2 combinaciones alteradas) | ✅ termina · 20 filas a cuarentena · 0 llegan a Oro |
| `retraso_absurdo` | 20 | ⚠️ termina; 20 registros malos llegan a Oro (2 combinaciones alteradas) | ✅ termina · 20 filas a cuarentena · 0 llegan a Oro |
| `ruta_desconocida` | 20 | ⚠️ termina; 20 registros malos llegan a Oro (4 combinaciones alteradas) | ✅ termina · 20 filas a cuarentena · 0 llegan a Oro |
| `captura_paradas_corrupta` | 161 | ❌ se cae (`JSONDecodeError`) | ✅ termina · usa la captura válida anterior · 0 llegan a Oro |

Caídas del pipeline: E2 2 de 9 · E3 0 de 9.  
Registros defectuosos que llegan a Oro (en las fallas donde el pipeline termina): E2 327 · E3 0.

## Reproducibilidad

Dos ejecuciones seguidas con los mismos datos: archivos Oro idénticos E2 0/2 · E3 2/2.
