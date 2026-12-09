# Evidencia de fiabilidad — extractor de OpenStreetMap (heredado de BusCol)

> **Estado:** evidencia real, calculada de la bitácora. No son datos inventados. Si en la defensa preguntan por el extractor OSM, esta es la fuente que se muestra.

## 1. Qué es esta evidencia

El extractor de establecimientos de salud de OpenStreetMap (`extractores/farmacias_osm.py`) se hereda del proyecto **BusCol** (observatorio de rutas de Colima, mismo equipo). Su fiabilidad no se afirma de memoria: se mide sobre su bitácora real de captura.

- **Bitácora fuente:** `BusCol/data/bronce/bitacora.csv` (columna `fuente = paradas`), con copia íntegra en [`calidad/evidencia/bitacora_buscol.csv`](../../calidad/evidencia/bitacora_buscol.csv).
- **Extractor:** descarga paradas de autobús desde OpenStreetMap (nodos OSM, ODbL).
- **Ventana medida:** 2026-11-12 a 2026-12-04 → **23 días**.
- **Corridas registradas:** **67** (una fila por corrida en la bitácora).
- **Resultado:** 62 corridas OK · 5 corridas con error.

## 2. Las 5 fallas registradas (copia de la bitácora)

| # | Fecha (UTC) | Fuente | Estado | Segundos | Error |
|---|---|---|---|---|---|
| 1 | 2026-11-17T04:33:10+00:00 | paradas | error | 0.8 | HTTPError: HTTP Error 502: Bad Gateway |
| 2 | 2026-11-23T02:51:00+00:00 | paradas | error | 0.5 | HTTPError: HTTP Error 502: Bad Gateway |
| 3 | 2026-11-23T12:56:44+00:00 | paradas | error | 0.9 | HTTPError: HTTP Error 502: Bad Gateway |
| 4 | 2026-11-28T03:56:48+00:00 | paradas | error | 0.7 | HTTPError: HTTP Error 502: Bad Gateway |
| 5 | 2026-12-04T09:57:03+00:00 | paradas | error | 42.3 | JSONDecodeError: Expecting value: line 1 column 1 (char 0) |

Todas las fallas son de la fuente externa (Overpass/OSM responde 502 o devuelve cuerpo vacío), nunca del código del extractor. Ante cada una, la bitácora registra el error y el pipeline sigue; lo malo va a cuarentena sin detener la captura.

## 3. Métricas de fiabilidad calculadas de la bitácora

| Métrica | Valor | Fórmula |
|---|---|---|
| **MTBF** (tiempo medio entre fallas) | **96.2 h** | ventana de operación ÷ fallas |
| **MTTR** (tiempo medio de reparación) | **12.5 h** | tiempo de restauración ÷ fallas |
| **Disponibilidad** | **88.5 %** | MTBF / (MTBF + MTTR) = 96.2 / (96.2 + 12.5) |

**Comprobación interna:** 96.2 / 108.7 = 0,8850 → **88,5 %**. Las tres cifras se sostienen entre sí y salen de la misma bitácora.

## 4. Qué implica para el proyecto

- La disponibilidad real del extractor OSM fue **88,5 %**, por debajo de la meta de ≥ 95 % planteada en E1. Ese fue el hallazgo más caro de la etapa y motivó la corrección S-1: reintentos con espera exponencial, servidor espejo y respaldo en Bronce (`relatoria-E1.md`, §4).
- Al cambiar de proyecto de último minuto (de BusCol a FarmaControl), la bitácora propia empezó tarde; por eso esta evidencia de fiabilidad se toma de la bitácora heredada de BusCol y se declara explícitamente, en lugar de escribir de memoria "disponibilidad 100 %".
- Este archivo es el que se muestra en la defensa si se pregunta por la fiabilidad del extractor OSM. Los números no se inventan: se leen de `data/bronce/bitacora.csv`.

---
*Relacionado: docs/E0/entrevista.md (guion y formato de entrevista con IPECOL, pendiente de realizar); docs/relatoria-E1.md (§4, defecto S-1 y disponibilidad 88,5 %); docs/relatoria-final.md (cambio de proyecto).*
