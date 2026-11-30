# Relatoría de etapa: Entrega E3

**Proyecto:** BusCol: observatorio de rutas suburbanas de Colima
**Unidad:** Unidad 4, Trusted Data Lab: Capa Oro, optimización y dataset publicado
**Equipo:** Joel Emiliano Salazar Figueroa (@EmiSalazarrrr) · Santiago García García (@SantiagoPro1)
**Fecha:** 29 de noviembre de 2026

---

## 1. Objetivo de la etapa

Con el pipeline de E2 funcionando y trazable, la etapa pedía dos cosas:

1. **Optimizarlo con mejoras medibles** en tiempo, memoria y errores. La medición tenía que ser formal: antes contra después, con los mismos datos y en el mismo equipo.
2. **Publicar el dataset curado** para que lo use alguien fuera del equipo, con licencia abierta y una ficha técnica estándar.

---

## 2. Cómo trabajamos

### 2.1 Primero medir, después optimizar

Antes de cambiar código corrimos la E2 tal cual y perfilamos cada etapa. Encontramos tres cosas que no esperábamos:

- **Casi todo el tiempo de una corrida no era el pipeline.** Unos 2.5 s de los ~3.2 s se iban en arrancar Python e inicializar librerías: la base de proyecciones de pyproj y el motor de Parquet. Eso es igual en E2 y E3, así que el benchmark lo separa: inicializa las librerías antes de medir y reporta el proceso completo aparte.
- **El propio medidor deformaba los resultados.** Con `tracemalloc` activo y un hilo muestreando la memoria cada 2 ms, la E3 parecía 4 veces más lenta de lo que era. Ahora el tiempo y el pico de RSS (`peak_wset` del sistema operativo) se miden sin instrumentar, y `tracemalloc` corre en una pasada aparte.
- **El antivirus de Windows** revisa cada archivo recién copiado la primera vez que se abre. Sin "recorrer" las copias antes de medir, esa revisión contaba como tiempo del pipeline.

### 2.2 Las optimizaciones que sí funcionaron (y las que no)

| Intento | Resultado | Decisión |
|---|---|---|
| `pd.to_datetime(format="ISO8601")` con zona horaria | En Windows cae a un analizador lento (0.23 s por columna con 30 mil filas) | Se quitó |
| Separar la zona y convertir el resto con pandas | ~4× más rápido, pero seguía siendo Python por fila | Intermedio |
| **Todo en Arrow (C++):** `strptime` con dos formatos estrictos y resta del desfase | La validación completa en C++ | **Se quedó** |
| `pd.read_csv` archivo por archivo | 0.69 s para 121 archivos | Se quitó |
| **Lector CSV de Arrow** y una sola conversión a pandas | 0.29 s | **Se quedó** |
| Validar día por día en Arrow | 7.4 s en frío: Arrow cobra por llamada, y eran 45 llamadas × 121 días | Se quitó; se valida **por lotes de un mes** |
| Plata en un solo Parquet o particionada por mes | Cada día nuevo obligaba a reescribir un mes entero, y el pico de RSS subía +40 MB | Se quitó; **una partición por día** |
| Administrador de memoria mimalloc de Arrow (por omisión) | Reserva bloques y no los devuelve: 13.6 MB de pico | **Administrador del sistema:** 6.1 MB |
| Convertir categorías a texto y de vuelta al leer Plata | Un objeto Python por fila | **Leer solo las columnas necesarias, como diccionario** |

El resultado final se mide en [docs/E3/optimizacion.md](E3/optimizacion.md). Con 10× camiones, la corrida diaria tarda −49 % y usa −41 % de RSS y −65 % de memoria Python.

### 2.3 Reducción de errores: probarlo rompiendo Bronce a propósito

No bastaba con decir "ahora valida". Escribimos 9 fallas realistas y se las inyectamos a los dos pipelines: archivo vacío, columna faltante, fila con un campo de más, fechas imposibles, duplicados, duración negativa, retraso absurdo, ruta inexistente y captura de paradas cortada. La E2:

- se cayó en 2;
- en las otras 7 terminó **sin avisar** y metió 327 registros malos en Oro.

El caso más grave fue la fila con un campo de más. pandas no da error: usa la primera columna como índice y recorre las demás, y alteró 84 de las combinaciones de Oro. La E3 aísla las 9 fallas, manda lo malo a `data/cuarentena/` con su motivo y deja intacto lo demás.

---

## 3. Decisiones de diseño

1. **Incremental con un manifiesto tipo Git.** Se guarda tamaño, fecha de modificación y SHA-256 de cada archivo de Bronce. Si tamaño y fecha no cambian se reutiliza el hash; si cambian, se recalcula. Así un `git checkout`, que toca la fecha pero no el contenido, no dispara reprocesos.
2. **Linaje que no depende del reloj.** En E2, cada corrida cambiaba los hashes porque incluían la hora, y por lo mismo nadie podía verificarlos. En E3 la firma depende solo del contenido de Bronce y las pruebas la recalculan. La hora de la corrida se guarda aparte, en `_ejecucion.json`.
3. **Mismo resultado que E2.** La optimización no debía cambiar las respuestas. Una prueba compara las 32 combinaciones de factores y las 8 coberturas contra la E2.
4. **Dos licencias, no una.** Lo derivado de OpenStreetMap debe seguir en ODbL por su cláusula share-alike; lo que generamos nosotros va en CC BY 4.0. Cada archivo declara la suya en `datapackage.json`.
5. **Frictionless Data Package** como descriptor. Es un estándar abierto que leen herramientas como `frictionless validate` o CKAN, e incluye esquema, fuentes, bytes y SHA-256 de cada archivo.

---

## 4. Lo que aprendimos

1. **Medir mal es peor que no medir.** Nuestra primera tabla mostraba a la E3 4 veces más lenta, y era culpa del medidor. Si la hubiéramos creído, habríamos "optimizado" lo que no era.
2. **Optimizar para el tamaño que viene, no solo para el actual.** Con 250 viajes al día casi todo es costo fijo y la diferencia es chica. Lo que justifica el diseño es la escala: cuando llegue el GPS real, más unidades y más días, el costo de la E2 crece con toda su ventana y el de la E3 solo con lo nuevo. Por eso el benchmark incluye el escenario de 10×.
3. **Decir lo que no mejoró.** La reconstrucción completa es más lenta en E3 porque hace más trabajo y escribe más archivos. Lo dejamos escrito en la ficha de entrega en lugar de esconderlo.
4. **Un dataset abierto necesita advertencias.** Lo más importante de la ficha técnica es la sección de usos no recomendados. Los viajes son simulados, y alguien podría usarlos para "calificar" a una concesionaria si no se dice claro.

---

## 5. Próximos pasos

- Convenio con una concesionaria para recibir GPS real. Se publicaría como dataset 2.0.0 con `simulado=0` y revisión de privacidad.
- Correr `pipeline_e3.py` en GitHub Actions después de cada captura, para que Oro y `dataset/` se actualicen solos.
- Conectar el tablero y la app (`app/`) a la Capa Oro publicada.
