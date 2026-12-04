"""Servidor mínimo para el piloto GPS de BusCol (alternativa ligera a instalar Traccar).

Hace dos cosas, igual que Traccar, para que la app no note la diferencia:
  - Puerto 5055: recibe posiciones de celulares con la app "Traccar Client" (protocolo OsmAnd).
  - Puerto 8082: expone GET /api/devices y GET /api/positions (misma forma que la API de Traccar).
Además guarda cada posición en data/bronce/gps_piloto/posiciones_AAAA-MM-DD.csv (capa Bronce).

Uso (desde la raíz del repo):
  python app/tool/servidor_piloto.py                         # espera celulares reales
  python app/tool/servidor_piloto.py --simular comala:buscol-comala-01
                                                             # + un "celular" falso recorriendo Comala
Luego corre la app con:  flutter run -d chrome --dart-define=TRACCAR_URL=http://localhost:8082
En el celular (Traccar Client): Server URL = http://IP-DE-ESTA-PC:5055 , Device identifier = buscol-comala-01

Solo para pruebas en red local: no tiene usuarios ni contraseña. Para el piloto en la calle
usa Traccar (ver app/docs/piloto-gps.md).
"""
import argparse, csv, datetime as dt, json, math, socket, threading, time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, urlparse

RAIZ = Path(__file__).resolve().parents[2]
RUTAS = RAIZ / "app" / "assets" / "data" / "rutas.json"
BITACORA = RAIZ / "data" / "bronce" / "gps_piloto"  # capa Bronce, como las demás fuentes

dispositivos: dict[str, int] = {}          # uniqueId -> id numérico
posiciones: dict[str, dict] = {}            # uniqueId -> última posición (formato Traccar)
candado = threading.Lock()


def registrar(uid: str, lat: float, lon: float, ts: dt.datetime, velocidad_kmh=0.0, rumbo=0.0, origen="celular"):
    with candado:
        if uid not in dispositivos:
            dispositivos[uid] = len(dispositivos) + 1
            print(f"  nuevo dispositivo: {uid}")
        posiciones[uid] = {
            "id": int(time.time() * 1000), "deviceId": dispositivos[uid],
            "fixTime": ts.astimezone(dt.timezone.utc).isoformat(timespec="seconds"),
            "latitude": lat, "longitude": lon, "speed": velocidad_kmh / 1.852, "course": rumbo, "valid": True,
        }
    BITACORA.mkdir(parents=True, exist_ok=True)
    archivo = BITACORA / f"posiciones_{ts.astimezone(dt.timezone.utc):%Y-%m-%d}.csv"
    nuevo = not archivo.exists()
    with archivo.open("a", newline="", encoding="utf-8") as f:
        w = csv.writer(f)
        if nuevo:
            w.writerow(["ts_utc", "dispositivo", "lat", "lon", "velocidad_kmh", "rumbo", "origen"])
        w.writerow([ts.astimezone(dt.timezone.utc).isoformat(timespec="seconds"), uid, lat, lon, round(velocidad_kmh, 1), rumbo, origen])


class Receptor(BaseHTTPRequestHandler):
    """Protocolo OsmAnd de Traccar Client: parámetros en la URL o JSON en el cuerpo."""

    def _procesar(self):
        q = {k: v[0] for k, v in parse_qs(urlparse(self.path).query).items()}
        largo = int(self.headers.get("Content-Length") or 0)
        cuerpo = self.rfile.read(largo) if largo else b""
        if cuerpo and "json" in (self.headers.get("Content-Type") or ""):
            j = json.loads(cuerpo)  # Traccar Client nuevo: {"device_id", "location": {"coords": {...}, "timestamp"}}
            c = j["location"]["coords"]
            uid, lat, lon = j["device_id"], c["latitude"], c["longitude"]
            vel = max(0.0, (c.get("speed") or 0) * 3.6)  # m/s -> km/h
            rumbo = c.get("heading") or 0
            ts = dt.datetime.fromisoformat(j["location"]["timestamp"].replace("Z", "+00:00"))
        else:
            if cuerpo:
                q.update({k: v[0] for k, v in parse_qs(cuerpo.decode()).items()})
            uid, lat, lon = q["id"], float(q["lat"]), float(q["lon"])
            vel = float(q.get("speed", 0)) * 1.852  # OsmAnd manda nudos
            rumbo = float(q.get("bearing", 0))
            t = q.get("timestamp")
            ts = (dt.datetime.fromtimestamp(float(t), dt.timezone.utc) if t and t.replace(".", "").isdigit()
                  else dt.datetime.fromisoformat(t.replace("Z", "+00:00")) if t else dt.datetime.now(dt.timezone.utc))
        registrar(uid, float(lat), float(lon), ts, vel, rumbo)
        self._responder(200, b"ok")

    def _responder(self, codigo, cuerpo=b""):
        self.send_response(codigo)
        # La app "BusCol Piloto" en el navegador corre en otro puerto: se permite el acceso (CORS).
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Content-Length", str(len(cuerpo)))
        self.end_headers()
        self.wfile.write(cuerpo)

    def do_GET(self):
        try:
            self._procesar()
        except (KeyError, ValueError) as e:
            self._responder(400, f"posicion invalida: {e}".encode())

    do_POST = do_GET

    def do_OPTIONS(self):
        self._responder(204)

    def log_message(self, *_):
        pass


class Api(BaseHTTPRequestHandler):
    """Subconjunto de la API REST de Traccar que usa la app."""

    def _json(self, datos, codigo=200):
        cuerpo = json.dumps(datos).encode()
        self.send_response(codigo)
        self.send_header("Content-Type", "application/json")
        self.send_header("Access-Control-Allow-Origin", "*")  # la app web corre en otro puerto
        self.send_header("Access-Control-Allow-Headers", "Authorization, Accept")
        self.send_header("Content-Length", str(len(cuerpo)))
        self.end_headers()
        self.wfile.write(cuerpo)

    def do_OPTIONS(self):
        self._json({})

    def do_GET(self):
        ruta = urlparse(self.path).path
        with candado:
            if ruta == "/api/devices":
                return self._json([{"id": i, "name": u, "uniqueId": u, "status": "online"} for u, i in dispositivos.items()])
            if ruta == "/api/positions":
                return self._json(list(posiciones.values()))
        self._json({"error": "no encontrado"}, 404)

    def log_message(self, *_):
        pass


def celular_falso(ruta_id: str, uid: str, minutos: float):
    """Recorre el trazo real de la ruta ida y vuelta, mandando una posición cada 5 s."""
    ruta = next(r for r in json.loads(RUTAS.read_text(encoding="utf-8"))["rutas"] if r["id"] == ruta_id)
    pts = ruta["trazo"]  # [lat, lon]
    lat0 = math.radians(pts[0][0])
    xy = [(lon * 111320 * math.cos(lat0), lat * 111320) for lat, lon in pts]
    tramos = [math.dist(a, b) for a, b in zip(xy, xy[1:])]
    total = sum(tramos)

    def punto(f):
        falta = f * total
        for i, d in enumerate(tramos):
            if falta <= d and d > 0:
                k = falta / d
                a, b = pts[i], pts[i + 1]
                rumbo = (math.degrees(math.atan2(xy[i + 1][0] - xy[i][0], xy[i + 1][1] - xy[i][1])) + 360) % 360
                return a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k, rumbo
            falta -= d
        return pts[-1][0], pts[-1][1], 0

    inicio = time.time()
    velocidad = total / 1000 / (minutos / 60)
    while True:
        ciclo = ((time.time() - inicio) / 60 / minutos) % 2  # 0–1 ida, 1–2 regreso
        f = ciclo if ciclo <= 1 else 2 - ciclo
        lat, lon, rumbo = punto(f)
        registrar(uid, lat, lon, dt.datetime.now(dt.timezone.utc), velocidad, rumbo if ciclo <= 1 else (rumbo + 180) % 360, "simulado")
        time.sleep(5)


def ip_local():
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        try:
            s.connect(("10.255.255.255", 1))
            return s.getsockname()[0]
        except OSError:
            return "127.0.0.1"


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--simular", action="append", default=[], metavar="RUTA:ID",
                   help="agrega un celular falso, p. ej. comala:buscol-comala-01 (repetible)")
    p.add_argument("--minutos", type=float, default=20, help="minutos que tarda el celular falso en cada sentido")
    a = p.parse_args()

    for puerto, manejador in ((5055, Receptor), (8082, Api)):
        threading.Thread(target=ThreadingHTTPServer(("0.0.0.0", puerto), manejador).serve_forever, daemon=True).start()
    for s in a.simular:
        ruta_id, uid = s.split(":")
        threading.Thread(target=celular_falso, args=(ruta_id, uid, a.minutos), daemon=True).start()
        print(f"  celular falso '{uid}' recorriendo {ruta_id} ({a.minutos:g} min por sentido)")
    ip = ip_local()
    print(f"Piloto BusCol escuchando:\n  celulares -> http://{ip}:5055\n  app       -> http://{ip}:8082  (o http://localhost:8082)\n"
          f"  bitácora  -> {BITACORA}\nCtrl+C para salir.")
    try:
        while True:
            time.sleep(3600)
    except KeyboardInterrupt:
        pass


if __name__ == "__main__":
    main()
