# Plan SQA — Estructura IEEE 730 (Entrega E1)

**Proyecto:** FarmaControl Observatorio (Trusted Data Lab)  
**Equipo:** Joel Emiliano Salazar Figueroa · Santiago García García

## 1. Propósito y alcance
Asegurar la confiabilidad de los datos y la disponibilidad del pipeline de captura, limpieza estadística (Capa Plata), análisis (Capa Oro) y tablero público del observatorio farmacéutico, operando bajo el principio de **Cero PII** y **reproducibilidad en un clon limpio**.

## 2. Roles y responsabilidades (Independencia del revisor)
- **Data Engineer:** Santiago García García — extractores, puertas de calidad, capas Bronce/Plata/Oro e integración continua.
- **Data Statistician:** Joel Emiliano Salazar Figueroa — modelos de series de tiempo, diseño factorial y análisis multivariado.
- **Quality Lead (rotativo):** en cada entrega, un integrante revisa el código y evidencias del otro con listas de comprobación antes del etiquetado (`e0`–`e4`).

## 3. Estándares, requerimientos verificables y métricas

| ID | Requerimiento verificable | Método de comprobación |
|---|---|---|
| REQ-01 | La captura automática registra disponibilidad ≥ 95 % | Medido sobre `data/bronce/bitacora.csv` (`estado == 'ok'`) |
| REQ-02 | Ningún dato personal (PII) se persiste en Bronce, Plata, Oro o `dataset/` | Lista blanca en `farmacias_osm.py` y aserciones en `pytest` |
| REQ-03 | La puerta de calidad rechaza registros inválidos sin borrarlos en silencio | `pipeline/e1_limpieza.py` + `pipeline/e3_optimizado.py` escriben en `data/cuarentena/` |
| REQ-04 | Ningún secreto ni conexión privada SQL Server se expone en el repositorio | Escaneo automático en CI y verificación manual en `calidad/sello_tdl.py` |
| REQ-05 | Cualquier tercero reproduce Oro y pruebas sin credenciales privadas | `pip install -r requirements.txt && pytest` en clon limpio |

## 4. Fiabilidad y disponibilidad medidas (no supuestas)

**Fórmula:** A = MTBF / (MTBF + MTTR). La falla es una corrida con `estado = error`. La reparación dura desde esa falla hasta la siguiente corrida `ok` de la misma fuente.

### 4.1 Medición con 23 días de bitácora real (extractor Overpass)
El equipo cambió de proyecto al cierre del semestre y pasó del observatorio de transporte BusCol a FarmaControl. El extractor de Overpass/OpenStreetMap y su bitácora se heredaron de BusCol, así que su historial es la medición más larga disponible del mismo componente. Fuente: `BusCol/data/bronce/bitacora.csv`, fuente `paradas` (consulta Overpass), con copia en `calidad/evidencia/bitacora_buscol.csv`.

| Métrica | Valor medido |
|---|---:|
| Ventana | 12-nov-2026 a 04-dic-2026 (543.4 h, 23 días con corrida) |
| Corridas | 67 (62 `ok`, 5 `error`) |
| Tasa de éxito por ejecución | 92.54 % |
| Fallas | 4 × HTTP 502 Bad Gateway y 1 × respuesta JSON vacía |
| Tiempos de reparación | 9.96, 22.10, 12.00, 9.16 y 9.24 h |
| **MTTR** | **12.49 h** |
| **MTBF** | **96.19 h** |
| **Disponibilidad A** | **88.51 %** (meta ≥ 95 %: **no cumple**) |

**Acción correctiva:** como la disponibilidad no llegó a la meta y todas las fallas venían del servidor de Overpass, `extractores/farmacias_osm.py` agregó un servidor espejo (`overpass.kumi.systems`), reintentos con espera exponencial y respaldo de la última captura válida. Una caída del servidor principal ya no deja la corrida sin datos.

### 4.2 Medición en FarmaControl
La bitácora propia (`data/bronce/bitacora.csv`) empezó el 9 de diciembre de 2026: 4 de 4 corridas `ok` (INEGI, clima, OSM y simulador). Una sola jornada no basta para calcular MTBF. El flujo diario de `captura-bronce.yml` seguirá acumulando corridas para medir la disponibilidad de 14 días que pide el Sello TDL.

## 5. Seguridad del sistema de información
- **Confidencialidad:** Cero credenciales en el repositorio; `INEGI_TOKEN` es estrictamente opcional vía variable de entorno. Sin cadenas SQL Server ni archivos `.dpapi`.
- **Integridad:** Firmas SHA-256 deterministas sobre Bronce y `dataset/SHA256SUMS.txt`.
- **Disponibilidad:** Respaldo de datos crudos en Bronce (`data/bronce/`) y captura automatizada por GitHub Actions (`.github/workflows/captura-bronce.yml`).

## 6. Revisiones, pruebas, reporte de problemas y control de versiones
- **Pruebas:** `pytest` automatizado + verificación de `ruff` + `pip-audit`.
- **Reporte de problemas y acciones correctivas:** registros individuales PSP en `calidad/defectos-*.csv` y `calidad/tiempo-*.csv`.
- **Control de versiones y CI:** etiquetas por entrega (`e0`–`e4`) y flujo `.github/workflows/ci.yml` en cada `push`.

## 7. Riesgos
1. Caídas temporales (HTTP 502) de Overpass API → Mitigado con reintentos, espejo y respaldo ODbL en Bronce.
2. Mezcla de datos simulados con cifras reales → Mitigado con bandera `simulado=1` obligatoria en la puerta Pandera.
