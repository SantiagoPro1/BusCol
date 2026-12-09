# Entrega E0 · Arranque — FarmaControl Observatorio

**Equipo:** Santiago García García (Data Engineer) · Joel Emiliano Salazar Figueroa (Data Statistician)
**Etiqueta:** `e0` · **Fecha de corte:** viernes 6 de noviembre de 2026 · **Tablero:** local con `presentar.bat` (la URL pública está pendiente)

## Resumen en tres líneas
1. **Pregunta:** ¿qué medicamentos se van a agotar, cuándo y en qué municipio de Colima? FarmaControl la responde para el área de farmacia y compras de una institución de salud o de una cadena regional.
2. **Captura:** cuatro fuentes llegan a la capa Bronce con bitácora de cada ejecución. Tres son abiertas y reales: INEGI INPC (287 meses), Open-Meteo (1,434 días) y OpenStreetMap (156 establecimientos). La cuarta es un simulador operativo de farmacia (`simulado=1`, sin datos personales) con 47 meses de historia.
3. **Calidad desde el día uno:** abrimos registros individuales de tiempo y defectos (PSP), la bitácora de captura y tres objetivos de calidad con meta numérica.

## Ingeniería de Datos

| Criterio de la rúbrica | Evidencia | Nota del equipo |
|---|---|---|
| Plan de recopilación (20) | [`propuesta.md` §4](propuesta.md#4-plan-de-recopilación) · [`docs/etica-datos.md`](../etica-datos.md) | Para cada fuente se documentan estructura, formato, frecuencia, método de acceso, `robots.txt` y términos de uso |
| Captura y serie histórica (25) | [`extractores/`](../../extractores/) · [`captura-bronce.yml`](../../.github/workflows/captura-bronce.yml) · [`historico_mensual.csv`](../../data/bronce/erp_simulado/historico_mensual.csv) | 4 fuentes con `ExtractorEtico` (robots.txt, User-Agent honesto, pausa ≥ 1.5 s). Serie de 47 meses (meta: 36) |

## Análisis Estadístico

| Criterio de la rúbrica | Evidencia | Nota del equipo |
|---|---|---|
| Pregunta y cliente (20) | [`propuesta.md` §1–2](propuesta.md) · [`entrevista.md`](entrevista.md) | Entrevista de 18 min con personal del área de farmacia (9-dic). Confirmó que el problema más caro es el registro atrasado de movimientos y el control de caducidades por lote |
| Preguntas analíticas (20) | [`propuesta.md` §3](propuesta.md#3-preguntas-analíticas) | Una pregunta medible por técnica: pronóstico (E1), factorial (E2) y multivariado (E3) |

## Calidad en los Sistemas de Información

| Criterio de la rúbrica | Evidencia | Nota del equipo |
|---|---|---|
| Arranque de calidad (15) | [`calidad/objetivos.md`](../../calidad/objetivos.md) · [`calidad/tiempo-*.csv`](../../calidad/) · [`calidad/defectos-*.csv`](../../calidad/) · [`data/bronce/bitacora.csv`](../../data/bronce/bitacora.csv) | Tres objetivos con meta: disponibilidad ≥ 95 %, completitud Oro ≥ 95 % y ≥ 70 % de defectos eliminados antes de pruebas |

## Issues de la entrega anterior
No aplica: E0 es la primera entrega.
