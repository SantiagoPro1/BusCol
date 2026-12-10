# Guion del Pitch (7 min), Video de Portafolio (2 min) y Plan B

## A. Pitch de Demo Day (7 minutos exactos + 5 de preguntas)

| Minuto | Quién habla | Qué dice y qué muestra (3 preguntas del cliente) |
|---|---|---|
| **0:00 – 0:50** | Integrante 1 | **Gancho y problema:** En las farmacias de Colima, no saber qué se va a agotar ni qué lote caduca cuesta dinero y genera vales pendientes. Presentamos **FarmaControl Observatorio**. |
| **0:50 – 2:10** | Integrante 1 | **Pregunta 1: ¿De dónde sacan los datos?** Fuentes reales abiertas (INEGI INPC 2003–2026, clima Open-Meteo 47 meses, 156 puntos de salud OpenStreetMap ODbL) + simulador ERP (`simulado=1`, Cero PII) en arquitectura Bronce → Plata → Oro. |
| **2:10 – 4:10** | Integrante 2 | **Pregunta 2: ¿Cómo saben que es cierto? + Demo en Vivo:** Abre `tablero/app.py`: muestra pronóstico SARIMA (`MAPE=1.06%`), experimento factorial 2³ (`-60.49%` tiempo), mapa PCA/MANOVA (`73.62%` varianza) y ejecuta la pestaña **"Demo en Vivo"** viendo un registro inválido caer a **cuarentena** y actualizar Oro. |
| **4:10 – 5:45** | Integrante 1 | **Pregunta 3: ¿Por qué confiar en el sistema?** Puertas de calidad (Pandera + Arrow + CI), optimización E3 (`-18.9%` tiempo, `0/9` caídas), evaluación ISO 25010/25012, auditoría cerrada y **Sello TDL** verificado. |
| **5:45 – 7:00** | Integrante 2 | **Modelo de negocio y cierre:** Suscripción $4,500 MXN/mes, costos de soporte, alojamiento y validación por presupuestar, y pasos siguientes para conectar agregados autorizados del ERP real. |

---

## B. Guion del Video de 2 minutos para Portafolio (Viernes 4 / entrega final)

*Grabación de pantalla narrada entre ambos integrantes (~1 minuto cada uno), mostrando `tablero/app.py`, el mapa Folium y el repositorio:*

- **0:00 – 0:20 (Problema):** Portada del tablero Streamlit. *"Somos Santiago y Joel, y este es FarmaControl Observatorio: un sistema para anticipar demanda de medicamentos, detectar riesgo de desabasto y certificar la calidad de datos en Colima."*
- **0:20 – 0:45 (Obtener - Fuentes y Medallón):** Muestran `extractores/` y `data/bronce → plata → oro`. *"Integramos series reales de INEGI INPC y clima Open-Meteo (47 meses), 156 puntos de salud de OpenStreetMap (ODbL) y una operación ERP simulada (`simulado=1`) con cero datos personales."*
- **0:45 – 1:20 (Demostrar - Estadística en el tablero):** Pestañas 1, 2 y 3 del tablero. *"Evaluamos cuatro modelos y SARIMA logró 1.06% de error MAPE en prueba; nuestro experimento factorial 2³ redujo 60.5% el tiempo de pipeline usando PyArrow y 4 hilos; y el análisis PCA + MANOVA identificó perfiles de presión por grupo terapéutico y municipio."*
- **1:20 – 1:45 (Certificar - Calidad y Sello TDL):** Pestañas 4 y 5 (Cuarentena + Sello TDL). *"Todo registro pasa puertas Pandera y Arrow que aíslan errores en cuarentena sin borrarlos, cumpliendo 100% de los umbrales del Sello TDL y pruebas automatizadas con pytest."*
- **1:45 – 2:00 (Cierre y Portafolio):** `README.md` y enlace de GitHub. *"Todo es 100% reproducible desde un clon limpio, prototipo académico que requiere datos autorizados y validación para uso real."*

---

## C. Plan B del Demo Day (duración sugerida: 60–90 s)
*Se graba una toma continua de pantalla ejecutando:*
1. `python pipeline/e3_optimizado.py --completo` en terminal.
2. Clic en **"Ejecutar flujo completo en vivo"** dentro de la pestaña 5 de `tablero/app.py`, mostrando el registro inválido bloqueado en `cuarentena/` y la tabla Oro actualizada.
3. Guardar como `plan_b_demo.mp4` local en la laptop expositora (solo se reproduce si falla la demo en vivo).

## Antes de grabar

Abrir presentar.bat y ensayar el botón de la pestaña 5. Explicar que la operación ERP es simulada y que el sello es interno. El resultado E3 de 18.9 % aplica a la corrida diaria; con archivo ampliado fue 10.4 % más lento. No afirmar que ya existe un tablero público ni URL de GitHub hasta publicarlos. El guion es sugerido: el PDF, página 22, solo exige un video de dos minutos para portafolio.
