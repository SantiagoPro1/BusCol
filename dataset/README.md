# Dataset BusCol 1.0.0

Paradas de autobús, trazos de 8 rutas suburbanas desde la Central "Los Rojos" (Colima, México), cobertura de paradas por ruta y **viajes simulados** con su agregación de retrasos.

- **Ficha técnica (datasheet):** [`docs/E3/datasheet.md`](../docs/E3/datasheet.md)
- **Esquema, fuentes y hashes:** [`datapackage.json`](datapackage.json) (Frictionless Data Package) y [`diccionario_datos.csv`](diccionario_datos.csv)
- **Licencias:** ODbL 1.0 (derivado de OpenStreetMap) y CC BY 4.0 (simulado). Ver [`LICENSE.md`](LICENSE.md)
- **Integridad:** `sha256sum -c SHA256SUMS.txt`

| Archivo | Registros |
|---|---:|
| `viajes_simulados.csv` | 30,751 |
| `factores_retraso.csv` | 32 |
| `paradas_colima.csv` / `.geojson` | 161 |
| `rutas_suburbanas.geojson` | 8 |
| `cobertura_rutas_paradas.csv` | 8 |

> ⚠️ Los viajes son **simulados** (`simulado=1`): sirven para desarrollar y probar, no para evaluar el servicio real.

Para regenerarlo: `python extractores/pipeline_e3.py && python extractores/publicar_dataset.py`.
