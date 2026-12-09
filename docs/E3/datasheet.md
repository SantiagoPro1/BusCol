# Datasheet: FarmaControl Observatorio (Colima, México)

Ficha técnica según *Datasheets for Datasets* (Gebru et al., 2021).

| Campo | Detalle |
|---|---|
| **Versión** | 1.0.0 (`E3-v1.0`, etiqueta `e3`) |
| **Carpeta publicada** | [`dataset/`](../../dataset/) · Descriptor [`dataset/datapackage.json`](../../dataset/datapackage.json) |
| **Licencias** | **ODbL 1.0** (datos geoespaciales OSM) · **CC BY 4.0** (series agregadas, clima y simulación ERP `simulado=1`) |
| **Autores** | Joel Emiliano Salazar Figueroa · Santiago García García |
| **Cobertura** | Estado de Colima (`2023-01` a `2026-11`, 47 periodos mensuales + 130 particiones diarias) |

> **Aviso de transparencia:** Los índices de precios (`inpc_general`, `inpc_mercancias`) provienen de datos abiertos reales del INEGI; las variables climáticas (`temp_media_c`, `precipitacion_mm_mes`) provienen de Open-Meteo; y la red de establecimientos de salud proviene de OpenStreetMap (ODbL). Los conteos operativos farmacéuticos (recetas, piezas, vales y tiempos) son **simulados (`simulado=1`)** y libres de datos personales (Cero PII).

## 1. Motivación
Construir un conjunto de datos abierto, auditable y libre de PII para estudiar demanda farmacéutica, riesgo de desabasto (vales), estacionalidad climática, presión inflacionaria y cobertura territorial de farmacias y unidades médicas en Colima.

## 2. Composición
- `serie_mensual_oro.csv` (235 filas): 47 meses × 5 grupos terapéuticos integrando operación ERP (`simulado=1`), INPC real INEGI y clima real Colima.
- `factores_desabasto_oro.csv` (40 filas): 4 municipios × 5 grupos × indicador de fin de mes en ventana de 30 días con linaje SHA-256.
- `cobertura_farmacias_colima.csv` (4 filas): conteo de farmacias, clínicas y hospitales por municipio y radio de 1 km en EPSG:6369.
- `establecimientos_salud_colima.geojson` (156 puntos): establecimientos reales de OpenStreetMap filtrados sin PII.
- `diccionario_datos.csv` y `SHA256SUMS.txt`.

## 3. Proceso de recolección y preprocesamiento
- Extractores automatizados con `ExtractorEtico`, bitácora en `data/bronce/bitacora.csv`, puerta Pandera en `pipeline/e1_limpieza.py` y validación Arrow de 9 reglas en `pipeline/e3_optimizado.py`.

## 4. Usos recomendados y NO recomendados
- **Recomendados:** docencia en ciencia de datos, pruebas de algoritmos de pronóstico/MANOVA, planeación metodológica de inventarios farmacéuticos y demostración de arquitectura Medallón con Sello TDL.
- **No recomendados:** tomar decisiones clínicas o presupuestales reales sobre IPECOL usando los conteos marcados con `simulado=1` sin sustituirlos antes por agregados operativos institucionales autorizados.
