# Propuesta del observatorio — FarmaControl Observatorio (E0)

**Equipo:** Santiago García García · Joel Emiliano Salazar Figueroa
**Materias:** Ingeniería de Datos · Análisis Estadístico para Ciencia de Datos · Calidad en los Sistemas de Información

> **En un minuto:** FarmaControl anticipa la demanda de medicamentos y el riesgo de desabasto por grupo terapéutico y municipio en Colima. Combina inflación real (INEGI), clima real (Open-Meteo) y la red real de farmacias y unidades médicas (OpenStreetMap) con una operación de farmacia simulada sin datos personales. Así, compras puede planear antes de que falte un medicamento en ventanilla.

## 1. Ficha del observatorio

| Campo | Definición |
|---|---|
| **Sector** | Farmacias institucionales y cadena de suministro de medicamentos |
| **Región** | Estado de Colima: Colima, Villa de Álvarez, Manzanillo y Tecomán |
| **Pregunta central** | ¿Cómo evolucionan la demanda de medicamentos, la inflación de mercancías y el desabasto (vales pendientes) por grupo terapéutico y municipio, y dónde conviene reforzar el surtido? |
| **Quién pagaría** | Coordinaciones de farmacia de instituciones de salud y pensiones, áreas de compras y licitaciones, y cadenas farmacéuticas regionales |
| **Por qué pagaría** | Cada vale de desabasto es un paciente sin su medicamento y una compra de urgencia más cara. Hoy la planeación se hace con hojas de Excel, sin pronóstico ni alertas |
| **Producto** | Tablero con pronóstico a 6 meses, perfiles de presión de desabasto, mapa de cobertura y dataset certificado |

## 2. Validación con el sector

La entrevista (18 min, 9 de diciembre de 2026, personal operativo del área de farmacia) está en [`entrevista.md`](entrevista.md), con sus notas, lo aprendido y cómo cambió el observatorio. Buscaba validar tres supuestos:

1. Los vales de desabasto se concentran en pocos grupos terapéuticos y en cierres de mes.
2. La demanda tiene estacionalidad (temporada de lluvias e invierno) que hoy no se anticipa.
3. Comparar compras entre años exige agrupar por clave de cuadro básico, porque las partidas presupuestales cambian.

**Resultado principal:** la decisión de compra depende del consumo observado y de existencias confiables. El dolor más grande es registrar a tiempo y controlar las caducidades por lote. Los reportes elaborados son secundarios.

## 3. Preguntas analíticas

| Técnica | Pregunta medible | Variable y criterio de éxito |
|---|---|---|
| **E1 · Pronóstico** | ¿Cuántas piezas se dispensarán por mes en los próximos 6 meses? | `piezas_dispensadas` mensual. Gana el modelo (SES, Holt, Holt-Winters o SARIMA) con menor RMSE en los últimos 6 meses ocultos |
| **E2 · Experimento factorial** | ¿Qué combinación de hilos (1 vs 4), motor (pandas vs PyArrow) y formato (CSV vs Parquet) procesa más rápido el pipeline sin errores? | Diseño 2³ con 3 réplicas aleatorizadas sobre una copia local de Bronce. Respuesta: tiempo en ms |
| **E3 · Multivariado** | ¿Los 5 grupos terapéuticos y los 4 municipios forman perfiles distintos al ver juntas recetas, abasto, tiempo de atención, vales, costo e INPC? | PCA estandarizado y MANOVA (Wilks y Pillai) con 6 variables y 940 observaciones |

Grupos a comparar en E3: analgésicos, antibióticos, antihipertensivos, antidiabéticos y material de curación, en los 4 municipios.

## 4. Plan de recopilación

| Fuente | Estructura y formato | Frecuencia | Método de acceso | `robots.txt` y términos | Periodos |
|---|---|---|---|---|---|
| **INEGI · INPC mensual** | ZIP con CSV largo (indicador, periodo, valor) | Mensual. Se revisa 1 vez al día | Descarga directa de datos abiertos, sin token | Permitido en `robots.txt`. Términos de libre uso de INEGI con cita de la fuente | 287 meses (2003-01 a 2026-11) |
| **Open-Meteo Archive** | JSON con arreglos diarios (temperatura y precipitación) | Diaria | API REST sin llave, una petición por rango | Es una API, no scraping. Licencia CC BY 4.0 con atribución | 1,434 días (2023-01-01 a 2026-12-04) |
| **OpenStreetMap · Overpass** | JSON de nodos con coordenadas y etiquetas | Diaria (cron 06:17 UTC) | `POST /api/interpreter` con servidor espejo y reintentos exponenciales | Política de uso aceptable de Overpass (menos de 10,000 peticiones al día). Licencia ODbL 1.0. Lista blanca de campos sin teléfonos, correos ni nombres | 156 establecimientos |
| **Simulador operativo de farmacia** | CSV mensual y particiones diarias por municipio y grupo terapéutico | Diaria | Generación local determinista (semilla fija) | No toca bases institucionales. Lleva `simulado=1` obligatorio | 47 meses + 130 días |

**Cómo se captura:** [`.github/workflows/captura-bronce.yml`](../../.github/workflows/captura-bronce.yml) ejecuta los cuatro extractores todos los días a las 06:17 UTC. Cada corrida queda en [`data/bronce/bitacora.csv`](../../data/bronce/bitacora.csv) con fecha, fuente, estado, registros y segundos. Todos los extractores heredan de `ExtractorEtico` ([`extractores/base.py`](../../extractores/base.py)): leen `robots.txt`, se identifican con un User-Agent honesto, esperan al menos 1.5 s entre peticiones al mismo dominio y reintentan con espera exponencial.

**Requisitos del proyecto que se cumplen:** serie de 47 meses (se piden 36), 5 grupos y 4 municipios (se piden 3 grupos), y cero datos personales.

## 5. Objetivos de calidad

Detalle en [`calidad/objetivos.md`](../../calidad/objetivos.md):

1. Disponibilidad de la captura ≥ 95 %, medida en la bitácora.
2. Completitud de la capa Oro ≥ 95 % (ISO/IEC 25012).
3. Al menos 70 % de los defectos eliminados antes de la fase de pruebas (registros PSP).

## 6. Riesgos iniciales

| Riesgo | Mitigación |
|---|---|
| Overpass responde HTTP 502 en horas de carga | Servidor espejo, reintentos exponenciales y respaldo de la última captura válida en Bronce |
| Confundir datos simulados con reales | Bandera `simulado=1` obligatoria y validada por la puerta de calidad. Aviso en el tablero y en el dataset |
| No hay acceso a datos institucionales reales | El simulador reproduce las reglas operativas de farmacia. El pipeline queda listo para cambiarlo por agregados autorizados |
