# Cuarentena

Lo que `extractores/pipeline_e3.py` rechaza de Bronce, para revisarlo sin que contamine Plata ni Oro:

- `viajes/AAAA-MM-DD.csv`: filas rechazadas de ese día, con sus valores originales y la columna `motivo` (`fecha_invalida`, `numero_invalido`, `ruta_desconocida`, `tipo_incoherente`, `fecha_distinta_al_archivo`, `duracion_fuera_de_rango`, `retraso_fuera_de_rango`, `llegada_antes_de_salida`, `duplicado`, `fila_mal_formada`).
- `viajes/AAAA-MM-DD.archivo_rechazado.txt`: el archivo entero no se pudo usar (vacío, CSV mal formado o columnas faltantes).

Con los datos actuales no hay rechazos, por eso la carpeta está vacía. El resumen de cada corrida está en `data/oro/_ejecucion.json`.
