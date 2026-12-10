# Entrega E3 · Mapa multivariado y sello — FarmaControl Observatorio

**Equipo:** Santiago García García · Joel Emiliano Salazar Figueroa
**Etiqueta:** `e3` · **Fecha de corte:** lunes 30 de noviembre de 2026 · **Tablero:** local con `presentar.bat`

## Resumen en tres líneas
1. **Mapa de perfiles:** dos componentes principales resumen el **73.6 %** de la variación (6 variables, 940 observaciones). CP1 es "volumen y valor de dispensación" y CP2 es "presión de desabasto y demora". El MANOVA confirma que los grupos terapéuticos y los municipios forman perfiles distintos (Pillai = 2.46 y 1.81, p < 0.001).
2. **Captura optimizada y medida:** el procesamiento incremental con manifiesto SHA-256 y PyArrow redujo el tiempo diario **18.9 %** y la memoria de Python **18.0 %**. Las caídas ante 9 fallas inyectadas bajaron de 2 a 0. Con el histórico ampliado fue 10.4 % más lento, y también se reporta.
3. **Ciclo de calidad cerrado:** 5 hallazgos de auditoría con acción y evidencia (0 críticos abiertos), autoevaluación MoProSoft y CMMI, retrospectiva PSP con 7 defectos y dataset publicado con datasheet y hashes.

## Análisis Estadístico

| Criterio de la rúbrica | Evidencia | Nota del equipo |
|---|---|---|
| Matriz y normalidad multivariada (15) | [`03_multivariado_e3.ipynb`](../../laboratorio/03_multivariado_e3.ipynb) · [`e3_multivariado.json`](../../laboratorio/resultados/e3_multivariado.json) · [`e3_qq_mahalanobis.png`](../../laboratorio/resultados/e3_qq_mahalanobis.png) | 6 variables (se piden 5), con matrices de covarianzas y de correlaciones. Henze-Zirkler HZ = 8.19 (p < 0.001): **no hay normalidad multivariada**. Lo confirma la Q-Q de distancias de Mahalanobis |
| Componentes principales (35) | [`e3_pca_biplot.png`](../../laboratorio/resultados/e3_pca_biplot.png) · [`e3_perfiles_pca.csv`](../../laboratorio/resultados/e3_perfiles_pca.csv) | PCA sobre variables estandarizadas, porque el costo está en millones y el abasto en porcentaje. Varianza explicada: 52.9 %, 20.7 %, 16.2 % y 9.2 %. **CP1 "Volumen y valor"**: vales 0.56, costo 0.52, recetas 0.40 y abasto −0.39. **CP2 "Presión de desabasto y demora"**: recetas 0.55, abasto 0.52, tiempo de atención −0.53 e INPC 0.29 |
| MANOVA (25) | `e3_multivariado.json` → `manova` | 4 respuestas (recetas, abasto, tiempo y vales) ~ grupo + municipio. Grupo: Wilks Λ = 0.0012, Pillai = 2.46. Municipio: Wilks Λ = 0.0196, Pillai = 1.81 (todos p < 0.001). Supuestos: la normalidad falla (Henze-Zirkler) y la M de Box rechaza la homogeneidad de covarianzas (grupo χ² = 2,373 con gl 40; municipio χ² = 474 con gl 30; p < 0.001). Como el diseño está **balanceado** (188 observaciones por grupo y 235 por municipio), se interpreta **Pillai**, el estadístico más robusto ante ambas violaciones en diseños balanceados. Cuatro ANOVA separados inflarían el error tipo I y no verían que vales y abasto se mueven juntos (r = −0.70) |
| Mapa en el tablero (15) | [`tablero/app.py`](../../tablero/app.py), pestaña 3 "Mapa multivariado" | Biplot CP1 × CP2 y tabla de perfiles promedio por municipio y grupo, con una lectura para el cliente: cuanto más a la derecha está un perfil, más dinero mueve y más vales genera |
| Relatoría (10) | [`docs/relatoria-E3.md`](../relatoria-E3.md) | — |

## Calidad en los Sistemas de Información

| Criterio de la rúbrica | Evidencia | Nota del equipo |
|---|---|---|
| Cierre de auditoría (30) | [`calidad/auditoria_cruzada.md`](../../calidad/auditoria_cruzada.md) | AUD-01 a AUD-05 (2 críticos, 2 mayores y 1 menor), cada uno con su acción correctiva y su prueba de regresión. Se reabrió y cerró una segunda revisión el 9-dic |
| Modelos de proceso (25) | [`calidad/modelos_psp_tendencias.md` §1–2](../../calidad/modelos_psp_tendencias.md) | MoProSoft nivel 2 en Operación y CMMI nivel 2 en PP, PMC y CM. Brecha concreta: no hay revisiones formales registradas para cada entrega. Incluye una tabla comparativa de ISO 9001, MoProSoft, SPICE, CMMI y PSP/TSP |
| Retrospectiva PSP (25) | `modelos_psp_tendencias.md` §3 · [`calidad/defectos-*.csv`](../../calidad/) · [`calidad/tiempo-*.csv`](../../calidad/) | 7 defectos: 5 eliminados en revisión (71.4 %, meta ≥ 70 %) y 2 en pruebas. Tiempo registrado: Santiago 10 h 25 min, Joel 9 h 45 min |
| Tendencias (10) | `modelos_psp_tendencias.md` §4 | DataOps y observabilidad de datos aplicadas: frescura en la bitácora, contratos de esquema con cuarentena y linaje con SHA-256 |
| Relatoría (10) | [`docs/relatoria-E3.md`](../relatoria-E3.md) | — |

## Ingeniería de Datos

| Criterio de la rúbrica | Evidencia | Nota del equipo |
|---|---|---|
| Optimización medida (50) | [`pipeline/e3_optimizado.py`](../../pipeline/e3_optimizado.py) · [`optimizacion.md`](optimizacion.md) · [`benchmark.md`](benchmark.md) | Mediana de 5 corridas aisladas con las mismas entradas antes y después: tiempo −18.9 %, `tracemalloc` −18.0 %, RSS −5.0 % y caídas 2 → 0 ante 9 fallas inyectadas. Se reporta también el caso en que empeora (+10.4 % con el histórico ampliado) |
| Dataset publicado (40) | [`dataset/`](../../dataset/) · [`datasheet.md`](datasheet.md) · [`SHA256SUMS.txt`](../../dataset/SHA256SUMS.txt) | Frictionless Data Package con licencias ODbL 1.0 y CC BY 4.0, diccionario de datos y ficha técnica (motivación, composición, captura, preprocesamiento y usos recomendados y no recomendados) |
| Relatoría (10) | [`docs/relatoria-E3.md`](../relatoria-E3.md) | — |

## Solicitud del Sello TDL

| Criterio | Umbral | Valor | Estado |
|---|---|---|---|
| Disponibilidad de la captura | 95 % en los últimos 14 días | 100 % (4 de 4 corridas, 1 día) | **Condicionado:** falta acumular 14 días de bitácora propia |
| Completitud de Oro (ISO/IEC 25012) | 95 % | 100 % | Cumple |
| Cobertura de pruebas | 60 % | 67.44 % (21 pruebas) | Cumple |
| Secretos expuestos | 0 | 0 | Cumple |
| Hallazgos críticos abiertos | 0 | 0 | Cumple |
| Reproducibilidad | Mismos resultados en un clon | Hashes del dataset verificados | Cumple localmente, falta un clon de un tercero |

Evidencia automática: [`calidad/sello_tdl_evidencia.json`](../../calidad/sello_tdl_evidencia.json), generada por `python calidad/sello_tdl.py --strict`.

## Issues de la entrega anterior
Todavía no hay issues: el repositorio aún no tiene remoto en GitHub.
