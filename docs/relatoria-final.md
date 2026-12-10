# Relatoría final del proyecto (E0 a E4) · FarmaControl Observatorio
**Equipo:** Santiago García García (Data Engineer) · Joel Emiliano Salazar Figueroa (Data Statistician) · **Periodo:** 2 de noviembre al 4 de diciembre de 2026

## 1. La historia en cinco etapas

| Etapa | Qué nos propusimos | Qué logramos (con números) | Qué salió mal |
|---|---|---|---|
| **E0 · Arranque** | Pregunta, fuentes y captura automática | 4 fuentes en Bronce, serie de 47 meses (se piden 36), 3 objetivos de calidad con meta | Cambiamos de proyecto al cierre del semestre (de BusCol a FarmaControl). La bitácora propia empezó tarde |
| **E1 · Confianza y pronóstico** | Bronce → Oro sin intervención y pronóstico elegido por su error | 940 registros validados, Oro de 235 filas. SARIMA(2,1,2) con RMSE 597 y MAPE 1.06 %. Plan SQA y CI | La disponibilidad real del extractor OSM fue 88.5 % (meta 95 %) |
| **E2 · Experimento y auditoría** | Fuente geoespacial y experimento 2³ | 156 establecimientos en el mapa. −60.5 % de tiempo con 4 hilos + PyArrow + CSV | La auditoría encontró un nombre de persona en los datos de OSM (crítico) |
| **E3 · Mapa y sello** | Perfiles PCA/MANOVA, optimización medida y sello | CP1 + CP2 = 73.6 %. Pillai 2.46. −18.9 % de tiempo diario. 0 críticos abiertos | La optimización empeora 10.4 % con el histórico ampliado |
| **E4 · Demo Day** | Presentar el observatorio como producto | Tablero con demo de la puerta de calidad, reporte de inteligencia y modelo de negocio | Se entregó tarde: la entrevista (9-dic) se retrasó porque la jefatura no respondió, y el tablero público y el video se publicaron al cierre |

## 2. Decisiones que definieron el proyecto
1. **Simular la operación en lugar de usar datos institucionales.** El acceso a datos reales de farmacia implica datos personales y permisos que no teníamos. El simulador reproduce las reglas operativas y deja el pipeline listo para cambiarlo por agregados autorizados.
2. **Medir antes de afirmar.** La disponibilidad de 88.5 %, el empeoramiento de 10.4 % y el Ljung-Box falso del primer SARIMA contradicen lo que habríamos supuesto, y los reportamos.
3. **Cero datos personales como regla de código.** Lista blanca de campos, prueba automática y borrado del texto libre de OSM después de la auditoría.

## 3. Métricas de proceso (PSP)

| Integrante | Tiempo registrado | Defectos | Eliminados en revisión |
|---|---:|---:|---:|
| Santiago García García | 10 h 25 min | 4 | 3 |
| Joel Emiliano Salazar Figueroa | 9 h 45 min | 3 | 2 |
| **Equipo** | **20 h 10 min** | **7** | **5 (71.4 %)** |

## 4. Reflexión de cada integrante

> Cada integrante revisó su párrafo y confirmó que refleja su experiencia.

### Santiago García García
- **Ingeniería de Datos:** construir la puerta de calidad me enseñó que limpiar datos no es borrar filas. Es decidir qué se rechaza, por qué, y dejar el registro para que alguien más lo revise.
- **Análisis Estadístico:** el experimento factorial me mostró que la intuición falla. Esperaba que Parquet fuera siempre más rápido, y con PyArrow ganó CSV por la interacción motor × formato.
- **Calidad en los Sistemas de Información:** medir la disponibilidad con la bitácora real dio 88.5 %, no el 100 % que habría escrito de memoria. Desde entonces solo pongo cifras que salen de un archivo.

Revisado por: Santiago García García · 9 de diciembre de 2026

### Joel Emiliano Salazar Figueroa
- **Ingeniería de Datos:** integrar fuentes con calendarios y unidades distintas (clima diario, INPC mensual, coordenadas) obliga a definir la llave y la granularidad antes de cualquier análisis.
- **Análisis Estadístico:** elegir el modelo por su error en datos no vistos, y no por su ajuste, cambió mi forma de leer un AIC. El mejor ajuste no fue el mejor pronóstico.
- **Calidad en los Sistemas de Información:** llevar el registro PSP desde el arranque me mostró en qué fase meto los defectos: casi todos en código y casi todos detectables en revisión.

Revisado por: Joel Emiliano Salazar Figueroa · 9 de diciembre de 2026

## 5. Cambio de proyecto de última hora (de BusCol a FarmaControl)

Al cierre del semestre cambiamos de proyecto: pasamos de **BusCol** (observatorio de rutas suburbanas de Colima) a **FarmaControl Observatorio** (observatorio de demanda farmacéutica en Colima).

**Por qué.** No teníamos acceso a datos institucionales de farmacia de IPECOL: esa información implica datos personales de pacientes, médicos y recetas, y no contábamos con los permisos ni el convenio de acceso. Usar datos reales sin autorización habría sido un problema ético y legal, por lo que decidimos operar con **fuentes abiertas reales** (INEGI INPC, clima Open-Meteo y establecimientos de salud de OpenStreetMap bajo ODbL) más un **simulador operativo determinista** (`simulado=1`) libre de datos personales. El simulador reproduce las reglas del negocio y deja el pipeline listo para reemplazarlo por agregados autorizados cuando haya convenio.

**Impacto en las evidencias.**
- La bitácora propia empezó tarde; la evidencia de fiabilidad del extractor OSM se toma de la bitácora heredada de BusCol (67 corridas en 23 días, MTBF = 96,2 h, MTTR = 12,5 h, disponibilidad = 88,5 %), declarada explícitamente en `docs/E1/evidencia-fiabilidad-extractor-osm.md`, con copia de la bitácora en `calidad/evidencia/bitacora_buscol.csv`. No es un número inventado ni una disponibilidad del 100 % escrita de memoria.
- La entrevista se pidió a la jefatura del área de farmacia, que no respondió. Se realizó el 9 de diciembre con personal operativo del área (18 min, `docs/E0/entrevista.md`). Mostró que el valor inmediato está en existencias confiables y en las caducidades por lote, más que en los reportes elaborados.
- El tablero público (https://santiagopro1.github.io/FarmaControl/) y el video de portafolio (https://drive.google.com/file/d/1GeJcO0wluPYqkTFotTV4zrD6sO_E7BM3/view) se publicaron al cierre.

**Qué se conservó de BusCol.** El extractor de OpenStreetMap y su bitácora real de captura, con su cadena de custodia (inicio, fuente, estado, registros, segundos, error por corrida), que es la base de la métrica de disponibilidad reportada en E1.

## 6. Cómo conseguimos cliente

No conseguimos un cliente externo para el observatorio por la vía del proyecto. Por su cuenta, Santiago detectó que en IPECOL necesitaban una herramienta así para el control de farmacia; lo platicamos con el C. Dante Magaña Ortiz y aceptó ser nuestro cliente. El 9 de diciembre de 2026 le entregamos FarmaControl (aplicación de escritorio con el observatorio de datos) en versión final y en USB, con el oficio de entrega-recepción FC/DS/001/2026 firmado de conformidad por las tres partes. El oficio se anexa al reporte entregado a los docentes.

## 7. Uso de IA generativa
Gemini, Codex y Claude ayudaron a escribir código, pruebas y redacción, y Codex hizo de auditor de solo lectura. Todo resultado se ejecutó en el repositorio. Lo que no podemos explicar no lo presentamos.
