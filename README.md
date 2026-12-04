# BusCol

Observatorio de rutas suburbanas de Colima

Proyecto integrador **Trusted Data Lab**: tiempos de recorrido y retrasos de las rutas de autobús que salen de la Central "Los Rojos" (Colima), con el objetivo de avisar al pasajero cuándo llega su camión.

**Equipo:** Joel Emiliano Salazar Figueroa · Santiago García García

> La versión anterior del proyecto (Puerto de Manzanillo) está en la etiqueta `e0`.

## Qué observa

- **GPS de los camiones** de 8 rutas desde "Los Rojos": ⚠️ **simulado** hasta que la concesionaria dé acceso al real (cada fila lleva `simulado=1`)
- **Paradas de camión** de Colima, una vez al día (OpenStreetMap vía Overpass)
- **Mapa base sin conexión** generado desde OpenStreetMap (`app/tool/mapa_sin_conexion.py`), para que la app funcione sin internet

Las rutas urbanas de TransCol (Colima–Villa de Álvarez y Manzanillo) se separaron en un proyecto aparte, **BusCol Urbano**, que usa sus datos en vivo. BusCol queda solo con suburbanos y foráneos simulados.

## Exponer sin internet

```bash
cd app && flutter build web --release --no-web-resources-cdn   # CanvasKit local, sin CDN
```

Luego doble clic en `presentar.bat`: sirve `app/build/web` en http://localhost:8765 y abre el navegador. El mapa sale de `app/web/mapa/` (mosaicos propios, © OpenStreetMap contributors) y los camiones son simulados.

## Cómo se ejecuta

```bash
# Ingesta Bronce (base)
python3 extractores/gps_simulado.py          # viajes desde 2026-08-01 y pings de la última hora
python3 extractores/paradas.py               # paradas OSM (una vez al día)

# Entrega E2: Procesamiento geoespacial avanzado, capas Plata/Oro y mapa
python3 extractores/geo_procesamiento.py     # pipeline geoespacial (Plata y Oro) con linaje
python3 extractores/mapa_observatorio.py      # mapa interactivo Folium en docs/E2/mapa_observatorio_colima.html
python3 -m pytest tests/test_trazabilidad.py # auditoría automatizada de trazabilidad

# Entrega E3: pipeline optimizado (incremental, validado, reproducible), benchmark y dataset publicado
python3 extractores/pipeline_e3.py           # Plata y Oro; solo procesa los días nuevos (--completo reconstruye)
python3 extractores/publicar_dataset.py      # dataset/ con datapackage.json, licencias y SHA-256
python3 extractores/benchmark_e3.py          # comparativa E2 vs E3 → docs/E3/benchmark.md
python3 -m pytest tests -q                   # 24 pruebas
```

## Dataset publicado (E3)

[`dataset/`](dataset/) contiene paradas y trazos de OpenStreetMap (**ODbL 1.0**) y viajes **simulados** con sus retrasos agregados (**CC BY 4.0**), como Frictionless Data Package. La ficha técnica está en [`docs/E3/datasheet.md`](docs/E3/datasheet.md) y la optimización medida en [`docs/E3/optimizacion.md`](docs/E3/optimizacion.md). También se puede descargar como `.zip` en el release `e3`.

## Estructura

| Ruta | Contenido |
|---|---|
| `docs/E0/` | Propuesta y ficha de entrega E0 |
| `docs/E2/` | Ficha de entrega E2 y mapa interactivo cartográfico |
| `docs/etica-datos.md` | Declaración de ética, legalidad, robots.txt y licencias |
| `docs/relatoria-E2.md` | Memoria técnica y relatoría de la etapa E2 |
| `docs/E3/` | Ficha de entrega E3, optimización medida, benchmark y datasheet del dataset |
| `docs/relatoria-E3.md` | Relatoría de la etapa E3 |
| `dataset/` | Dataset curado publicado (CSV, GeoJSON, `datapackage.json`, licencias, SHA-256) |
| `app/` | Prototipo Flutter (mapa, parada, ruta, reportes, tablero) y `app/tool/` para generar assets |
| `extractores/` | Ingesta, pipeline geoespacial avanzado (`geo_procesamiento.py`), pipeline optimizado (`pipeline_e3.py`), benchmark (`benchmark_e3.py`), publicación (`publicar_dataset.py`), mapa (`mapa_observatorio.py`) |
| `data/bronce/` | Datos crudos por fuente (OSM, GPS simulado) y la bitácora |
| `data/plata/` | Capa Plata: paradas y rutas georreferenciadas con GeoPandas; viajes limpios por día (`viajes/`) y su manifiesto |
| `data/cuarentena/` | Registros y archivos de Bronce rechazados por las reglas de calidad, con su motivo |
| `data/oro/` | Capa Oro: métricas analíticas de cobertura y factores con trazabilidad estricta |
| `tests/` | Pruebas de linaje (E2) y del pipeline optimizado: equivalencia, incremental, fallas y linaje (E3) |
| `calidad/` | Registros PSP por integrante y objetivos de calidad |
| `.github/workflows/` | Captura programada |

Paradas y ubicaciones: © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright) (ODbL). Trazos de ruta: OSRM sobre OpenStreetMap.
