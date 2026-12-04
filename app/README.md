# BusCol app — prototipo (móvil y web)

¿Cuándo llega mi camión? Es el prototipo del producto final de BusCol ([propuesta §1](../docs/E0/propuesta.md#1-ficha-del-observatorio)): mapa en vivo de las 8 rutas que salen de la Central "Los Rojos", llegada estimada por parada, buzón de reportes y tablero para concesionarias.

> ⚠️ **GPS simulado.** La concesionaria todavía no da acceso al GPS real. La app mueve los camiones con un simulador en Dart que copia la lógica de [`extractores/gps_simulado.py`](../extractores/gps_simulado.py) sobre los **trazos reales** (OSRM) y las **161 paradas reales** (OpenStreetMap). La app lo dice en cada pantalla.

## Diseño

Versión 0.2, estilo corporativo claro: blanco y gris neutro, un solo acento azul marino (#0F2A4A), Inter con cifras tabulares, bordes de 1 px y sin decoración. En escritorio usa barra lateral y en móvil, navegación inferior. Los tokens están en `lib/core/tema.dart`.

## Pantallas

| Pantalla | Qué muestra | Datos |
|---|---|---|
| **Mapa** | 8 rutas, paradas y camiones moviéndose en vivo. Al tocar un camión se ve su avance, el retraso y la siguiente parada. Funciona sin internet: en la web el mapa base sale de `web/mapa/` | Trazos OSRM + paradas OSM + simulador + mosaicos OSM propios |
| **Parada** | "Llega en 6 min" con cuenta regresiva, retraso contra horario, incidentes y favoritas | Simulador (ETA) |
| **Ruta** | Frecuencia, horario, duración típica contra la de hoy, línea de tiempo de paradas con los camiones en cada tramo | Simulador + paradas a 300 m |
| **Reportar** | Buzón de retrasos, accidentes, unidad llena, etc. Se guarda solo en el dispositivo, sin datos personales | Local |
| **Tablero** | KPIs del día (puntualidad, mediana, p90), pico contra valle, metropolitanas contra foráneas, cobertura de paradas y linaje | Capa **Oro** + simulador |

**Modo demostración:** al tocar el reloj se puede acelerar el tiempo (×10, ×60) o saltar a la hora pico.

## Cómo correrla

```bash
cd app
flutter pub get
flutter run -d chrome          # web
flutter run -d windows         # escritorio
flutter run                    # teléfono Android/iOS conectado
flutter test                   # pruebas (simulador, ETA, métricas, buzón)
```

Si cambian los datos del repo (`data/plata`, `data/oro`, `data/referencia`), regenera los assets:

```bash
python app/tool/exportar_assets.py   # desde la raíz del repo
```

Mapa base sin conexión (mosaicos PNG en `web/mapa/`, © OpenStreetMap contributors):

```bash
python tool/mapa_sin_conexion.py --bajar   # desde app/: descarga OSM a data/bronce/osm_mapa/
python tool/mapa_sin_conexion.py           # dibuja ~5 mil mosaicos (z8–16) en ~30 s
flutter build web --release --no-web-resources-cdn
```

Las rutas urbanas de TransCol están en el proyecto aparte **BusCol Urbano**. `assets/data/urbanas.json` queda vacío, listo para un GTFS oficial de Movilidad (`tool/importar_gtfs.py`).

## Arquitectura

```
lib/
  core/       tema (tokens claro/oscuro), hora de Colima, widgets comunes
  data/       modelos y carga de assets/data/*.json
  gps/        fuente_gps.dart (contrato)  ←  simulador_gps.dart
  features/
    mapa/       mapa_page (pantalla y capas) · panel · buscador · ficha_camion · barra_estado · estado_mapa
    parada/ ruta/ viaje/ empresas/ buzon/ tablero/
  estado.dart proveedores Riverpod: reloj único, favoritas, filtro, tema
```

## Piloto GPS con celulares (plan B)

Mientras la concesionaria no comparta su GPS: celulares Android con **Traccar Client** en los camiones mandan su posición, y la app muestra **GPS real en las rutas del piloto** y simulado en el resto. Guía completa en [`docs/piloto-gps.md`](docs/piloto-gps.md).

```bash
python app/tool/servidor_piloto.py --simular comala:buscol-comala-01      # servidor local + celular falso
cd app && flutter run -d chrome --dart-define=TRACCAR_URL=http://localhost:8082
```

**Para conectar el GPS real** se escribe `class GpsReal implements FuenteGps` (por ejemplo, leyendo la API de la concesionaria) y se cambia una línea en `estado.dart` (`fuenteGpsProvider`). Ninguna pantalla cambia.

## Créditos y licencias

Mapa base: Esri Light/Dark Gray Canvas (Esri, HERE, Garmin, © OpenStreetMap contributors); para producción requiere cuenta de ArcGIS o cambiar a un proveedor con API key. Paradas © OpenStreetMap contributors (ODbL). Tipografía Inter (SIL OFL), incluida en `assets/fonts/`. Trazos: OSRM sobre OpenStreetMap. La investigación de diseño está en [`docs/investigacion-diseno.md`](docs/investigacion-diseno.md) y la hizo Codex (`gpt-6-astra`).
