# Entrevista con el sector — FarmaControl Observatorio (E0)

## Datos de la entrevista

| Campo | Registro |
|---|---|
| Persona entrevistada | Personal operativo del área de farmacia: recepción, acomodo, entrega y revisión de existencias. No se registra su nombre |
| Contexto | Primero se pidió la entrevista a la jefatura del área, que no respondió. Se realizó con personal operativo de farmacia |
| Fecha | 9 de diciembre de 2026 |
| Duración | Aproximadamente 18 minutos (marcas de tiempo de las notas) |
| Consentimiento | Verbal, al inicio: acepta participar y que se tomen notas. No se pidieron datos de pacientes |
| Entrevistadores | Equipo FarmaControl |
| Evidencia | Notas de la entrevista transcritas en la sección 4 |

## 1. Lo que aprendimos

1. **El problema más caro no es la falta de datos, es el retraso al registrarlos.** Cuando se acumula trabajo, se atienden primero las entregas y la captura queda pendiente. El archivo llegó a mostrar más unidades de las que había físicamente por una salida sin capturar. Esa diferencia hizo dudar de las existencias de otros medicamentos.
2. **La caducidad se controla por lote y hoy se revisa a mano.** Lo que más cuesta es tener una vista completa de lo que se acerca a caducar cuando hay varios lotes del mismo medicamento. Ya aplican "primero lo que caduca antes".
3. **La decisión de compra depende del consumo observado.** Se solicita según existencias, consumo observado y pedidos pendientes. Si el registro está desactualizado, primero hay que confirmar cantidades, y se puede pedir tarde o la cantidad equivocada. Esto valida que un pronóstico de consumo tiene valor, siempre que los datos de entrada sean confiables.
4. **Lo simple vale más que lo elaborado.** Registrar y consultar debe ser rápido. Los reportes elaborados pueden esperar, porque si capturar una salida toma mucho tiempo, los pendientes vuelven a acumularse.
5. **Las correcciones deben dejar rastro.** Si alguien captura una cantidad incorrecta, debe poder corregirse y verse qué cambió y por qué.
6. **No hay cifra de frecuencia de las diferencias.** La persona no sabe con qué frecuencia el registro no coincide con el inventario físico. Haría falta registrarlas.

## 2. Cómo cambió el observatorio

| Supuesto de la propuesta | Resultado | Ajuste |
|---|---|---|
| Los vales de desabasto se concentran en pocos grupos y en los cierres de mes | No se confirmó ni se descartó: la entrevista no habló de vales | Sigue siendo supuesto y se marca así en el reporte de inteligencia |
| La demanda tiene estacionalidad que hoy no se anticipa | Parcial: las solicitudes se basan en el consumo observado, sin pronóstico | El pronóstico de E1 se presenta como apoyo a la solicitud, no como sustituto de la revisión de existencias |
| El valor está en el pronóstico y los perfiles | El valor inmediato está en registrar una sola vez, en existencias confiables y en las alertas de caducidad por lote | La puerta de calidad (`dispensadas ≤ prescritas`, cuarentena con motivo) responde a la petición de trazabilidad de las correcciones. Las caducidades por lote se priorizan en la aplicación FarmaControl |
| Un tablero con reportes atrae al área | Los reportes muy elaborados tienen menos valor al inicio | El tablero deja primero las cifras clave y luego el detalle |

**Criterio de éxito propuesto por la persona entrevistada para un piloto:** probar con un grupo pequeño de medicamentos y considerarlo un éxito si (1) las cantidades coinciden en la revisión física, (2) la información se encuentra más rápido y (3) el registro cabe en la rutina de trabajo.

## 3. Guion utilizado

| # | Bloque | Preguntas principales |
|---|---|---|
| 1 | Presentación y consentimiento (min 0–2) | Propósito y aceptación. Actividades que realiza con medicamentos |
| 2 | Proceso actual (min 2–6) | Cómo registran entradas y salidas. Una recepción reciente. Cuándo se actualiza la hoja. Cómo consultan una existencia |
| 3 | Dificultades (min 6–11) | Principal dificultad. Un caso de diferencia entre registro y físico. Caducidades. Cómo deciden solicitar |
| 4 | Necesidades y propuesta (min 11–16) | Prioridad. Utilidad de FarmaControl. Qué vale menos. Datos a registrar. Obstáculos. Qué debe demostrar una primera versión |
| 5 | Cierre (min 16–18) | Cómo medir el éxito de una prueba. Qué no se preguntó. Posibilidad de retroalimentación |

## 4. Notas de la entrevista

### Presentación y consentimiento · minutos 0–2

**Entrevistador:** Buenos días. Gracias por su tiempo. Estamos desarrollando FarmaControl y queremos conocer cómo se realiza el control de medicamentos en el área de farmacia. Esta conversación es para validar supuestos del proyecto; no es una entrevista de trabajo ni un trámite. No necesitamos su nombre ni datos de pacientes. ¿Está de acuerdo en participar y en que tomemos notas?

**Persona entrevistada:** Sí, estoy de acuerdo.

**Entrevistador:** Nos interesa conocer su experiencia, incluyendo lo que funciona bien y lo que podría mejorar. ¿Qué actividades realiza relacionadas con los medicamentos?

**Persona entrevistada:** Apoyo en la recepción, el acomodo, la entrega y la revisión de existencias. También reviso que lo recibido coincida con la documentación y que los medicamentos estén en condiciones adecuadas.

### Proceso actual · minutos 2–6

**Entrevistador:** ¿Cómo registran las entradas y salidas de medicamentos?

**Persona entrevistada:** Trabajamos con formatos de registro y una hoja de cálculo. Anotamos las entradas y salidas, y después actualizamos las existencias.

**Entrevistador:** ¿Podría contarme cómo fue una recepción reciente?

**Persona entrevistada:** Primero revisamos la cantidad recibida y la comparamos con el documento de entrega. Después verificamos presentación, lote y caducidad. Finalmente acomodamos los medicamentos y registramos la entrada.

**Entrevistador:** ¿En qué momento se actualiza la hoja de cálculo?

**Persona entrevistada:** Procuramos hacerlo en el momento, pero si hay varias actividades pendientes puede quedar para después. En esos casos usamos el formato para no perder la información.

**Entrevistador:** Cuando necesitan saber cuánto hay de un medicamento, ¿qué hacen?

**Persona entrevistada:** Consultamos el registro. Si necesitamos confirmar una cantidad o vemos algo que no coincide, hacemos una revisión física.

**Entrevistador:** ¿Siempre necesitan revisar físicamente?

**Persona entrevistada:** No siempre. Depende de qué tan actualizado esté el registro y de si hubo movimientos recientes.

### Dificultades y experiencias · minutos 6–11

**Entrevistador:** ¿Cuál es la principal dificultad para mantener actualizado el inventario?

**Persona entrevistada:** Registrar todos los movimientos a tiempo. Cuando hay más trabajo, atendemos primero las entregas y luego completamos los registros. Eso puede generar pendientes.

**Entrevistador:** ¿Recuerda una ocasión en que el registro y la cantidad física fueran diferentes?

**Persona entrevistada:** Sí. En una revisión aparecían más unidades en el archivo que las que teníamos físicamente. Revisamos los formatos y encontramos una salida que todavía no se había capturado.

**Entrevistador:** ¿Cómo lo resolvieron y qué efecto tuvo?

**Persona entrevistada:** Actualizamos el registro después de comprobar el movimiento. Resolverlo tomó tiempo porque tuvimos que revisar documentos. La diferencia también nos hizo dudar de las existencias de otros medicamentos.

**Entrevistador:** ¿Con qué frecuencia ocurre?

**Persona entrevistada:** No tengo una cifra. No sucede con todos los movimientos, pero es más probable cuando se acumula trabajo. Para conocer la frecuencia tendríamos que llevar un registro de esas diferencias.

**Entrevistador:** ¿Cómo identifican los medicamentos próximos a caducar?

**Persona entrevistada:** Revisamos las fechas al recibirlos y hacemos revisiones de los que ya están almacenados. Procuramos acomodarlos para utilizar primero los que caducan antes.

**Entrevistador:** ¿Qué parte de ese proceso les cuesta más?

**Persona entrevistada:** Tener una vista completa de lo que se acerca a su caducidad. Revisar producto por producto lleva tiempo, especialmente cuando hay distintos lotes del mismo medicamento.

**Entrevistador:** ¿Cómo deciden cuándo solicitar más medicamentos?

**Persona entrevistada:** Revisamos las existencias y el consumo que hemos observado. También consideramos lo que está pendiente de recibir. Si el registro está desactualizado, tenemos que confirmar las cantidades antes de preparar la solicitud.

**Entrevistador:** ¿Qué consecuencias puede tener esa falta de información actualizada?

**Persona entrevistada:** Podemos tardar más en solicitar o pedir una cantidad que no corresponde a lo que necesitamos. Por eso la revisión previa es importante.

### Necesidades y propuesta · minutos 11–16

**Entrevistador:** De las dificultades que mencionó, ¿cuál sería la prioridad?

**Persona entrevistada:** Mantener las existencias actualizadas. Si esa información es confiable, facilita las consultas, las revisiones y las solicitudes.

**Entrevistador:** ¿Han intentado mejorar ese proceso?

**Persona entrevistada:** Hemos organizado mejor los formatos y procurado establecer momentos para actualizar el archivo. Ayuda, pero seguimos dependiendo de pasar información de un registro a otro.

**Entrevistador:** FarmaControl propone reunir las entradas, salidas y existencias en una herramienta, y facilitar la identificación de medicamentos próximos a caducar. ¿Qué utilidad tendría para ustedes?

**Persona entrevistada:** Sería útil registrar un movimiento una sola vez y que la existencia se actualizara automáticamente. También ayudaría consultar los medicamentos próximos a caducar sin revisar todo manualmente.

**Entrevistador:** ¿Qué parte de la propuesta tendría menos valor?

**Persona entrevistada:** Los reportes muy elaborados podrían esperar. Primero necesitaríamos que registrar y consultar fuera sencillo. Si capturar una salida toma demasiado tiempo, se volverían a acumular pendientes.

**Entrevistador:** ¿Qué información necesitarían registrar?

**Persona entrevistada:** El medicamento, la presentación, la cantidad y la fecha del movimiento. Para controlar caducidades también necesitaríamos distinguir los lotes. Habría que revisar qué otros datos exige nuestro procedimiento.

**Entrevistador:** ¿Qué obstáculos habría para utilizar la herramienta?

**Persona entrevistada:** Contar con equipo disponible, aprender a usarla y acordar quién registra cada movimiento. También tendríamos que cargar y revisar el inventario inicial.

**Entrevistador:** ¿Qué tendría que demostrar una primera versión para que valiera la pena probarla?

**Persona entrevistada:** Que podamos registrar entradas y salidas con facilidad, consultar las existencias y revisar caducidades por lote. La probaría primero con un grupo pequeño de medicamentos para comparar los resultados con el control actual.

### Cierre · minutos 16–18

**Entrevistador:** ¿Cómo sabrían si esa prueba dio buen resultado?

**Persona entrevistada:** Si las cantidades coinciden al hacer la revisión física, si encontramos la información más rápido y si el registro cabe en nuestra rutina de trabajo.

**Entrevistador:** ¿Hay algo importante que no hayamos preguntado?

**Persona entrevistada:** Sí, qué pasaría si alguien captura una cantidad incorrecta. Necesitaríamos corregirla y poder revisar qué cambió y por qué.

**Entrevistador:** ¿Sería posible recibir retroalimentación del área sobre un prototipo?

**Persona entrevistada:** Podría plantearse con la persona responsable del área para revisar la disponibilidad y las condiciones de una prueba.

**Entrevistador:** Muchas gracias. Sus comentarios nos ayudan a identificar qué debe resolver primero FarmaControl y qué aspectos necesitamos investigar con más detalle.
