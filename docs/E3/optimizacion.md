# Optimización Medida del Pipeline (E3)

**Antes:** `pipeline/e2_geoespacial.py` (relectura completa de 30 días en pandas)  
**Después:** `pipeline/e3_optimizado.py` (manifiesto SHA-256 incremental, PyArrow C++, particiones diarias Parquet, 9 reglas de calidad con cuarentena y linaje determinista).  
**Medición:** `python pipeline/benchmark_e3.py --repeticiones 5` → [benchmark.md](benchmark.md) · [benchmark.json](benchmark.json).

## 1. Cambios aplicados
1. **Manifiesto incremental (`data/plata/_manifiesto_erp.json`):** omite los días sin cambios y procesa únicamente particiones nuevas o modificadas.
2. **Validación por lote y particiones Parquet (`data/plata/erp_diario/`):** Arrow C++ + pool de memoria del sistema (`pa.system_memory_pool()`).
3. **9 reglas de calidad con cuarentena (`data/cuarentena/diario/`):** fecha válida, coincidencia de fecha con archivo, municipio conocido, grupo terapéutico válido, conteos no negativos, `dispensadas <= prescritas`, rangos operativos, `simulado == 1` y unicidad.
4. **Linaje determinista:** `lineage_hash_sha256_bronce_erp` depende solo del contenido de Bronce (archivos Oro bit a bit idénticos entre corridas).

## 2. Resultados verificados el 9 de diciembre de 2026

Cinco corridas aisladas, mismo día nuevo para E2 y E3, ventana analítica de 30 días.

| Indicador | E2 | E3 incremental | Cambio |
|---|---:|---:|---|
| Tiempo diario | 0.328 s | 0.266 s | 18.9 % menos |
| Pico Python diario | 1.78 MB | 1.46 MB | 18.0 % menos |
| Pico RSS diario | 126.39 MB | 120.01 MB | 5.0 % menos |
| Tiempo con archivo histórico ampliado | 0.297 s | 0.328 s | 10.4 % más lento |
| Caídas ante 9 fallas inyectadas | 2 | 0 | Solo para estos nueve casos |

E3 no gana en todos los escenarios. El histórico ampliado contiene aproximadamente 140 archivos, pero ambos algoritmos calculan una ventana de 30 días. El calentamiento del manifiesto E3 no se cuenta en la operación incremental. RSS incluye importaciones; tracemalloc mide asignaciones Python durante el pipeline. Resultados sujetos al equipo y carga del sistema. Evidencia completa en benchmark.md y benchmark.json.
