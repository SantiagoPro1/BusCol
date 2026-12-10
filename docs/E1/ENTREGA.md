# Entrega E1 · Datos de confianza y pronóstico — FarmaControl Observatorio

**Equipo:** Santiago García García · Joel Emiliano Salazar Figueroa
**Etiqueta:** `e1` · **Fecha de corte:** viernes 13 de noviembre de 2026 · **Tablero:** local con `presentar.bat`

## Resumen en tres líneas
1. **Datos confiables y sin intervención manual:** la limpieza integra la operación de farmacia, el INPC del INEGI y el clima de Open-Meteo. Valida 940 registros con Pandera y 6 reglas de negocio, y los rechazos van a cuarentena con su motivo. Oro queda en 235 filas (reducción de 75 %).
2. **Pronóstico elegido por su error y con supuestos verificados:** de cuatro modelos evaluados en los últimos 6 meses ocultos, ganó **SARIMA(2,1,2)(1,0,0,12)** con RMSE = 596.7 piezas y MAPE = 1.06 %. Su orden se eligió con una regla fijada de antemano: residuos sin autocorrelación ni cambios de varianza y, entre los que cumplen, el menor AIC.
3. **Sistema asegurado:** plan SQA con la estructura de IEEE 730, cinco requerimientos verificables, integración continua en cada push y fiabilidad medida con bitácoras reales.

## Ingeniería de Datos

| Criterio de la rúbrica | Evidencia | Nota del equipo |
|---|---|---|
| Valores faltantes (15) | [`pipeline/e1_limpieza.py`](../../pipeline/e1_limpieza.py) paso 1 · [`e1_limpieza_reporte.json`](../../data/oro/e1_limpieza_reporte.json) | Temperatura: los huecos de la API no dependen del valor medido, así que se tratan como MCAR y se imputan por interpolación temporal lineal. Precipitación: un día sin registro se toma como 0 mm, porque la API omite días sin lluvia; este supuesto puede subestimar la lluvia mensual. INPC del último mes: se arrastra el valor previo (ffill) mientras INEGI lo publica. En esta captura hubo 0 nulos de clima |
| Atípicos y ruido (15) | `e1_limpieza.py` paso 5 · columnas `atipico_*` en Plata | IQR marcó 0, z robusto marcó 0 e Isolation Forest marcó 29 picos multivariados (3 %). Se **marcan sin borrarse**, porque son picos estacionales reales y no errores |
| Normalización, discretización y reducción (15) | `e1_limpieza.py` pasos 6–8 | Min-max (0–1) para el tablero y z-score para modelos sensibles a la escala. Abasto discretizado en Crítico (< 88 %), Alerta (88–94 %) y Óptimo (> 94 %). Jerarquía grupo → macrocategoría del cuadro básico. Reducción de 940 a 235 filas (75 %), con pérdida del detalle por municipio en Oro |
| Integración de fuentes (20) | `e1_limpieza.py` pasos 2–3 | Llave común `periodo` (AAAA-MM). Se resolvieron tres conflictos: granularidad (clima diario agregado a mes con la media de temperatura y la suma de precipitación), formato (INPC de formato largo pivoteado a columnas por subíndice) y nombres (catálogo fijo de 4 municipios sin acentos). Duplicados periodo × municipio × grupo enviados a cuarentena |
| Puerta de calidad (25) | `puerta_calidad_pandera()` · [`e1_rechazos.csv`](../../data/cuarentena/e1_rechazos.csv) · [`tests/test_puerta_calidad_e1.py`](../../tests/test_puerta_calidad_e1.py) | Esquema, tipos, rangos, unicidad, `dispensadas ≤ prescritas`, `valor ≥ costo`, `simulado = 1` y columnas sin datos personales. Con la captura actual hubo 0 rechazos. Las pruebas inyectan filas inválidas y comprueban que lleguen a cuarentena con su motivo |
| Relatoría (10) | [`docs/relatoria-E1.md`](../relatoria-E1.md) | Seis preguntas, con fechas tomadas de los registros PSP |

## Análisis Estadístico

| Criterio de la rúbrica | Evidencia | Nota del equipo |
|---|---|---|
| Caracterización y descomposición (15) | [`01_series_tiempo_e1.ipynb`](../../laboratorio/01_series_tiempo_e1.ipynb) · [`e1_descomposicion.png`](../../laboratorio/resultados/e1_descomposicion.png) | Tendencia creciente y estacionalidad anual. Se eligió el modelo **multiplicativo** porque su residuo varía menos (CV 0.00945 contra 0.00955 del aditivo) |
| Estacionariedad y autocorrelación (15) | [`e1_series_tiempo.json`](../../laboratorio/resultados/e1_series_tiempo.json) | ADF en nivel p = 0.603 (no estacionaria). Con una diferencia, p < 0.001 (estacionaria), así que d = 1. ACF y PACF significativas en el rezago 2. Correlación cruzada con el INPC de mercancías: +0.35. Con la precipitación: −0.40 |
| Cuatro modelos (25) | [`01_series_tiempo_e1.ipynb`](../../laboratorio/01_series_tiempo_e1.ipynb) §5–6 · [`e1_aic_grid.json`](../../laboratorio/resultados/e1_aic_grid.json) | SES, Holt, Holt-Winters y SARIMA. d = 1 sale de ADF y s = 12 de la descomposición. p y q: rejilla p, q ∈ {0, 1, 2} ajustada solo con el entrenamiento. Se descartan los órdenes cuyos residuos fallan Ljung-Box, ARCH o F de varianza, y entre los 3 que pasan gana el de menor AIC: **(2,1,2)** con AIC 449.6. El de mejor AIC sin filtro, (2,1,0) con AIC 433, tiene autocorrelación en el rezago 12. El (1,1,1) que usábamos antes falla Ljung-Box (p = 0.013). Script: [`01b_seleccion_aic_e1.py`](../../laboratorio/01b_seleccion_aic_e1.py) |
| Selección por error (20) | Tabla en [`e1_series_tiempo.json`](../../laboratorio/resultados/e1_series_tiempo.json) | Prueba = últimos 6 meses. SES RMSE 3,384 · Holt 3,325 · Holt-Winters 688 · **SARIMA(2,1,2) 597** (MAPE 1.06 %). Ganó el de menor error, no el más complejo |
| Residuos y comunicación (15) | [`e1_pronostico.png`](../../laboratorio/resultados/e1_pronostico.png) · tablero, pestaña Pronóstico | Se excluyen los 15 residuos del periodo de arranque, que son enormes por la inicialización difusa y distorsionan las pruebas. Varianza estable (ARCH p = 0.14 y F entre mitades p = 0.44) y residuos normales (Shapiro p = 0.81). Ljung-Box p = 0.27 en el rezago 6 y p = 0.048 en el 12: este último está **en el límite** de α = 0.05 al reajustar con toda la serie (en entrenamiento, p = 0.23), y se informa así. El pronóstico se publica con banda de 95 % y una frase para el cliente en el [tablero público](https://santiagopro1.github.io/FarmaControl/#pronostico) |
| Relatoría (10) | [`docs/relatoria-E1.md`](../relatoria-E1.md) | — |

## Calidad en los Sistemas de Información

| Criterio de la rúbrica | Evidencia | Nota del equipo |
|---|---|---|
| Fiabilidad y disponibilidad (25) | [`plan_sqa_ieee730.md` §4](../../calidad/plan_sqa_ieee730.md) | Con 67 corridas reales del extractor de Overpass en 23 días: éxito 92.5 %, MTBF 96.2 h, MTTR 12.5 h y **A = 88.5 %**, por debajo de la meta de 95 %. Por eso se agregaron espejo y reintentos |
| Seguridad (15) | Plan SQA §5 · [`ci.yml`](../../.github/workflows/ci.yml) | Sin credenciales en el repositorio. `pip-audit` corre en CI (sin `|| true`). Escaneo de secretos en `sello_tdl.py`. Hashes SHA-256 como respaldo verificable de Bronce |
| Requerimientos (10) | Plan SQA §3 | REQ-01 a REQ-05, cada uno con su método de comprobación |
| Plan SQA (25) | [`calidad/plan_sqa_ieee730.md`](../../calidad/plan_sqa_ieee730.md) | Estructura IEEE 730 adaptada: propósito, roles con revisor independiente, métricas, pruebas, reporte de problemas, herramientas, control de versiones y riesgos |
| Integración continua (15) | [`.github/workflows/ci.yml`](../../.github/workflows/ci.yml) | En cada push corren `ruff`, `pip-audit`, `pytest` con cobertura y la verificación del sello |
| Relatoría (10) | [`docs/relatoria-E1.md`](../relatoria-E1.md) | — |

## Relatoría de etapa
[`docs/relatoria-E1.md`](../relatoria-E1.md)

## Issues de la entrega anterior
Todavía no hay issues: el repositorio aún no tiene remoto en GitHub. Cuando se publique, los issues de los docentes se cerrarán con el commit que los atienda.
