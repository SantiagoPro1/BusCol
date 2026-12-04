# BusCol Piloto (emisor para el camión)

App para el **celular que va en el camión** durante el piloto GPS. No tiene mapa: solo transmite la ubicación de la unidad al servidor del piloto (`app/tool/servidor_piloto.py` o Traccar), gastando lo mínimo de datos y batería. La app de pasajeros (`app/`) la muestra como **GPS real**.

## Cómo ahorra
- Solo manda una posición si el camión avanzó **30 m** (configurable) o dio vuelta; detenido, un "sigo aquí" cada 2 min.
- Cada envío es una URL corta (protocolo OsmAnd, el de Traccar Client): unos **300 bytes**. Un turno de 10 h gasta menos de 1 MB.
- **Sin señal no se pierde nada:** guarda las posiciones (hasta ~5 h) y las manda en orden al volver la conexión, aunque se cierre la app.
- GPS con filtro de 10 m y **fin de turno automático** (10 h por defecto).
- Contador de **datos usados hoy** y de lecturas ahorradas.

## Correr
```bash
python app/tool/servidor_piloto.py                 # en la PC (desde la raíz del repo)
cd piloto
flutter run -d chrome                              # web: deja la pestaña abierta y la pantalla encendida
flutter run                                        # Android: transmite con la pantalla apagada (notificación fija)
flutter test                                       # 12 pruebas: regla de ahorro, cola sin señal, identificador
```
En la primera pantalla: **Servidor** = `http://IP-DE-LA-PC:5055`, luego **elige la ruta** (Comala, Tecomán, Guadalajara…) y el **número de unidad**. La app arma el identificador `buscol-<ruta>-<unidad>` (p. ej. `buscol-comala-01`) y la app de pasajeros sabe sola en qué ruta va: solo hay que poner esa ruta en `"rutas"` de `app/assets/data/piloto.json`.

Guía completa del piloto: [`app/docs/piloto-gps.md`](../app/docs/piloto-gps.md).
