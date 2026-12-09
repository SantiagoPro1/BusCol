# Benchmark reproducible E2 vs E3

Mediana de **5 corridas** en subprocesos aislados (incluyendo tiempo, pico RSS absoluto/delta y `tracemalloc` por corrida).

## 1. Rendimiento medido
Ambos algoritmos reciben el mismo día nuevo antes de cada medición. La ventana analítica es de 30 días en ambos escenarios; el ampliado almacena aproximadamente 140 archivos históricos, no procesa todos en cada corrida. El calentamiento del manifiesto E3 queda fuera de la medición incremental. RSS es el máximo del proceso (incluye importaciones); tracemalloc cubre asignaciones Python del pipeline.

| Escenario | Tiempo (s) | RSS pico (MB) | RSS delta (MB) | `tracemalloc` pico (MB) |
|---|---:|---:|---:|---:|
| Diario actual · E2 (relee 30 días) | 0.328 | 126.39 | 107.58 | 1.78 |
| Diario actual · E3 incremental | 0.266 | 120.01 | 101.09 | 1.46 |
| Volumen ampliado · E2 | 0.297 | 126.23 | 107.29 | 1.79 |
| Volumen ampliado · E3 incremental | 0.328 | 121.0 | 102.07 | 1.66 |

## 2. Resiliencia ante 9 fallas inyectadas

| Falla inyectada | Resultado E2 | Resultado E3 | Registros aislados en cuarentena |
|---|---|---|---:|
| Archivo diario vacío (0 bytes) | caida (EmptyDataError) | ok | 1 |
| Falta columna piezas_dispensadas | ok | ok | 1 |
| Filas con campo extra desalineado | ok | ok | 1 |
| Fecha imposible 2026-13-45 | ok | ok | 1 |
| Registros duplicados en día | ok | ok | 1 |
| Conteo negativo (-5 piezas) | ok | ok | 1 |
| Dispensadas > prescritas | ok | ok | 1 |
| Tiempo de atención fuera de rango (9999 s) | ok | ok | 1 |
| JSON OSM truncado (respaldo previo) | caida (JSONDecodeError) | ok | 0 |
