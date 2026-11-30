# Licencias del dataset BusCol

Este dataset combina datos de dos orígenes con licencias distintas. Cada archivo lleva la suya, también declarada en `datapackage.json`.

| Archivo | Licencia | Por qué |
|---|---|---|
| `paradas_colima.csv`, `paradas_colima.geojson` | [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) | Extraído de OpenStreetMap |
| `rutas_suburbanas.geojson` | [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) | Trazos de OSRM calculados sobre OpenStreetMap |
| `cobertura_rutas_paradas.csv` | [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/) | Base de datos derivada de OpenStreetMap (share-alike) |
| `viajes_simulados.csv` | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | Generado por el simulador propio de BusCol |
| `factores_retraso.csv` | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | Agregación de los viajes simulados |
| `diccionario_datos.csv`, `datapackage.json` | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | Documentación propia |

## Cómo citar

> Salazar Figueroa, J. E. y García García, S. (2026). *BusCol: rutas suburbanas desde la Central Los Rojos (Colima)*, versión 1.0.0 [conjunto de datos]. https://github.com/SantiagoPro1/BusCol. Paradas y trazos © OpenStreetMap contributors, ODbL.

## Condiciones

- **ODbL:** puedes usar, compartir y modificar estos archivos si atribuyes a "© OpenStreetMap contributors". Si redistribuyes una base de datos derivada de ellos, debe ir bajo ODbL (share-alike). Texto completo: https://opendatacommons.org/licenses/odbl/1-0/
- **CC BY 4.0:** puedes usar, compartir y modificar con atribución a los autores. Texto completo: https://creativecommons.org/licenses/by/4.0/legalcode.es

**Aviso:** los viajes son simulados (`simulado=1`) y no describen el servicio real. Ver los usos no recomendados en `docs/E3/datasheet.md`.
