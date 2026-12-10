# Guía para la defensa individual — FarmaControl Observatorio

En la defensa cada integrante responde sobre **su parte y la del compañero**. La calificación del equipo se multiplica por 1.0 si explica con dominio, 0.8 si explica a medias y 0.5 si no puede explicar lo entregado. Esta guía junta las preguntas más probables, con respuestas cortas y las cifras del proyecto. Los notebooks de `laboratorio/` muestran cada paso.

**Regla de oro:** si no sabes algo, di qué prueba harías para averiguarlo. No inventes una cifra.

---

## 1. Panorama (30 segundos)

**¿Qué es FarmaControl Observatorio?**
Un observatorio que pronostica la demanda de medicamentos, detecta dónde aprieta el desabasto y muestra la red de farmacias de Colima. La inflación (INEGI), el clima (Open-Meteo) y la red de farmacias (OpenStreetMap) son datos reales. La operación de farmacia es **simulada** y no tiene datos personales, porque los datos institucionales los tienen y no había convenio.

**¿Por qué simulado?**
Los datos reales de farmacia traen datos de pacientes y médicos. El simulador reproduce las reglas de operación, y el pipeline está listo para cambiarlo por agregados autorizados.

---

## 2. Análisis Estadístico · E1 Series de tiempo

**¿Qué serie pronostican?**
Las piezas dispensadas por mes: 47 meses, de 2023-01 a 2026-11.

**¿Aditiva o multiplicativa? ¿Por qué?**
Multiplicativa. Su residuo varía menos (coeficiente de variación 0.00945 contra 0.00955 de la aditiva). En una serie multiplicativa, la amplitud estacional crece con el nivel.

**¿La serie es estacionaria?**
En nivel no: Dickey-Fuller aumentada da p = 0.603, así que no se rechaza la raíz unitaria. Con una diferencia sí lo es (p < 0.001), por eso d = 1.

**¿Qué muestran la ACF y la PACF?**
En la serie diferenciada hay correlación significativa en el rezago 2 (≈ 0.29), lo que apunta a términos AR o MA de orden 2. Hay estacionalidad de 12 meses.

**¿Qué modelos compararon y cuál ganó?**
SES, Holt, Holt-Winters y SARIMA, evaluados en los últimos 6 meses ocultos. Ganó **SARIMA(2,1,2)(1,0,0,12)** con RMSE 596.7 y MAPE 1.06 %. Holt-Winters quedó en RMSE 687.8; SES y Holt, en unos 3,300, porque no modelan la estacionalidad.

**¿Por qué (2,1,2) y no el que tenía menor error?**
El orden se eligió con una **regla fijada antes de ver la prueba**: de los órdenes cuyos residuos de entrenamiento pasan Ljung-Box, ARCH y F de varianza, gana el de menor AIC. Elegir viendo el error en prueba sería ajustarse a los datos de evaluación. El (1,1,1) tenía menos error (470), pero sus residuos tienen autocorrelación (Ljung-Box p = 0.013).

**¿Qué es el AIC?**
Mide qué tan bien ajusta el modelo y penaliza el número de parámetros: menor es mejor. Sirve para comparar modelos sobre los mismos datos, no para medir error de pronóstico.

**¿MAE, RMSE y MAPE?**

- MAE: error absoluto promedio, en piezas.
- RMSE: castiga más los errores grandes.
- MAPE: error en porcentaje, fácil de explicar al cliente.

**¿Qué pruebas le hicieron a los residuos?**

- **Ljung-Box** (¿queda autocorrelación?): p = 0.27 en el rezago 6 y 0.048 en el 12, en el límite.
- **ARCH** (¿la varianza cambia con el tiempo?): p = 0.14.
- **F entre mitades** (¿una mitad varía más que la otra?): p = 0.44.
- **Shapiro** (¿son normales?): p = 0.81.

**¿Por qué excluyen los primeros residuos?**
Los primeros 15 meses del SARIMA son el periodo de arranque (inicialización difusa) y sus residuos son enormes. Al incluirlos, el Ljung-Box salía "aprobado" falsamente. Fue un error nuestro que corregimos y documentamos.

**¿Qué significa la banda de 95 %?**
Con el modelo correcto, el valor real debería caer dentro de la banda 95 de cada 100 veces. Como el rezago 12 está en el límite, la banda puede ser algo estrecha al final del horizonte.

---

## 3. Análisis Estadístico · E2 Diseño de experimentos

**¿Qué experimento hicieron y por qué esa ruta?**
Ruta ingeniería: un 2³ sobre el propio pipeline. Los factores fueron hilos (1/4), motor de lectura (pandas/PyArrow) y formato (CSV/Parquet), y la respuesta el tiempo en ms. No había un cliente con quien correr una campaña en una semana.

**Principios del diseño:**

- **Aleatorización:** orden al azar con semilla 2026, para repartir la carga del sistema.
- **Réplicas:** 3 por tratamiento, 24 corridas en total.
- **Bloqueo:** no se aplicó, porque todo corrió en la misma máquina y sesión. Se dice así.

**¿Qué salió?**
Los 3 efectos principales y las 4 interacciones son significativos. La interacción motor × formato (p = 0.0002) significa que PyArrow gana mucho con CSV (72.9 ms) y poco con Parquet (119.8 ms). Óptimo: **4 hilos + PyArrow + CSV = 59.1 ms**, contra 149.5 ms de la peor combinación (−60.5 %). La confirmación dio 66.0 ms en promedio.

**¿Supuestos del ANOVA 2³?**
Shapiro p = 0.21 (residuos normales) y Levene p = 0.79 (varianzas iguales). Se cumplen.

**¿Y el diseño de dos factores 3 × 3?**
Ventana (15/30/60 días) × compresión (none/snappy/zstd), con 3 réplicas: 27 corridas. Levene sí cumple (p = 0.42), pero la normalidad no (Shapiro p = 0.005, tampoco en log). Por eso se usó un método que no depende de ella: **ANOVA sobre rangos** y **Kruskal-Wallis**. Ventana p < 0.001, compresión p = 0.33 y 0.89, interacción p = 0.08. Conclusión: la ventana manda y la compresión se elige por espacio en disco.

**¿Completo contra fraccionado?**
El 2⁴ completo son 16 corridas. El 2⁴⁻¹ usa el generador **D = ABC**, así que **I = ABCD** y es resolución IV, con 8 corridas (ahorro de 50 %). Los efectos principales quedan limpios (A = BCD). Las interacciones dobles quedan confundidas por pares: AB = CD, AC = BD y AD = BC.

**¿Qué significa resolución IV?**
Ningún efecto principal se confunde con una interacción de dos factores. Las interacciones de dos factores sí se confunden entre sí.

---

## 4. Análisis Estadístico · E3 Multivariado

**¿Qué datos?**
940 observaciones (47 meses × 5 grupos × 4 municipios) y 6 variables: recetas, tasa de abasto, tiempo de atención, vales, costo e INPC de mercancías.

**¿Normalidad multivariada?**
Henze-Zirkler HZ = 8.19 (p < 0.001): **no hay normalidad multivariada**. La Q-Q de distancias de Mahalanobis contra χ² se aleja de la diagonal.

**¿Por qué estandarizar antes del PCA?**
El costo está en millones de pesos y el abasto en porcentaje. Sin estandarizar, el costo acapararía el primer componente solo por su escala.

**¿Qué componentes salieron?**

- **CP1, "volumen y valor de dispensación" (52.9 %):** vales 0.56, costo 0.52, recetas 0.40, abasto −0.39.
- **CP2, "presión de desabasto y demora" (20.7 %):** recetas 0.55, abasto 0.52, tiempo −0.53.

Juntos explican el 73.6 %.

**¿Qué es el MANOVA y por qué no cuatro ANOVA?**
Compara varias respuestas a la vez (recetas, abasto, tiempo y vales) entre grupos. Cuatro ANOVA por separado inflarían el error tipo I y no verían que abasto y vales se mueven en sentido contrario (r = −0.70).

**¿Wilks o Pillai?**
Grupo terapéutico: Wilks Λ = 0.0012 y Pillai = 2.46. Municipio: Wilks Λ = 0.0196 y Pillai = 1.81. Todos con p < 0.001. Se interpreta **Pillai** porque es el más robusto cuando fallan los supuestos.

**¿Supuestos del MANOVA?**

- **Normalidad multivariada:** falla.
- **Homogeneidad de covarianzas (M de Box):** también falla. Grupo χ² = 2,373 con gl 40; municipio χ² = 474 con gl 30.
- **Por qué sigue siendo válido:** el diseño está **balanceado** (188 por grupo y 235 por municipio), y con grupos iguales Pillai resiste ambas violaciones.

---

## 5. Ingeniería de Datos (por si preguntan la parte del compañero)

**¿Qué es Bronce, Plata y Oro?**

- **Bronce:** los datos crudos tal como llegaron, con bitácora.
- **Plata:** datos limpios e integrados, pasados por la puerta de calidad.
- **Oro:** tablas listas para el análisis, con linaje.

**¿Qué hace la puerta de calidad?**
Valida esquema, rangos, unicidad, `dispensadas ≤ prescritas`, `valor ≥ costo` y `simulado = 1`, y que no haya columnas con datos personales. Lo que no pasa va a `data/cuarentena/` con su motivo. Nada se borra en silencio.

**¿Faltantes y atípicos?**

- **Faltantes de temperatura:** se toman como MCAR y se imputan por interpolación temporal.
- **Atípicos:** Isolation Forest marcó 29, que se marcaron sin borrarse porque son picos estacionales reales.

**¿Cómo respetan a los sitios?**
`ExtractorEtico` lee `robots.txt`, se identifica con un User-Agent honesto y espera al menos 1.5 s entre peticiones.

---

## 6. Calidad (por si preguntan)

**¿Qué tan disponible es la captura?**
Con 67 corridas reales en 23 días del extractor de OpenStreetMap: MTBF 96.2 h y MTTR 12.5 h, así que A = MTBF / (MTBF + MTTR) = **88.5 %**, debajo de la meta de 95 %. Por eso se agregaron un servidor espejo y reintentos.

**¿Qué encontró la auditoría?**
5 hallazgos. El más grave fue el nombre de un médico dentro de un dato de OpenStreetMap, y se eliminó el texto libre de todas las capas. Quedan 0 críticos abiertos.

---

## 7. Preguntas difíciles y cómo contestarlas

| Pregunta | Respuesta |
|---|---|
| "¿Sus resultados sirven para una farmacia real?" | Demuestran el método. Con datos reales hay que repetir la validación; el pipeline ya está listo para eso. |
| "¿Por qué cambiaron de modelo?" | Al revisar bien los residuos, el primero no cumplía la puerta 3. Preferimos publicar uno que la cumple aunque tenga un poco más de error. |
| "¿El Ljung-Box del rezago 12 no pasa?" | En el reajuste completo queda en p = 0.048, en el límite. En entrenamiento pasa (0.23). Lo reportamos tal cual y por eso advertimos que la banda puede ser estrecha. |
| "¿Por qué no bloquearon?" | Todas las corridas fueron en la misma máquina y sesión. La aleatorización controla la carga del sistema. |
| "¿Qué harían con más tiempo?" | Datos reales autorizados, alertas de caducidad por lote (lo más pedido en la entrevista) y la demo en vivo en el tablero público. |
