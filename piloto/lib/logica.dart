import 'dart:math' as math;

/// Configuración del emisor (se guarda en el celular).
class Config {
  const Config({
    required this.servidor,
    required this.dispositivo,
    this.distanciaMinM = 30,
    this.intervaloMinS = 5,
    this.latidoEnMovimientoS = 60,
    this.latidoDetenidoS = 120,
    this.horasTurno = 10,
  });

  /// URL del receptor (puerto 5055 de Traccar o de servidor_piloto.py), p. ej. http://192.168.1.10:5055
  final String servidor;

  /// Identificador del celular; debe coincidir con app/assets/data/piloto.json (p. ej. buscol-com-01).
  final String dispositivo;

  /// Solo se manda una posición nueva si el camión avanzó al menos esto…
  final int distanciaMinM;

  /// …y pasaron al menos estos segundos desde el último envío.
  final int intervaloMinS;

  /// Aunque no se mueva, se manda un "sigo aquí" cada tanto (más espaciado si está detenido).
  final int latidoEnMovimientoS;
  final int latidoDetenidoS;

  /// Se detiene solo después de este tiempo (fin de turno), para no rastrear fuera de servicio.
  final int horasTurno;

  bool get completa => servidor.trim().isNotEmpty && dispositivo.trim().isNotEmpty;

  Config copyWith({String? servidor, String? dispositivo, int? distanciaMinM, int? horasTurno}) => Config(
        servidor: servidor ?? this.servidor,
        dispositivo: dispositivo ?? this.dispositivo,
        distanciaMinM: distanciaMinM ?? this.distanciaMinM,
        intervaloMinS: intervaloMinS,
        latidoEnMovimientoS: latidoEnMovimientoS,
        latidoDetenidoS: latidoDetenidoS,
        horasTurno: horasTurno ?? this.horasTurno,
      );
}

/// Una lectura del GPS, independiente del plugin (para poder probar la lógica).
class Lectura {
  const Lectura({
    required this.lat,
    required this.lon,
    required this.hora,
    this.velocidadMs = 0,
    this.rumbo = 0,
    this.precisionM = 0,
  });

  final double lat;
  final double lon;
  final DateTime hora;
  final double velocidadMs;
  final double rumbo;
  final double precisionM;

  bool get detenido => velocidadMs < 1; // < 3.6 km/h

  /// Parámetros del protocolo OsmAnd (el que usa Traccar Client): una URL corta, sin JSON.
  String consulta(String dispositivo) => [
        'id=${Uri.encodeQueryComponent(dispositivo)}',
        'lat=${lat.toStringAsFixed(6)}',
        'lon=${lon.toStringAsFixed(6)}',
        'timestamp=${hora.toUtc().millisecondsSinceEpoch ~/ 1000}',
        'speed=${(velocidadMs * 1.943844).toStringAsFixed(1)}', // nudos, como OsmAnd
        'bearing=${rumbo.round()}',
        'accuracy=${precisionM.round()}',
      ].join('&');
}

/// Distancia en metros (haversine).
double distanciaM(Lectura a, Lectura b) {
  const r = 6371000.0;
  double rad(double g) => g * math.pi / 180;
  final dLat = rad(b.lat - a.lat), dLon = rad(b.lon - a.lon);
  final h = math.pow(math.sin(dLat / 2), 2) + math.cos(rad(a.lat)) * math.cos(rad(b.lat)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * r * math.asin(math.sqrt(h));
}

/// ¿Vale la pena mandar esta lectura? Ahorra datos y batería sin perder el recorrido:
/// - siempre la primera;
/// - si el camión avanzó [Config.distanciaMinM] o dio vuelta (≥ 30°), respetando un mínimo de tiempo;
/// - un "latido" periódico aunque no se mueva (más espaciado si está detenido);
/// - se ignoran lecturas muy imprecisas (> 100 m), salvo que toque latido.
bool debeEnviar(Lectura? ultima, Lectura nueva, Config c) {
  if (ultima == null) return true;
  final dt = nueva.hora.difference(ultima.hora).inSeconds;
  final latido = nueva.detenido ? c.latidoDetenidoS : c.latidoEnMovimientoS;
  if (dt >= latido) return true;
  if (dt < c.intervaloMinS || nueva.precisionM > 100) return false;
  final d = distanciaM(ultima, nueva);
  if (d >= c.distanciaMinM) return true;
  final giro = ((nueva.rumbo - ultima.rumbo + 540) % 360 - 180).abs();
  return giro >= 30 && d >= 10 && !nueva.detenido;
}

/// Estimación de datos móviles de un envío: petición HTTP GET + respuesta corta del servidor.
int bytesPorEnvio(String consulta) => 'GET /?$consulta HTTP/1.1\r\n'.length + 180 + 120;

/// Formato legible de bytes: "812 B", "34.5 KB", "1.2 MB".
String formatoBytes(int b) {
  if (b < 1024) return '$b B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
  return '${(b / 1024 / 1024).toStringAsFixed(2)} MB';
}

/// Cola de posiciones que no se pudieron mandar (sin señal); se envían en orden al reconectar.
class Cola {
  Cola([List<String>? inicial]) : _items = [...?inicial];

  static const maximo = 2000; // ~5 h de recorrido; se descartan las más viejas si se llena
  final List<String> _items;

  List<String> get items => List.unmodifiable(_items);
  int get length => _items.length;
  bool get isEmpty => _items.isEmpty;

  void agregar(String consulta) {
    _items.add(consulta);
    if (_items.length > maximo) _items.removeRange(0, _items.length - maximo);
  }

  String? get primera => _items.isEmpty ? null : _items.first;
  void quitarPrimera() => _items.removeAt(0);
}
