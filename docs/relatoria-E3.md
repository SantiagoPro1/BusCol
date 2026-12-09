# Relatoría E3 · FarmaControl Observatorio
**Equipo:** Santiago García García · Joel Emiliano Salazar Figueroa · **Periodo:** 23 al 30 de noviembre de 2026

## 1. Qué nos propusimos
- Encontrar perfiles de grupos terapéuticos y municipios con PCA y comprobarlos con MANOVA.
- Optimizar la captura y medir la mejora antes y después con las mismas entradas.
- Cerrar la auditoría sin hallazgos críticos abiertos y presentar la evidencia del Sello TDL.

## 2. Qué hicimos

| Fecha | Quién | Qué | Tiempo neto (PSP) |
|---|---|---|---:|
| 26-nov | Santiago | Pipeline incremental con manifiesto SHA-256, PyArrow y 9 reglas con cuarentena. Benchmark de 5 corridas y pruebas `pytest` (`pipeline/e3_optimizado.py`, `pipeline/benchmark_e3.py`) | 2 h 20 min |
| 26-nov | Santiago | Defecto S-3: el benchmark tomaba `tracemalloc` de una sola corrida | 20 min |
| 27-nov | Joel | Henze-Zirkler, Q-Q de Mahalanobis, PCA, MANOVA y datasheet (`laboratorio/03_multivariado_e3.py`) | 2 h 35 min |
| 27-nov | Joel | Defecto J-3: la prueba de 36 periodos contaba archivos diarios en lugar de meses por grupo | 15 min |
| 29-nov | Ambos | Cierre de la auditoría (AUD-01 a AUD-05) y verificador `calidad/sello_tdl.py` | sin registro PSP |

## 3. Qué decidimos y por qué
1. **Estandarizar antes del PCA.** Sin estandarizar, el costo en pesos (varianza ≈ 10¹⁰) se habría quedado con todo el primer componente.
2. **Interpretar la traza de Pillai.** Henze-Zirkler rechazó la normalidad multivariada (p < 0.001), y Pillai es el estadístico del MANOVA más robusto ante esa violación. *Descartado:* reportar solo Wilks.
3. **Reportar también donde E3 pierde.** Con el histórico ampliado, el pipeline incremental fue 10.4 % más lento. Lo dejamos en el benchmark en lugar de mostrar solo el escenario favorable.

## 4. Qué salió mal y cómo lo corregimos

| Defecto | Fase introducido → eliminado | Corrección |
|---|---|---|
| S-3 · Memoria medida en una sola corrida | código → pruebas | Mediana de 5 corridas en subprocesos aislados |
| J-3 · La prueba de 36 periodos contaba archivos | código → pruebas | Ahora cuenta meses por grupo terapéutico (`tests/test_trazabilidad_e2.py`) |
| AUD-02 · Un Parquet viejo quedaba en Plata si su Bronce se volvía inválido (crítico) | código → auditoría | El pipeline borra el destino cuando la tabla queda vacía, con su prueba de regresión |

## 5. Qué aprendimos
### Ingeniería de Datos
Procesar solo lo que cambió (manifiesto SHA-256) ahorra tiempo en la corrida diaria, pero el manifiesto también cuesta. Una optimización se mide en varios escenarios, no en el que más conviene.
### Análisis Estadístico
Vales y costo están muy correlacionados (r = 0.92), y abasto y vales se mueven en sentido contrario (r = −0.70). Por eso el MANOVA ve diferencias que cuatro ANOVA separados repartirían y contarían de más.
### Calidad en los Sistemas de Información
Una auditoría independiente encontró un dato personal que nuestras pruebas no detectaban: un nombre dentro del campo `name`. Las pruebas solo verifican lo que alguien pensó en verificar.

## 6. Evidencias
- [`docs/E3/benchmark.md`](E3/benchmark.md) · [`docs/E3/optimizacion.md`](E3/optimizacion.md) · [`dataset/`](../dataset/) · [`docs/E3/datasheet.md`](E3/datasheet.md)
- [`laboratorio/resultados/e3_multivariado.json`](../laboratorio/resultados/e3_multivariado.json) · [`e3_pca_biplot.png`](../laboratorio/resultados/e3_pca_biplot.png) · [`e3_qq_mahalanobis.png`](../laboratorio/resultados/e3_qq_mahalanobis.png)
- [`calidad/auditoria_cruzada.md`](../calidad/auditoria_cruzada.md) · [`calidad/modelos_psp_tendencias.md`](../calidad/modelos_psp_tendencias.md) · [`calidad/sello_tdl_evidencia.json`](../calidad/sello_tdl_evidencia.json)

## Uso de IA generativa
Usamos Codex como auditor de solo lectura (de ahí salieron AUD-01 a AUD-05) y asistentes de código para el benchmark y la redacción. Las cifras salen de los scripts y se pueden regenerar.
