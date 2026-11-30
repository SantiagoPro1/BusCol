# Datasheet: BusCol, rutas suburbanas desde la Central Los Rojos (Colima)

Ficha técnica según *Datasheets for Datasets* (Gebru et al., 2021).

| | |
|---|---|
| **Versión del dataset** | 1.0.0 (pipeline `E3-v1.0`, etiqueta de Git `e3`) |
| **Carpeta publicada** | [`dataset/`](../../dataset/) en https://github.com/SantiagoPro1/BusCol, también como `.zip` en el release `e3` |
| **Descriptor** | [`dataset/datapackage.json`](../../dataset/datapackage.json) (Frictionless Data Package: esquema, licencia, fuentes, bytes y SHA-256 por archivo) |
| **Licencias** | ODbL 1.0 para lo derivado de OpenStreetMap; CC BY 4.0 para lo simulado (detalle en [`dataset/LICENSE.md`](../../dataset/LICENSE.md)) |
| **Autores** | Joel Emiliano Salazar Figueroa (@EmiSalazarrrr) · Santiago García García (@SantiagoPro1) |
| **Periodo** | Viajes del 2026-08-01 al 2026-11-29 · paradas capturadas el 2026-11-29 |
| **Cobertura** | Estado de Colima, México (EPSG:4326, caja −104.8, 18.6, −103.4, 19.6) |

> ⚠️ **Los viajes son SIMULADOS.** Ningún viaje, horario real, retraso ni unidad de este dataset proviene de GPS real. Todo registro lleva `simulado=1` y las unidades se llaman `SIM-XXX-NN`. Las paradas y los trazos sí son datos reales de OpenStreetMap.

---

## 1. Motivación

**¿Para qué se creó?** Para el observatorio BusCol del proyecto integrador *Trusted Data Lab*. La pregunta es cuánto tardan las rutas que salen de la Central de Autobuses Suburbanos "Los Rojos" y qué hace que se retrasen: hora, día y tipo de ruta. El fin es poder avisarle al pasajero cuándo llega su camión. En Colima no existe un dataset abierto de rutas suburbanas, ni de sus paradas o tiempos.

**¿Quién lo creó?** Los dos autores, estudiantes, como proyecto escolar.

**¿Quién lo financió?** Nadie; no hay financiamiento ni convenio con concesionarias.

**¿Por qué datos simulados?** Las concesionarias todavía no dan acceso al GPS de sus unidades. En lugar de recolectar datos sin permiso, se generan viajes con un simulador determinista calibrado con distancias viales reales. Así el pipeline, el tablero y la app pueden construirse y probarse antes de tener el GPS real. Ver la declaración de ética en [`docs/etica-datos.md`](../etica-datos.md).

---

## 2. Composición

| Archivo | Registros | Qué representa una fila | Licencia |
|---|---:|---|---|
| `viajes_simulados.csv` | 30,751 | Un viaje simulado de un camión de una ruta en un día | CC BY 4.0 |
| `factores_retraso.csv` | 32 | Una combinación ruta × hora pico × fin de semana (últimos 30 días) | CC BY 4.0 |
| `paradas_colima.csv` / `.geojson` | 161 | Una parada de autobús registrada en OpenStreetMap | ODbL 1.0 |
| `rutas_suburbanas.geojson` | 8 | El trazo vial aproximado de una ruta desde Los Rojos | ODbL 1.0 |
| `cobertura_rutas_paradas.csv` | 8 | Una ruta, con las paradas en un corredor de 300 m | ODbL 1.0 |
| `diccionario_datos.csv` | 64 | Una columna de un archivo: tipo y descripción | CC BY 4.0 |

**Rutas.** Cuatro metropolitanas: Villa de Álvarez, Comala, Coquimatlán y Cuauhtémoc. Cuatro foráneas: Tecomán, Manzanillo, Ixtlahuacán y Minatitlán. Viajes por ruta: Villa de Álvarez 7,732 · Comala 5,606 · Coquimatlán 5,605 · Tecomán 3,695 · Cuauhtémoc 3,573 · Manzanillo 1,785 · Ixtlahuacán 1,676 · Minatitlán 1,079.

**¿Es una muestra?** Los viajes son la población completa de lo que genera el simulador entre el 1 de agosto y el 29 de noviembre de 2026: todas las corridas de 8 rutas, unos 254 viajes por día. Las paradas son todas las que OpenStreetMap tenía en el estado el día de la captura, no todas las que existen en la calle (ver Sesgos).

**Campos.** Cada columna está descrita con su tipo en `diccionario_datos.csv` y en el `schema` de `datapackage.json`. Las fechas van en ISO 8601 con zona (`-06:00`); Colima no usa horario de verano.

**¿Faltan datos?** En los viajes no hay nulos. En las paradas, las etiquetas que OSM no tiene se llenan con valores explícitos ("Parada s/n", "Sin operador asignado"), no con nulos. `retraso_std_min` puede estar vacío en una combinación con un solo viaje (no ocurre en esta versión).

**¿Contiene datos personales o sensibles?** No. No hay pasajeros, choferes, placas ni números económicos. Las unidades son ficticias. Las paradas son lugares públicos.

**¿Hay errores o ruido conocidos?**

- Los tiempos tienen ruido aleatorio por diseño: lognormal σ = 0.08, incidentes en el 2 % de los viajes y desfase de salida |N(0, 2.5)| min.
- Los trazos son la ruta más corta de OSRM entre la central y el destino, no el recorrido oficial con todas sus vueltas.
- El pipeline aplica 9 reglas de calidad (sección 4). En esta versión rechazó **0 registros**.

**¿Depende de recursos externos?** No: todo está en la carpeta. Las capturas crudas (Capa Bronce) están en el repositorio, en `data/bronce/`.

---

## 3. Proceso de recolección

| Fuente | Cómo | Frecuencia | Desde |
|---|---|---|---|
| Paradas | Overpass API (`node["highway"="bus_stop"]` y `public_transport=platform` en el estado de Colima), `extractores/paradas.py` | 1 vez al día (GitHub Actions); reintentos y espejo desde E3 | 2026-11-12 |
| Trazos | OSRM demo (`router.project-osrm.org`), una sola descarga guardada en `data/referencia/trazos_osrm.json` | Una vez | 2026-11-12 |
| Viajes | `extractores/gps_simulado.py`: duración base = OSRM × 1.35 + paradas × 0.5; hora pico ×1.25 (metropolitana) o ×1.12 (foránea); fin de semana ×0.9 | Captura programada (GitHub Actions) | 2026-08-01 (histórico generado) |

- **Muestreo:** no aplica para los viajes, que son todas las corridas de los horarios simulados. Las paradas son una captura completa del área.
- **¿Quién participó?** Solo los autores y procesos automáticos. Las paradas las mapearon voluntarios de OpenStreetMap, sin relación con el proyecto.
- **Ética:** se revisaron términos de uso y `robots.txt`. Se retiró TomTom porque sus términos (cláusulas 11.4 y 11.6.1) prohíben guardar resultados. A Overpass se le hace una consulta al día con un User-Agent identificado. Ver [`docs/etica-datos.md`](../etica-datos.md).
- **Bitácora:** cada captura queda en `data/bronce/bitacora.csv` con estado, registros y error. Hay 4 capturas de paradas perdidas por HTTP 502 antes de E3.

---

## 4. Preprocesamiento, limpieza y etiquetado

Pipeline `extractores/pipeline_e3.py`, arquitectura medallón:

1. **Bronce → Plata (viajes).** Lectura como texto con Arrow y conversión de tipos. Se aplican 9 reglas; lo que falla va a `data/cuarentena/viajes/` con su motivo y no se publica:
   - fecha inválida
   - número inválido
   - ruta desconocida
   - tipo incoherente con la ruta
   - fecha distinta al archivo
   - duración fuera de (0, 300] min
   - |retraso| > 180 min
   - llegada antes de la salida
   - duplicado por ruta, unidad y salida programada

   Además se descartan las filas mal formadas y los archivos vacíos o sin columnas.
2. **Bronce → Plata (paradas).** Se toma la captura válida más reciente. Se descartan nodos sin coordenadas, fuera del estado o duplicados.
3. **Plata → Oro.**
   - *Cobertura:* paradas a ≤ 300 m de cada trazo, con buffer en EPSG:6369 (UTM 13N, México).
   - *Factores:* agregación de los últimos 30 días por ruta, hora pico (7–10, 13–16 y 18–20 h) y fin de semana.
4. **Linaje.** Cada registro apunta a su archivo de Bronce y a su SHA-256. Las firmas `lineage_hash_sha256` se pueden recalcular, ver `tests/test_pipeline_e3.py::test_linaje_se_recalcula_desde_bronce`.
5. **Publicación.** `extractores/publicar_dataset.py` escribe `dataset/`, `datapackage.json` y `SHA256SUMS.txt`.

**Datos crudos:** se conservan en `data/bronce/` (inmutables); Plata y Oro se pueden regenerar desde ahí. **Etiquetado:** no hay etiquetado manual.

---

## 5. Usos

**✅ Recomendados**

- Desarrollar y probar software de transporte (apps de "¿cuándo llega mi camión?", tableros, alertas) antes de tener datos reales.
- Enseñar pipelines de datos: medallón, linaje, validación, datos geoespaciales.
- Analizar la cobertura de paradas registradas en OpenStreetMap por ruta, y en qué tramos faltan paradas mapeadas.
- Servir de plantilla de esquema para cuando llegue el GPS real: mismas columnas, `simulado=0`.

**❌ No recomendados**

- **Sacar conclusiones sobre el servicio real** (puntualidad, retrasos, comparación entre empresas o rutas). Los viajes son simulados, y sus patrones reflejan los supuestos del simulador, no la realidad de Colima.
- Sancionar, calificar o comparar públicamente a concesionarias o choferes.
- Planear viajes reales con estos horarios: no son horarios oficiales.
- Usar las paradas como inventario oficial. OSM tiene huecos, sobre todo fuera de la zona conurbada (ver Sesgos).
- Entrenar modelos de predicción y presentarlos como válidos para el tráfico real.

**Sesgos conocidos.**

- *Paradas:* OpenStreetMap depende de voluntarios. La zona Colima–Villa de Álvarez está mucho mejor mapeada que Minatitlán o Ixtlahuacán, así que una baja densidad de paradas por km puede reflejar falta de mapeo y no falta de paradas.
- *Viajes:* heredan los supuestos fijos del simulador. Por ejemplo, la hora pico multiplica siempre por 1.25; no hay lluvia, eventos ni cierres viales.

---

## 6. Distribución

- **Dónde:** carpeta `dataset/` del repositorio público y archivo `.zip` del release `e3` en GitHub.
- **Formatos abiertos:** CSV UTF-8 y GeoJSON (RFC 7946), con descriptor Frictionless.
- **Integridad:** `SHA256SUMS.txt` (`sha256sum -c SHA256SUMS.txt`).
- **Atribución requerida:** "BusCol (Salazar Figueroa y García García, 2026). Paradas y trazos © OpenStreetMap contributors, ODbL".
- **Share-alike:** lo derivado de OpenStreetMap debe redistribuirse bajo ODbL.

## 7. Mantenimiento

- **Responsables:** los autores, mediante issues en https://github.com/SantiagoPro1/BusCol/issues.
- **Actualización:** Bronce se captura de forma automática (GitHub Actions). Una nueva versión del dataset se publica con `python extractores/pipeline_e3.py && python extractores/publicar_dataset.py --zip` y una nueva etiqueta.
- **Versionado:** semántico. Cambia el mayor si cambia el esquema y el menor si solo llegan datos nuevos.
- **Cuando haya GPS real:** se publicará como versión 2.0.0 con `simulado=0`, previo convenio y revisión de privacidad. Esta versión 1.x seguirá disponible en su etiqueta.
- **Retiro:** si una fuente cambia sus términos o alguien pide retirar un dato, se quita en la siguiente versión y se documenta en la relatoría.
