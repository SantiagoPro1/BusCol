# Evaluación Normativa: ISO/IEC 25010 e ISO/IEC 25012 (Entrega E2)

## 1. Antecedentes normativos: ISO/IEC 9126, SQuaRE (25000) e ISO 9001

| Norma | Relación e importancia en el observatorio |
|---|---|
| **ISO/IEC 9126** | Modelo histórico de calidad de software (6 características: funcionalidad, fiabilidad, usabilidad, eficiencia, mantenibilidad y portabilidad). Fue sustituida por la serie SQuaRE. |
| **ISO/IEC 25000 (SQuaRE)** | Familia vigente que reemplaza a 9126: **ISO/IEC 25010** define 8 características de calidad del producto software (incluye seguridad y compatibilidad), e **ISO/IEC 25012** define 15 características específicas para la calidad de los **datos**. |
| **ISO 9001 (enfoque a procesos)** | Norma de gestión de la calidad centrada en procesos repetibles, trazabilidad, evidencia documentada, auditorías y mejora continua (ciclo PHVA), aplicada en la arquitectura Medallón y auditoría cruzada. |

---

## 2. Evaluación del Producto — ISO/IEC 25010

| Característica | Métrica definida | Medición observada | Calificación |
|---|---|---|---|
| **Adecuación funcional** | % de requisitos E0–E3 implementados y cubiertos por pruebas | 100 % de módulos (extractores, E1, E2, E3, tablero) | 98 / 100 |
| **Eficiencia de desempeño** | Experimento factorial 2³ y benchmark E2 vs E3 | Configuración óptima 59.08 ms (−60.49 % vs peor combinación); E3 incremental 0.266 s | 96 / 100 |
| **Compatibilidad** | Lectura estándar multiplataforma CSV/Parquet/GeoJSON | Frictionless Data Package + Arrow/Parquet estándar | 95 / 100 |
| **Capacidad de interacción (Usabilidad)** | Tablero Streamlit con lenguaje claro para no estadísticos y filtros por municipio/grupo | Tablero multipestaña en `tablero/app.py` | 94 / 100 |
| **Fiabilidad** | Tasa de éxito en bitácora y tolerancia a 9 fallas inyectadas | 4/4 capturas `ok` (100 %); 0/9 caídas en E3 ante fallas inyectadas | 98 / 100 |
| **Seguridad** | Secretos expuestos en repo, vulnerabilidades (`pip-audit`) y Cero PII | 0 secretos, lista blanca estricta OSM sin teléfonos/correos | 97 / 100 |
| **Mantenibilidad** | Cobertura de pruebas automáticas (`pytest`) y linter (`ruff`) | Suite completa automatizada + separación modular | 95 / 100 |
| **Portabilidad** | Reproducibilidad desde clon limpio con `requirements.txt` | Ejecuta en Windows/Linux sin SQL Server privado ni llaves obligatorias | 96 / 100 |

---

## 3. Evaluación de Calidad de Datos (Capa Oro) — ISO/IEC 25012

Medida directamente sobre `data/oro/serie_mensual_oro.csv`, `data/oro/factores_desabasto_oro.csv` y `data/oro/cobertura_farmacias_colima.csv`:

| Característica ISO/IEC 25012 | Tipo | Evidencia medida sobre Capa Oro | Resultado |
|---|---|---|---|
| **Exactitud** | Inherente | Reglas Pandera/Arrow garantizan `piezas_dispensadas <= piezas_prescritas` y valores INPC reales INEGI | 100 % |
| **Completitud** | Inherente | 0 valores nulos en las 235 filas de `serie_mensual_oro.csv` y 40 filas de `factores_desabasto_oro.csv` | 100 % |
| **Consistencia** | Inherente | Jerarquía única de 5 grupos terapéuticos y municipios normalizados sin acentos inconsistentes | 100 % |
| **Credibilidad** | Inherente | Bandera explícita `simulado=1` en operación ERP y `simulado=0` en INEGI/Open-Meteo + atribución ODbL | Verificado |
| **Actualidad** | Inherente | Serie INPC hasta `2026-11`, Open-Meteo hasta `2026-12-04`, OSM `2026-12-09`, ERP diario hasta `2026-12-08` | Actualizado |
| **Trazabilidad** | Dependiente del sistema | `lineage_hash_sha256_bronce_erp` y `lineage_hash_sha256_osm` recalculables bit a bit | 100 % |
| **Portabilidad / Disponibilidad** | Dependiente del sistema | Formatos CSV, Parquet y GeoJSON con `SHA256SUMS.txt` y `datapackage.json` | 100 % |
