# Relatoría E2 · FarmaControl Observatorio
**Equipo:** Santiago García García · Joel Emiliano Salazar Figueroa · **Periodo:** 17 al 23 de noviembre de 2026

## 1. Qué nos propusimos
- Integrar una fuente geoespacial de farmacias y unidades médicas, sin datos personales y visible en el tablero.
- Encontrar con un experimento 2³ la configuración del pipeline que más reduce el tiempo de procesamiento y confirmarla con una corrida independiente.
- Evaluar el producto con ISO/IEC 25010 y los datos con ISO/IEC 25012, y pasar por la auditoría cruzada.

## 2. Qué hicimos

| Fecha | Quién | Qué | Tiempo neto (PSP) |
|---|---|---|---:|
| 18-nov | Santiago | Extractor Overpass con lista blanca, reproyección a EPSG:6369, buffer de 1 km, mapa Folium y linaje SHA-256 (`pipeline/e2_geoespacial.py`) | 2 h 30 min |
| 18-nov | Santiago | Defecto S-2: Folium rechazó el color `crimson` en los marcadores | 10 min |
| 19-nov | Joel | Revisión ISO/IEC 25010 y 25012 y auditoría con lista de comprobación | 2 h 25 min |
| 19-nov | Joel | Defecto J-2: la consulta Overpass podía traer `phone` y `email` | 18 min |
| 21-nov | Ambos | Experimentos 2³ (24 corridas), 3 × 3 (18 corridas) y matrices 2⁴ / 2⁴⁻¹ (`laboratorio/02_experimento_factorial_e2.py`) | sin registro PSP |

## 3. Qué decidimos y por qué
1. **Ruta ingeniería en lugar de ruta negocio.** No teníamos un cliente que pudiera correr una campaña en una semana. Medir el propio pipeline da una respuesta real y sirve como evidencia de eficiencia en ISO 25010. *Descartado:* simular respuestas de una campaña.
2. **Copia local de Bronce para el experimento.** Repetir 24 corridas contra Overpass habría saturado un servicio ajeno y metido ruido de red en la respuesta.
3. **Lista blanca de campos y no lista negra.** En OpenStreetMap cualquiera puede agregar etiquetas nuevas, así que solo guardamos los campos que necesitamos.

## 4. Qué salió mal y cómo lo corregimos

| Defecto | Fase introducido → eliminado | Corrección |
|---|---|---|
| S-2 · Color de marcador no soportado por Folium | código → revisión | Se cambió a `red` y se fijó la paleta |
| J-2 · Etiquetas `phone`/`email` en la consulta OSM | código → revisión | `CAMPOS_PERMITIDOS` y una prueba automática de cero datos personales |

La auditoría encontró después un **hallazgo crítico**: el nombre de una persona en la etiqueta `name` de un consultorio (AUD-01). La lista blanca no bastaba, porque el campo `name` puede contener nombres de médicos. Se corrigió quitando el texto libre de OSM en todas las capas (ver `calidad/auditoria_cruzada.md`).

## 5. Qué aprendimos
### Ingeniería de Datos
Un buffer de "1 km" en EPSG:4326 se mide en grados y no en metros. Hay que proyectar a UTM 13N (EPSG:6369) antes de medir distancias en Colima.
### Análisis Estadístico
Las interacciones importan: PyArrow es mucho más rápido con CSV que con Parquet en este volumen (motor × formato, p = 0.0002). Con un experimento de un factor a la vez no lo habríamos visto.
### Calidad en los Sistemas de Información
ISO/IEC 25012 separa las características inherentes de los datos (exactitud, completitud) de las que dependen del sistema (trazabilidad, portabilidad). El hash SHA-256 cubre las segundas, no las primeras.

## 6. Evidencias
- [`docs/E2/mapa_farmacias_colima.html`](E2/mapa_farmacias_colima.html) · [`data/oro/cobertura_farmacias_colima.csv`](../data/oro/cobertura_farmacias_colima.csv)
- [`laboratorio/resultados/e2_experimento.json`](../laboratorio/resultados/e2_experimento.json) · [`e2_experimento_interaccion.png`](../laboratorio/resultados/e2_experimento_interaccion.png)
- [`calidad/evaluacion_iso_25010_25012.md`](../calidad/evaluacion_iso_25010_25012.md) · [`calidad/auditoria_cruzada.md`](../calidad/auditoria_cruzada.md) · [`docs/etica-datos.md`](etica-datos.md)

## Uso de IA generativa
Usamos asistentes de código (Codex y Claude) para revisar los supuestos del ANOVA, buscar datos personales en las capturas y redactar. Las corridas y cifras salen de los scripts del repositorio.
