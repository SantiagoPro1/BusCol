# Solicitudes de datos y permisos — BusCol

Resultado de la investigación de páginas y servicios públicos (26–27 nov 2026), con el mismo método de las prácticas de la materia (páginas públicas, `robots.txt` respetado, pocas peticiones espaciadas, `User-Agent` identificable y atribución visible).

## 1. Lo que sí se pudo implementar: API pública de TransCol (solo urbano)

El mapa de `transcol.com.mx` consume una API **sin autenticación**:

```
GET https://transcolapi.hmhsistemas.com.mx/getrutas?region=N
```

| Región | Cobertura | Rutas | Resultado |
|---|---|---|---|
| `1` | Colima–Villa de Álvarez | 17 | ✅ 200 |
| `5` | Manzanillo | 8 | ✅ 200 |
| `0`, `2`, `3`, `4`, `6` | Tecomán y otras | — | ❌ HTTP 500 |

Cada ruta trae `id`, `nombre`, `bases` (paradas con `lat`/`lng`) y `trazo` (polyline de Google, precisión 1e-5). La respuesta incluye `access-control-allow-origin: *` y no pide token, sesión ni clave.

- `https://www.transcol.com.mx/robots.txt` → `Allow: /` para todos los agentes.
- `https://transcolapi.hmhsistemas.com.mx/robots.txt` → 404 (el host no publica directivas).
- Consumo: **una petición diaria por región**, con `User-Agent: BusCol/1.0 (proyecto escolar; github.com/SantiagoPro1/BusCol)`.

Implementación en el repo:

```bash
python extractores/transcol.py          # Bronce: data/bronce/transcol/<region>/<AAAA-MM-DD>.json
python app/tool/transcol_urbanas.py     # app/assets/data/urbanas.json (25 rutas)
python -m pytest tests/test_transcol.py # pruebas sin red
```

`urbanas.json` es una capa **informativa**: trazo y paradas, sin seguimiento en vivo. TransCol no publica frecuencia (`cada_min` queda en `null`, no se inventa) ni la ubicación de las unidades.

> Esta API es distinta de la API privada de administración de Colimaps (`app.colimaps.com`, login de Django), que **no** se usó ni se va a usar. La de TransCol es la misma que sirve su mapa público y no requiere credenciales.

## 2. Lo que no existe públicamente: rutas suburbanas

Las rutas suburbanas (Los Rojos/El Manchón, Nuevo Horizonte, Comala, Coquimatlán, Pueblo Juárez, etc.) **no están** en `getrutas`. La API es exclusivamente urbana. Búsqueda realizada:

| Fuente | Qué se encontró | Conclusión |
|---|---|---|
| transcolapi (regiones 0–6) | Solo `1` y `5` responden; el resto da 500 | No hay región suburbana |
| Subsemov — "Mapas de rutas" (`col.gob.mx/Portal/detalle/contenido/OTIyNw`) | Contenido genérico, enlaces rotos | Sin trazos ni paradas |
| Subsemov — "Rol único" (`.../NjE4Nw`) | Página genérica | Sin padrón operativo |
| `colimaps.com` / `app.colimaps.com` | Sitio comercial; la app es un admin de Django con login | Sin API pública |
| Los Rojos / Nuevo Horizonte | Sin API ni rastreador público | Sin GPS en vivo |
| Periódico Oficial `25042026/sup02/226042501.pdf` | Tarifas Comala/Coquimatlán ($16, 50 % de descuento) | Solo tarifa, sin rutas ni unidades |

Tampoco hay GTFS público. El archivo que alimenta Google Maps desde 2023 lo tiene la Subsecretaría de Movilidad.

**Decisión:** no se reverse-engineera la APK de TransCol, no se usan endpoints de administración y no se inventan trazos suburbanos. `app/assets/data/red.json` sigue siendo el catálogo suburbano/foráneo con su campo `certeza`, y las rutas sin dato quedan como "horario por confirmar".

## 3. Ruta correcta para obtener los suburbanos

1. **Subsecretaría de Movilidad** — pedir el GTFS (routes, stops, trips, stop_times, shapes), incluido el suburbano si existe. Es la vía con más probabilidad de éxito y la única que da datos oficiales completos.
2. **Concesionarias** (Los Rojos, Nuevo Horizonte, cooperativas de Comala/Coquimatlán/Pueblo Juárez) — pedir acceso de solo lectura a su GPS o una exportación de horarios.
3. Mientras no haya respuesta: mantener el catálogo `red.json`, las tarifas fechadas y el GPS simulado marcado `simulado=1`.

Con el GTFS en mano: `python app/tool/importar_gtfs.py ruta/al/gtfs.zip --fuente "Subsecretaría de Movilidad de Colima, 2026"`.

---

## 4. Solicitud 1 — Subsecretaría de Movilidad: archivo GTFS

**Para:** Subsecretaría de Movilidad del Gobierno del Estado de Colima (oficialía de partes, o por la Plataforma Nacional de Transparencia si no responden).

> **Asunto:** Solicitud de datos GTFS de transporte público urbano y suburbano para proyecto académico
>
> Buen día. Somos estudiantes del Instituto Tecnológico de Colima y desarrollamos BusCol, un observatorio académico de tiempos de recorrido del transporte público de Colima.
>
> En marzo de 2023 el Gobierno del Estado anunció que las rutas, paradas y horarios del transporte urbano de Colima, Villa de Álvarez y Manzanillo están disponibles en Google Maps. Esa publicación se hace con un archivo en formato GTFS. Solicitamos, de forma respetuosa, una copia de ese archivo GTFS y, si existe, el de las rutas suburbanas (Los Rojos/El Manchón, Comala, Coquimatlán, Pueblo Juárez y demás), para mostrar las rutas oficiales en nuestro prototipo con la atribución correspondiente.
>
> El uso es académico y sin fines de lucro. Con gusto compartimos con la Subsecretaría el prototipo y los resultados del análisis.
>
> Atentamente, Santiago García García y Joel Emiliano Salazar Figueroa.

> Alternativa por transparencia: solicitud en https://www.plataformadetransparencia.org.mx/ dirigida al Gobierno del Estado de Colima pidiendo "el archivo GTFS (routes, stops, trips, stop_times, shapes) del transporte público urbano y suburbano entregado a Google".

## 5. Solicitud 2 — HMH Sistemas (TransCol): confirmación de uso y datos de unidades

**Para:** HMH Sistemas S.A. de C.V. (el correo de contacto aparece en la ficha de TransCol en Google Play).

> **Asunto:** Confirmación de uso académico de la API pública de TransCol
>
> Buen día. Somos estudiantes del Instituto Tecnológico de Colima y desarrollamos BusCol, un prototipo académico de información para pasajeros del transporte de Colima.
>
> Estamos usando la API pública `getrutas` que alimenta el mapa de transcol.com.mx para mostrar los trazos y paradas de las rutas urbanas, con una consulta diaria, atribución visible y sin fines de lucro. ¿Nos confirman que ese uso es aceptable y si existe un acceso de solo lectura a la ubicación de las unidades o a las frecuencias? Aceptamos las condiciones que nos indiquen (frecuencia de consulta, atribución, no comercialización).
>
> Atentamente, Santiago García García y Joel Emiliano Salazar Figueroa.

## 6. Solicitud 3 — Empresas de autobuses: permiso para usar sus fotos oficiales

**Para:** área de comunicación o atención a clientes de cada empresa (Los Rojos, Nuevo Horizonte, Flecha Amarilla, Rápidos de Colima, ETN, Primera Plus, Autovías/La Línea, Sur de Jalisco).

> **Asunto:** Permiso para usar una fotografía de sus unidades en un proyecto académico
>
> Buen día. Somos estudiantes del Instituto Tecnológico de Colima. En nuestro prototipo BusCol mostramos qué empresa cubre cada ruta desde Colima. ¿Nos autorizan a usar una fotografía oficial de sus unidades (o nos comparten una), con el crédito que nos indiquen? El uso es académico y se retirará si así lo solicitan.

Con permiso, la foto va en `app/assets/images/empresas/<empresa>.jpg` y el crédito en `red.json` (`"foto_credito"`). Mientras tanto, la app usa una ilustración con los colores de cada empresa, o fotos tomadas por el equipo en vía pública.
