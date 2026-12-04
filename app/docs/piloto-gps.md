# Piloto GPS con celulares Android

Plan B mientras la concesionaria no comparta el GPS de sus unidades: un celular Android viaja en el camión y manda su posición. La app de BusCol muestra **GPS real en las rutas del piloto** y sigue **simulando las demás**, con el aviso "Piloto GPS" visible.

```
Celular en el camión              Servidor (laptop o Traccar)          App BusCol
Traccar Client  ──── :5055 ────▶  recibe y guarda posiciones   ◀── :8082 ── lee /api/positions
(cada 10 s)                       data/bronce/gps_piloto/*.csv           cada 10 s
```

## 1. Qué necesitan

| Cosa | Para qué | Notas |
|---|---|---|
| 1–2 celulares Android (pueden ser usados) | Van en el camión y mandan la ubicación | Android 8 o superior, con GPS |
| Chip con datos | Que el celular mande su posición | Unos MB al día: cada posición pesa menos de 1 KB |
| Cargador de 12 V a USB | El GPS gasta batería | Que vaya conectado todo el recorrido |
| Permiso por escrito de la concesionaria | Ética y legalidad | Ver la sección 6 |
| Una PC o servidor | Recibe las posiciones | Laptop para pruebas o Traccar para la calle |

## 2. Opción A: prueba rápida en la escuela (sin instalar nada)

Sirve para la demo en clase o para probar los celulares en el salón.

1. Conecta la laptop y los celulares a **la misma red Wi-Fi** (o comparte datos del celular a la laptop).
2. En la raíz del repo:
   ```bash
   python app/tool/servidor_piloto.py
   ```
   Imprime la IP de la laptop, por ejemplo `http://10.180.39.147:5055`.
   Para probar sin celulares, agrega un "celular" falso que recorre la ruta real:
   ```bash
   python app/tool/servidor_piloto.py --simular comala:buscol-comala-01
   ```
3. En cada celular instala **Traccar Client** (gratis, Play Store) y configura (sección 4) con `Server URL = http://IP-DE-LA-LAPTOP:5055`.
4. Corre la app apuntando al servidor:
   ```bash
   cd app
   flutter run -d chrome --dart-define=TRACCAR_URL=http://localhost:8082
   # en un celular con la app instalada: usa la IP de la laptop en vez de localhost
   ```

Este servidor no tiene usuarios ni contraseña: **úsalo solo en red local**.

## 3. Opción B: piloto en la calle con Traccar

Para que los celulares manden su posición desde la calle, el servidor tiene que ser accesible por Internet.

1. **Instala Traccar** (gratis, de código abierto) en una PC encendida o en un servidor virtual. Descárgalo de [traccar.org/download](https://www.traccar.org/download/). En Windows hay instalador y en Linux, un script.
2. Abre los puertos **5055** (recibe los celulares) y **8082** (la API y el panel web). Si la PC está en casa, configura la redirección de puertos en el módem. Lo más sencillo es un servidor virtual barato con IP pública.
3. Entra a `http://SERVIDOR:8082`, crea una cuenta y da de alta un **dispositivo** por celular. El *identificador* debe ser igual al de `piloto.json`, por ejemplo `buscol-comala-01`.
4. Crea un **usuario de solo lectura** para la app y genera un *token* en su perfil.
5. Para que la versión web de la app pueda leer la API, agrega en `conf/traccar.xml`:
   ```xml
   <entry key='web.origin'>*</entry>
   ```
6. Corre la app:
   ```bash
   flutter run --dart-define=TRACCAR_URL=https://tu-servidor:8082 --dart-define=TRACCAR_TOKEN=el-token
   ```

> Traccar tiene servidores de demostración públicos, pero **cualquiera puede ver esos datos**. Úsalos solo para probar, nunca en el piloto real.

## 4. Configurar Traccar Client en el celular

| Opción | Valor |
|---|---|
| Device identifier | `buscol-comala-01` (uno distinto por celular, igual que en `piloto.json`) |
| Server URL | `http://IP:5055` (opción A) o `http://tu-servidor:5055` (opción B) |
| Location accuracy | High |
| Frequency | 10 (segundos) |
| Offline buffering | Activado (guarda posiciones si se va la señal) |
| Wake lock | Activado |

En Android, además:
- Permiso de ubicación **"Permitir todo el tiempo"**.
- **Quitar la optimización de batería** para Traccar Client (Ajustes → Batería), o Android lo apaga.
- Celular conectado al cargador y fijo en un lugar con vista al cielo, por ejemplo junto al parabrisas.

## 5. ¿Cómo sabe la app qué ruta es cada celular?

Con la app **BusCol Piloto** (carpeta `piloto/`), en el celular se elige **la ruta y el número de unidad** de una lista. La app arma sola el identificador **`buscol-<ruta>-<unidad>`** (p. ej. `buscol-comala-01`) y muestra en grande "Ruta Comala · Unidad 01" para que el chofer lo confirme.

La app de pasajeros lee la ruta **del propio identificador**: solo hay que decirle qué rutas están en el piloto, en `app/assets/data/piloto.json`:

```json
{ "activo": false, "servidor": "http://localhost:8082", "intervalo_s": 10,
  "rutas": ["comala"], "dispositivos": [] }
```

- En las rutas de `rutas` la app **solo** muestra camiones reales; las demás siguen simuladas.
- Cualquier celular `buscol-comala-NN` aparece como un camión de Comala; no hay que dar de alta cada uno.
- `dispositivos` es solo para celulares con otro identificador (p. ej. Traccar Client): `{"uniqueId": "...", "ruta": "comala", "unidad": "COM-07"}`.
- El piloto se activa con `--dart-define=TRACCAR_URL=...` o con `"activo": true`.

Qué calcula la app con cada posición: avance sobre el trazo, **sentido** (ida/regreso), **fuera de ruta** (> 300 m del trazo, en gris) y **sin señal** (> 3 min sin reportar, desaparece). La llegada estimada usa la duración típica de la ruta en esa franja horaria (capa Oro).

## 6. Ética y legalidad (agregar a `docs/etica-datos.md`)

- **Permiso por escrito** de la concesionaria antes de subir un celular a sus unidades.
- Se rastrea **la unidad, no a la persona**: los identificadores son `buscol-comala-01`, nunca el nombre del chofer.
- Solo **en horario de servicio**: el celular se apaga al terminar el turno.
- **Aviso visible** en el camión: "Esta unidad participa en un piloto de ubicación en tiempo real (proyecto escolar)".
- La bitácora `data/bronce/gps_piloto/` contiene posiciones de vehículos, no datos personales. Aun así, no publiquen horarios de turnos por chofer.

## 7. Qué hacer con los datos (E3)

`servidor_piloto.py` guarda cada posición en `data/bronce/gps_piloto/posiciones_AAAA-MM-DD.csv` (`ts_utc, dispositivo, lat, lon, velocidad_kmh, rumbo, origen`). Con Traccar se exportan desde su panel o su API (`/api/reports/route`).

Ideas para el análisis:
- **Real contra simulado:** compara la duración real de cada viaje contra `gps_simulado.py` y ajusta el simulador.
- **Velocidad por tramo:** encuentra dónde se atoran los camiones (cruceros, escuelas, mercado).
- **Precisión de la llegada estimada:** guarda lo que la app predijo y compáralo con la hora real de paso por cada parada.

## 8. Checklist del día del piloto

- [ ] Permiso de la concesionaria y aviso pegado en la unidad
- [ ] Celulares cargados, con datos y Traccar Client en "Service status: on"
- [ ] El servidor recibe posiciones (en el panel de Traccar o en la consola de `servidor_piloto.py`)
- [ ] La app muestra "Piloto GPS" y el camión con punto verde en la ruta correcta
- [ ] Al final del día: respaldo de la bitácora y celulares apagados
