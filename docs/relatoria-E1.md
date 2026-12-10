# Relatoría E1 · FarmaControl Observatorio
**Equipo:** Santiago García García · Joel Emiliano Salazar Figueroa · **Periodo:** 9 al 13 de noviembre de 2026

## 1. Qué nos propusimos
- Que los datos viajen de Bronce a Oro sin intervención manual y que la puerta de calidad mande a cuarentena, con su motivo, todo registro inválido.
- Pronosticar las piezas dispensadas de los próximos 6 meses con el modelo de menor RMSE en los últimos 6 meses ocultos.
- Medir la disponibilidad de la captura contra la meta de ≥ 95 % y escribir el plan SQA.

## 2. Qué hicimos

| Fecha | Quién | Qué | Tiempo neto (PSP) |
|---|---|---|---:|
| 10-nov | Santiago | Extractor INPC del INEGI, integración INPC + clima + simulador y puerta Pandera con cuarentena (`pipeline/e1_limpieza.py`) | 2 h 15 min |
| 10-nov | Santiago | Defecto S-1: Overpass devolvió HTTP 502 sin reintentos. Se agregaron reintentos y espejo | 15 min |
| 11-nov | Joel | Descomposición, ADF, ACF/PACF, cuatro modelos y Ljung-Box (`laboratorio/01_series_tiempo_e1.py`) | 1 h 50 min |
| 11-nov | Joel | Defecto J-1: la documentación no separaba los subíndices reales del INPC de la operación simulada | 10 min |
| 12–13-nov | Ambos | Requerimientos verificables, plan SQA IEEE 730 y flujo de CI. Revisión cruzada con lista de comprobación | — |

## 3. Qué decidimos y por qué
1. **Cuarentena en lugar de `dropna()`.** Borrar filas en silencio esconde errores de captura. Con cuarentena cada rechazo queda con su motivo y se puede auditar. *Descartado:* limpiar en el notebook, porque no se puede reproducir ni probar.
2. **Marcar atípicos en lugar de eliminarlos.** Isolation Forest marcó 29 picos que coinciden con meses de alta demanda estacional. Son señal, no error. *Descartado:* recortar por IQR, que además no marcaba ninguno.
3. **SARIMA(2,1,2)(1,0,0,12) como modelo publicado, elegido con una regla fijada de antemano.** Primero publicamos (1,1,1) porque tenía el menor RMSE (470). Al revisar los residuos sin el periodo de arranque, (1,1,1) falló Ljung-Box (p = 0.013), así que según la puerta 3 no podía publicarse. La regla final: de los órdenes cuyos residuos de entrenamiento pasan Ljung-Box, ARCH y F de varianza, gana el de menor AIC. Resultó (2,1,2), con RMSE 597, que sigue siendo mejor que Holt-Winters (688). *Descartado:* elegir el orden viendo el error en prueba, porque eso es ajustarse a los datos de evaluación.

## 4. Qué salió mal y cómo lo corregimos

| Defecto | Fase introducido → eliminado | Corrección |
|---|---|---|
| S-1 · Overpass HTTP 502 sin reintentos | código → revisión | Reintentos con espera exponencial, servidor espejo y respaldo en Bronce |
| J-1 · Datos reales y simulados mezclados en la documentación | diseño → revisión | Bandera `simulado` en cada tabla y aviso en el datasheet y el tablero |

La bitácora heredada de BusCol dio una disponibilidad de **88.5 %**, debajo de la meta. Fue el hallazgo más caro de la etapa y motivó la corrección S-1 (ver plan SQA §4).

## 5. Qué aprendimos
### Ingeniería de Datos
Una puerta de calidad es código que se prueba. `tests/test_puerta_calidad_e1.py` inyecta filas con `dispensadas > prescritas` y comprueba que lleguen a cuarentena con el motivo `dispensadas_fuera_de_rango`.
### Análisis Estadístico
La serie en nivel no es estacionaria (ADF p = 0.603). Con una diferencia sí lo es (p < 0.001). El componente estacional anual explica por qué Holt-Winters y SARIMA bajan el error de 3,384 a menos de 700 piezas frente a los modelos sin estacionalidad. También aprendimos que los primeros residuos de un SARIMA son de arranque y hay que excluirlos antes de cualquier prueba: incluirlos daba un Ljung-Box "aprobado" falso.
### Calidad en los Sistemas de Información
Sin bitácora no hay disponibilidad que demostrar. Medirla con datos reales dio 88.5 %, no el 100 % que habríamos supuesto, y eso cambió el diseño del extractor.

## 6. Evidencias
- [`pipeline/e1_limpieza.py`](../pipeline/e1_limpieza.py) · [`data/oro/e1_limpieza_reporte.json`](../data/oro/e1_limpieza_reporte.json) · [`data/cuarentena/e1_rechazos.csv`](../data/cuarentena/e1_rechazos.csv)
- [`laboratorio/resultados/e1_series_tiempo.json`](../laboratorio/resultados/e1_series_tiempo.json) · [`e1_aic_grid.json`](../laboratorio/resultados/e1_aic_grid.json) · [`e1_pronostico.png`](../laboratorio/resultados/e1_pronostico.png)
- [`calidad/plan_sqa_ieee730.md`](../calidad/plan_sqa_ieee730.md) · [`.github/workflows/ci.yml`](../.github/workflows/ci.yml)

## Uso de IA generativa
Usamos asistentes de código (Gemini, Codex y Claude) para estructurar los esquemas de Pandera, escribir pruebas y revisar la redacción. Ejecutamos y verificamos localmente todo el código y todas las cifras. Cada integrante puede explicar su parte y la del otro.
