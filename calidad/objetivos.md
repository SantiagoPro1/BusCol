# Objetivos de Calidad (PSP) — FarmaControl Observatorio

| # | Objetivo | Métrica | Meta | Fuente de medición |
|---|---|---|---|---|
| 1 | **Disponibilidad de captura** | % de ejecuciones `ok` en bitácora | ≥ 95 % | `data/bronce/bitacora.csv` |
| 2 | **Completitud de Capa Oro** | % de celdas sin nulos críticos en `serie_mensual_oro.csv` | ≥ 95 % | `calidad/sello_tdl.py` (ISO/IEC 25012) |
| 3 | **Detección temprana de defectos** | % de defectos eliminados antes de fase Pruebas | ≥ 70 % (≤ 30 % en pruebas) | `calidad/defectos-*.csv` |
