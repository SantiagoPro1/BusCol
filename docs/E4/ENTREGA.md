# Entrega E4 · BusCol: Demo Day, pitch y reporte final

**Entrega:** [E4] Trusted Data Lab: Demo Day, Pitch y Reporte Final (15 % de la Unidad 4)
**Equipo:** Joel Emiliano Salazar Figueroa (@EmiSalazarrrr) · Santiago García García (@SantiagoPro1)
**Etiqueta de Git:** `e4`
**Fecha:** 4 de diciembre de 2026

| Entregable | Dónde |
|---|---|
| Reporte técnico ejecutivo (reproducir y operar el pipeline, relatoría final y modelo de negocio) | [`docs/reporte-final.pdf`](../reporte-final.pdf) (fuente: [`reporte-final.html`](reporte-final.html)) |
| Guion del pitch de 7 min y preguntas probables | Reporte, §8 |
| Demo en vivo del observatorio, sin internet | `app/` + `presentar.bat` (reporte, §4.3) |
| Tag | `git checkout e4` |

## Cambios de esta etapa

- **App BusCol** (`app/`, Flutter web y móvil): mapa con camiones simulados, "¿Cómo llego?", paradas, empresas, reportes y panel de operación con la Capa Oro. 60 pruebas.
- **Sin internet:** mapa base propio desde OpenStreetMap (`app/tool/mapa_sin_conexion.py`) y build con `--no-web-resources-cdn`.
- **Rutas urbanas de TransCol separadas** en el proyecto hermano BusCol Urbano. BusCol ya no depende de esa API interna.
- **Piloto GPS con celulares** (`piloto/`, `app/docs/piloto-gps.md`) como plan B mientras llega el GPS de la concesionaria.

Pruebas: `python -m pytest tests -q` (20) y `cd app && flutter test` (60).
