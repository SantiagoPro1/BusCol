# Estado de entrega — 9 de diciembre de 2026

## Dónde quedó el trabajo

La copia WPF está en `Desktop/Respaldo del disco/Farmacias ERP Monico`. Conserva el nombre y funcionamiento del programa original. El proyecto académico creado por Antigravity está separado en `%USERPROFILE%/FarmaciasERP-Observatorio`.

Para abrir el observatorio, ejecutar `presentar.bat`. El reporte imprimible está en `docs/reporte-final.pdf` y el guion en `docs/E4/guion_pitch_y_video.md`.

## Cierre técnico local

- Se descartaron los nombres y operadores libres de OSM en todas las capturas, capas y dataset derivados. Se mantienen categorías, coordenadas y referencias de origen para el análisis territorial.
- El benchmark compara las mismas entradas; mide pico RSS real también en Linux. Cinco corridas: 18.9 % menos tiempo diario, 18.0 % menos memoria Python; con histórico ampliado E3 es 10.4 % más lento. Ambos usan ventana de 30 días.
- La captura automática exige sello aprobado y publica su cobertura asociada.
- 21 pruebas aprobadas, cobertura 67.44 %, Ruff aprobado, sello local aprobado, cinco hashes del dataset comprobados. Tablero y botón de demo probados mediante Streamlit AppTest.
- La prueba de demo trabaja en una copia temporal; no ingresa registros institucionales ni modifica SQL Server.

## Pendientes que no equivalen a código terminado

1. Grabar el video de portafolio de dos minutos con el guion. No hay un video grabado ni una URL de video.
2. Revisar personalmente entrevista, reflexiones y registros de trabajo. No presentar texto generado como testimonio real ni horas verificadas.
3. Publicar en un repositorio elegido y habilitar el tablero público; este repositorio local no tiene remoto ni tags. No se modificó BusCol ni se crearon etiquetas que aparenten entregas históricas.
4. Ejecutar CI en GitHub y completar la auditoría de dependencias con acceso a su servicio. No se certifica seguridad de dependencias por el sello local.
5. Registrar los enlaces en la entrega escolar. Las fechas del PDF son las originales; no acreditan prórroga ni entrega realizada.

Santiago aclaró que no cursa con la maestra Isis. Se conserva la calidad como soporte técnico, sin asumir que deba entregar esa materia.

## Qué pide el PDF respecto al video

Se revisó `Downloads/proyecto 4434#.pdf`: página 22 solicita un video de dos minutos para portafolio, sin imponer guion, narrador ni formato. El guion propuesto es una ayuda de preparación. La página 34 exige un respaldo del flujo completo para el Demo Day; la duración sugerida de 60–90 segundos no es un requisito literal. Tener respaldo no penaliza; usarlo tras fallar la demo reduce ese criterio según la rúbrica.

## Alcance del producto

INEGI, clima y OSM son fuentes abiertas; demanda, dispensaciones y vales son simulados. Los indicadores estadísticos prueban el método sobre esa simulación, no exactitud predictiva en una farmacia real. El precio es una hipótesis comercial. El sello es una comprobación interna, no certificación de una institución externa.
