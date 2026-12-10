# Entrega E4 · Demo Day y reporte final — FarmaControl Observatorio

**Equipo:** Santiago García García · Joel Emiliano Salazar Figueroa
**Tablero público:** https://santiagopro1.github.io/FarmaControl/ · **Etiqueta:** `e4` · **Demo Day:** miércoles 2 de diciembre de 2026 · **Reporte final:** viernes 4 de diciembre de 2026

## Resumen en tres líneas
1. **De dónde salen los datos:** inflación (INEGI), clima (Open-Meteo) y red de farmacias (OpenStreetMap) son datos reales y abiertos. La operación de farmacia es simulada, sin datos personales y marcada `simulado=1`. Todo pasa por las capas Bronce → Plata → Oro con puerta de calidad.
2. **Cómo sabemos que es cierto:** SARIMA pronostica con 1.06 % de error en meses que no vio y con residuos verificados. El experimento 2³ prueba una mejora de 60.5 % confirmada en una corrida aparte. El MANOVA demuestra perfiles distintos por grupo terapéutico y municipio.
3. **Por qué confiar en el sistema:** puerta de calidad con cuarentena, 21 pruebas automáticas (67.4 % de cobertura), auditoría con 0 críticos abiertos y fiabilidad medida con bitácoras reales, incluida la que no llegó a la meta.

## Entregables

| Entregable (rúbrica E4) | Puntos | Ubicación | Estado |
|---|---:|---|---|
| Pitch de 7 min + 5 de preguntas | 20 + 10 | [`guion_pitch_y_video.md` §A](guion_pitch_y_video.md) | Guion listo. Ensayar con cronómetro |
| Demo en vivo | 20 | [`tablero/app.py`](../../tablero/app.py), pestaña 5 · [`presentar.bat`](../../presentar.bat) | Funciona localmente. Plan B en el guion §C |
| Reporte de inteligencia (2 páginas) | 20 | [`reporte_inteligencia.md`](reporte_inteligencia.md) | Tres hallazgos con su incertidumbre |
| Reporte técnico final y relatoría final | 20 | [`docs/reporte-final.pdf`](../reporte-final.pdf) (10 págs., fuente [`reporte-final.html`](reporte-final.html)) · [`reporte_tecnico_final.md`](reporte_tecnico_final.md) · [`docs/relatoria-final.md`](../relatoria-final.md) | Un tercero puede reproducirlo con los pasos del §5 |
| Modelo de negocio | 10 | [`modelo_negocio.md`](modelo_negocio.md) | Cliente, precio y costo de operación |
| Video de 2 minutos | — | [Video en Google Drive](https://drive.google.com/file/d/1GeJcO0wluPYqkTFotTV4zrD6sO_E7BM3/view) · guion en [`guion_pitch_y_video.md` §B](guion_pitch_y_video.md) | Entregado |
| Bono: Sello TDL | +5 | [`docs/E3/ENTREGA.md`](../E3/ENTREGA.md#solicitud-del-sello-tdl) | Condicionado a 14 días de bitácora |
| Bono: cliente real | +5 | Oficio de entrega-recepción firmado (FC/DS/001/2026) | Como no conseguimos cliente externo por la vía del proyecto, Santiago detectó la necesidad en IPECOL y lo platicamos con el C. Dante Magaña Ortiz, que aceptó ser cliente: recibió FarmaControl con el observatorio el 9-dic-2026 ([modelo de negocio](modelo_negocio.md#primer-cliente)). El oficio va anexo al reporte de los docentes y no se publica porque contiene firmas |

## Preparación de la defensa individual
[`guia-defensa.md`](guia-defensa.md): preguntas probables por materia, con respuestas y cifras del proyecto. Los notebooks ejecutados de [`laboratorio/`](../../laboratorio/) muestran cada paso del análisis.

## Cómo responde el observatorio a las tres preguntas del cliente

| Pregunta | Respuesta corta | Dónde se demuestra |
|---|---|---|
| ¿De dónde sacaste esos datos? | Tres fuentes abiertas reales y un simulador declarado, con ética y licencias documentadas | [`docs/etica-datos.md`](../etica-datos.md) · [`docs/E0/propuesta.md`](../E0/propuesta.md) |
| ¿Cómo sabes que es cierto? | Modelos elegidos por su error en datos no vistos, supuestos verificados y corrida de confirmación | [`docs/E1/ENTREGA.md`](../E1/ENTREGA.md) · [`docs/E2/ENTREGA.md`](../E2/ENTREGA.md) · [`docs/E3/ENTREGA.md`](../E3/ENTREGA.md) |
| ¿Por qué confiar en tu sistema? | Puertas de calidad, CI, auditoría cerrada y métricas medidas, no supuestas | [`calidad/`](../../calidad/) |

## Estado de la entrega
- Repositorio público con etiquetas `e0`–`e4` y docentes invitados como colaboradores.
- Tablero público: https://santiagopro1.github.io/FarmaControl/
- Video de portafolio: https://drive.google.com/file/d/1GeJcO0wluPYqkTFotTV4zrD6sO_E7BM3/view

## Issues de la entrega anterior
Sin issues de los docentes al 9 de diciembre de 2026.
