# Auditoría Cruzada y Cierre de Hallazgos (Entregas E2 y E3)

**Sistema auditado:** FarmaControl Observatorio (auditoría independiente ejecutada con Codex QA Senior en modo `read-only` y validación de reglas contra el dominio del ERP).

## 1. Registro de hallazgos y acciones correctivas

| ID | Severidad | Hallazgo detectado | Evidencia | Acción correctiva aplicada | Estado |
|---|---|---|---|---|---|
| AUD-01 | **Crítico** | Nombre de una persona física (un médico) presente en etiqueta `name` de captura OSM Bronce y GeoJSON publicado | Revisión Codex sobre `data/bronce/farmacias_osm/2026-12-09.json:202` | Se agregó `sanitizar_nombre_sin_pii` en `extractores/farmacias_osm.py`, se depuraron todos los archivos OSM Bronce/dataset y se añadió aserción en `tests/test_trazabilidad_e2.py` | **Cerrado** |
| AUD-02 | **Crítico** | Riesgo de conservar un archivo Parquet obsoleto en Plata si un archivo Bronce previamente válido se vuelve inválido/vacío | Revisión Codex sobre `pipeline/e3_optimizado.py` | Se añadió limpieza explícita `parquet_dest.unlink(missing_ok=True)` cuando `table is None` + prueba unitaria de regresión | **Cerrado** |
| AUD-03 | **Mayor** | `sello_tdl.py` estimaba cobertura contando archivos de prueba y no verificaba hash real en reproducibilidad | Revisión Codex sobre `calidad/sello_tdl.py` | Se integró `pytest-cov` (`calidad/coverage.json`) para medir cobertura real de líneas y verificación real de `dataset/SHA256SUMS.txt` | **Cerrado** |
| AUD-04 | **Mayor** | `benchmark_e3.py` sobrescribía 3 fechas en escenario ampliado y reescribía el mismo día sin generar delta real en el manifiesto SHA-256 | Revisión Codex sobre `pipeline/benchmark_e3.py` | Corregido para generar ~140 días históricos distintos, inyectar un día nuevo real por repetición y usar lectura multiplataforma de RSS | **Cerrado** |
| AUD-05 | **Menor** | `pip-audit || true` en CI y flujo de captura sin resincronizar `dataset/` y `sello_tdl.py` | Revisión Codex sobre `.github/workflows/` | Se removió `|| true` de `pip-audit` y se encadenó `publicar_dataset.py` + `pytest --cov` + `sello_tdl.py` | **Cerrado** |

## 2. Resumen de cierre
- **Hallazgos críticos abiertos:** **0**
- **Hallazgos mayores abiertos:** **0**
- **Hallazgos menores abiertos:** **0**

## 3. Corrección de la segunda revisión (9 de diciembre)
La primera declaración de cierre era prematura. Se resolvieron los tres hallazgos restantes: se eliminó todo texto libre de nombres/operadores OSM (también sin títulos), se usaron las mismas entradas para E2/E3 y pico RSS real por plataforma, y se activó --strict con publicación conjunta de cobertura en captura automática. Se regeneraron todas las capas y hashes. Pruebas: 21 aprobadas, cobertura 67.44 %, Ruff y demo con Streamlit AppTest aprobados. La auditoría de vulnerabilidades de dependencias requiere acceso al servicio externo y no queda certificada por estas pruebas.
