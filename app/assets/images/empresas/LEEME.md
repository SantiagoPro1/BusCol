# Fotos de las empresas

Guarda aquí una foto por empresa con el **id** de `assets/data/red.json`:

    los_rojos.jpg  nuevo_horizonte.jpg  flecha_amarilla.jpg  rapidos_colima.jpg
    etn.jpg  primera_plus.jpg  autovias_linea.jpg  sur_de_jalisco.jpg  ...

La app la muestra sola; si no hay foto, dibuja una ilustración con los colores de la empresa.

- Tomen sus propias fotos (camiones en vía pública, en Los Rojos o la Foránea), de lado y sin personas
  reconocibles. Formato horizontal, ~1200 px de ancho, JPG.
- Para dar crédito, agrega en `red.json` a la empresa: `"foto_credito": "Foto: Nombre, 2026"`.
- No uses fotos de los sitios de las empresas ni de la prensa: tienen derechos de autor.

Después de agregar fotos: `flutter build web` (o `flutter run`) para que se incluyan.
