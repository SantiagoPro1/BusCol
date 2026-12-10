# Reporte de Inteligencia para Toma de Decisiones (2 páginas)

**Cliente objetivo:** Coordinaciones de farmacia institucional, compras y licitaciones en Colima.  
**Observatorio:** FarmaControl Observatorio (Trusted Data Lab · Sello TDL)

> **Transparencia metodológica:** Las tendencias macroeconómicas de inflación provienen del INEGI (2003–2026), los datos climáticos de Open-Meteo (2023–2026) y la red física de salud de OpenStreetMap (ODbL). Los volúmenes de dispensación y vales provienen del simulador operativo ERP (`simulado=1`, Cero PII) como base demostrable previa a conectar agregados institucionales autorizados.

---

## Hallazgo 1: La serie simulada permite demostrar un pronóstico estacional
- **Evidencia:** Sobre 47 meses de operación integrada con clima e INPC, el modelo **SARIMA(2,1,2)(1,0,0,12)** superó a Suavizamiento Simple (`RMSE=3384`), Holt (`RMSE=3325`) y Holt-Winters (`RMSE=688`), con **`RMSE=596.7` piezas** y **`MAPE=1.06 %`** en los últimos 6 meses ocultos de prueba. Su orden se eligió con una regla fijada de antemano (residuos sin autocorrelación ni cambios de varianza, y el menor AIC).
- **Incertidumbre honesta:** El pronóstico a 6 meses incluye banda de confianza del 95 %. Al reajustar con toda la serie, la autocorrelación en el rezago 12 queda en el límite (Ljung-Box `p=0.048`), así que la banda puede ser algo estrecha en los últimos meses del horizonte y refleja supuestos del simulador ERP hasta sustituirlo por histórico institucional real autorizado.
- **Recomendación:** Validar el modelo con datos reales autorizados antes de usarlo en compras; estos resultados simulados no justifican adquisiciones institucionales.

---

## Hallazgo 2: Mejora diaria de 18.9 % y cero caídas en nueve casos ensayados
- **Evidencia:** El experimento factorial 2³ (24 corridas aleatorizadas, supuestos aprobados: Shapiro-Wilk `p=0.2133`, Levene `p=0.7897`) demostró que usar **4 hilos + PyArrow** reduce el tiempo de procesamiento en **60.49 %** (`59.08 ms` vs `149.53 ms`, confirmado en `65.95 ms`). Al aplicar Arrow + manifiesto SHA-256 + 9 reglas de cuarentena (`e3_optimizado.py`), las caídas ante 9 fallas inyectadas bajaron de **2 a 0**, el tiempo en **−18.9 %** y la memoria Python (`tracemalloc`) en **−18.0 %**.
- **Recomendación:** Operar siempre con puerta de calidad antes de publicar cifras a compras o finanzas: ningún registro inconsistente (ej. `piezas_dispensadas > piezas_prescritas`) debe entrar a reportes sin pasar a cuarentena.

---

## Hallazgo 3: Existen perfiles diferenciados por grupo terapéutico y municipio (PCA + MANOVA)
- **Evidencia:** El análisis de 6 variables simultáneas (940 observaciones) mostró que dos componentes resumen **73.62 %** de la variación operativa: **CP1 (Volumen y Valor, 52.92 %)** y **CP2 (Presión de Desabasto, Tiempo e INPC, 20.71 %)**. El MANOVA confirmó diferencias multivariadas altamente significativas entre grupos terapéuticos (`Wilks Λ=0.00118`, `Pillai=2.4629`, `p<0.0001`) y municipios (`Wilks Λ=0.0196`, `p<0.0001`).
- **Recomendación:** Priorizar el seguimiento de desabasto (vales) en grupos de mayor presión crítica (Antibióticos y Antidiabéticos en cierres de mes) y revisar cobertura logística en Manzanillo y Tecomán apoyándose en la red territorial de 156 puntos de salud mapeados en Colima.

Limitación de rendimiento: en el escenario de histórico ampliado, E3 fue 10.4 % más lento (0.328 frente a 0.297 s). Las conclusiones de perfiles corresponden a datos simulados, no a necesidades reales de municipios.
