# Entrega E2 · Experimento y auditoría — FarmaControl Observatorio

**Equipo:** Santiago García García · Joel Emiliano Salazar Figueroa
**Etiqueta:** `e2` · **Fecha de corte:** lunes 23 de noviembre de 2026 · **Tablero:** local con `presentar.bat`

## Resumen en tres líneas
1. **Fuente especializada geoespacial:** 156 farmacias, clínicas y hospitales de OpenStreetMap en los 4 municipios, proyectados a EPSG:6369 y cruzados con un radio de 1 km. Tecomán tiene **1 sola farmacia** mapeada contra 28 en Manzanillo. Hay mapa interactivo en el tablero.
2. **Experimento factorial 2³ con 24 corridas aleatorizadas:** la combinación **4 hilos + PyArrow + CSV** bajó el tiempo de 149.5 ms a 59.1 ms (**−60.5 %**). Una corrida de confirmación midió 66.0 ms. Los supuestos del ANOVA se cumplen (Shapiro p = 0.21, Levene p = 0.79).
3. **Producto y datos evaluados con normas:** ISO/IEC 25010 (8 características con su métrica), ISO/IEC 25012 sobre la capa Oro y auditoría cruzada con hallazgos clasificados por severidad.

## Ingeniería de Datos

| Criterio de la rúbrica | Evidencia | Nota del equipo |
|---|---|---|
| Fuente especializada (45) | [`pipeline/e2_geoespacial.py`](../../pipeline/e2_geoespacial.py) · [`mapa_farmacias_colima.html`](mapa_farmacias_colima.html) · [`cobertura_farmacias_colima.csv`](../../data/oro/cobertura_farmacias_colima.csv) | Overpass → GeoPandas. Se reproyecta de EPSG:4326 a EPSG:6369 (UTM 13N) para que el buffer de 1 km esté en metros. Lista blanca de campos: sin teléfonos, correos ni nombres. Integrado a Oro y visible en el tablero |
| Declaración de ética y legalidad (30) | [`docs/etica-datos.md`](../etica-datos.md) | Para cada fuente: base legal (LFPDPPP y LGPDPPSO), licencia (ODbL, CC BY 4.0, datos abiertos INEGI), riesgos de privacidad y sesgos (cobertura voluntaria de OSM, INPC agregado, operación simulada) |
| Linaje de datos (15) | Columnas `lineage_archivo_bronce_osm` y `lineage_hash_sha256_osm` en Oro · [`tests/test_trazabilidad_e2.py`](../../tests/test_trazabilidad_e2.py) | Cada fila de Oro apunta al archivo de Bronce y a su hash SHA-256, que se puede recalcular |
| Relatoría (10) | [`docs/relatoria-E2.md`](../relatoria-E2.md) | — |

## Análisis Estadístico

| Criterio de la rúbrica | Evidencia | Nota del equipo |
|---|---|---|
| Diseño y principios (25) | [`02_experimento_factorial_e2.ipynb`](../../laboratorio/02_experimento_factorial_e2.ipynb) · [`e2_experimento_2k3.csv`](../../laboratorio/resultados/e2_experimento_2k3.csv) | Ruta ingeniería sobre una copia local de los últimos 60 días de Bronce, sin tocar sitios ajenos. Factores: hilos (1/4), motor (pandas/PyArrow) y formato (CSV/Parquet). 3 réplicas y orden aleatorizado con semilla 2026. **No se bloqueó**: todas las corridas fueron en la misma máquina y sesión, y la carga del sistema se controló con la aleatorización |
| Dos factores con interacción (20) | [`02_experimento_factorial_e2.ipynb`](../../laboratorio/02_experimento_factorial_e2.ipynb) §6 · [`e2_experimento_3x3.csv`](../../laboratorio/resultados/e2_experimento_3x3.csv) · [`e2_3x3_supuestos.json`](../../laboratorio/resultados/e2_3x3_supuestos.json) | Ventana de días (15/30/60) × compresión (none/snappy/zstd), con 3 réplicas aleatorizadas (27 corridas y datos crudos guardados). Supuestos: Levene p = 0.42 (cumple) y Shapiro p = 0.005 (no cumple, ni en escala log). Por la puerta 3, la conclusión se toma de un método sin normalidad: **ANOVA sobre rangos** (ventana p < 0.001, compresión p = 0.33, interacción p = 0.08) y **Kruskal-Wallis** (ventana p < 0.001, compresión p = 0.89). La ventana manda. La compresión se elige por espacio en disco |
| Completo vs. fraccionado (20) | `e2_experimento.json`, sección `completo_vs_fraccionado_2_4` | Matriz 2⁴ (16 corridas) y 2⁴⁻¹ (8 corridas) con generador D = ABC, I = ABCD, resolución IV. Los efectos principales quedan limpios. AB = CD, AC = BD y AD = BC quedan confundidos. Ahorro: 50 % |
| Análisis y confirmación (25) | [`e2_experimento_interaccion.png`](../../laboratorio/resultados/e2_experimento_interaccion.png) | ANOVA de efectos fijos: los 3 efectos principales y las 4 interacciones son significativos (α = 0.05). La interacción motor × formato (p = 0.0002) indica que PyArrow gana más con CSV. Confirmación del óptimo: 71.0, 62.9 y 63.9 ms (media 66.0 ms) |
| Relatoría (10) | [`docs/relatoria-E2.md`](../relatoria-E2.md) | — |

## Calidad en los Sistemas de Información

| Criterio de la rúbrica | Evidencia | Nota del equipo |
|---|---|---|
| Evaluación ISO/IEC 25010 (30) | [`calidad/evaluacion_iso_25010_25012.md` §2](../../calidad/evaluacion_iso_25010_25012.md) | Cada una de las 8 características con su métrica y el valor medido. El experimento es la evidencia de eficiencia y la bitácora la de fiabilidad |
| Evaluación ISO/IEC 25012 (25) | Mismo documento, §3 | Exactitud, completitud, consistencia, credibilidad, actualidad, trazabilidad y portabilidad, medidas sobre las tablas de Oro |
| Antecedentes normativos (10) | Mismo documento, §1 | ISO/IEC 9126 → SQuaRE (25010 y 25012). ISO 9001 y su enfoque a procesos (PHVA) |
| Auditoría cruzada (25) | [`calidad/auditoria_cruzada.md`](../../calidad/auditoria_cruzada.md) | Hallazgos con ID, severidad (crítico, mayor o menor), evidencia con ruta y línea, y recomendación |
| Relatoría (10) | [`docs/relatoria-E2.md`](../relatoria-E2.md) | — |

## Relatoría de etapa
[`docs/relatoria-E2.md`](../relatoria-E2.md)

## Issues de la entrega anterior
Todavía no hay issues: el repositorio aún no tiene remoto en GitHub.
