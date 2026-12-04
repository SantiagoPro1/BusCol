import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import 'logica.dart';

enum EstadoEmisor { detenido, iniciando, transmitiendo, sinPermiso, gpsApagado }

/// Lee el GPS, decide qué posiciones vale la pena mandar y las envía al servidor del piloto.
/// Si no hay señal, las guarda en cola y las manda al reconectar.
class Emisor extends ChangeNotifier {
  Emisor(this._prefs, {http.Client? cliente}) : _http = cliente ?? http.Client() {
    config = Config(
      servidor: _prefs.getString('servidor') ?? '',
      dispositivo: _prefs.getString('dispositivo') ?? '',
      distanciaMinM: _prefs.getInt('distancia') ?? 30,
      horasTurno: _prefs.getInt('turno') ?? 10,
    );
    cola = Cola(_prefs.getStringList('cola'));
    final hoy = _clave(DateTime.now());
    bytesHoy = _prefs.getString('bytes_dia') == hoy ? (_prefs.getInt('bytes') ?? 0) : 0;
  }

  final SharedPreferences _prefs;
  final http.Client _http;

  late Config config;
  late Cola cola;
  EstadoEmisor estado = EstadoEmisor.detenido;

  Lectura? ultimaLectura;
  Lectura? ultimaEnviada;
  DateTime? ultimoEnvioOk;
  String? ultimoError;
  int enviadosHoy = 0;
  int descartadas = 0;
  int bytesHoy = 0;
  DateTime? inicioTurno;

  StreamSubscription<Position>? _sub;
  Timer? _reloj;
  bool _vaciando = false;

  static String _clave(DateTime t) => '${t.year}-${t.month}-${t.day}';

  bool get transmitiendo => estado == EstadoEmisor.transmitiendo || estado == EstadoEmisor.iniciando;

  Future<void> guardarConfig(Config c) async {
    config = c;
    await _prefs.setString('servidor', c.servidor.trim().replaceFirst(RegExp(r'/+$'), ''));
    await _prefs.setString('dispositivo', c.dispositivo.trim());
    await _prefs.setInt('distancia', c.distanciaMinM);
    await _prefs.setInt('turno', c.horasTurno);
    config = c.copyWith(servidor: _prefs.getString('servidor'), dispositivo: _prefs.getString('dispositivo'));
    notifyListeners();
  }

  /// Prueba la conexión mandando una petición vacía al receptor (no registra posición).
  Future<String?> probarConexion(String servidor) async {
    try {
      final r = await _http.get(Uri.parse(servidor.trim())).timeout(const Duration(seconds: 6));
      // El receptor responde 400 a una petición sin posición: eso confirma que está escuchando.
      return r.statusCode < 500 ? null : 'El servidor respondió ${r.statusCode}';
    } catch (e) {
      return 'No se pudo conectar: $e';
    }
  }

  Future<void> iniciar() async {
    estado = EstadoEmisor.iniciando;
    notifyListeners();
    if (!await Geolocator.isLocationServiceEnabled()) {
      estado = EstadoEmisor.gpsApagado;
      notifyListeners();
      return;
    }
    var permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) permiso = await Geolocator.requestPermission();
    if (permiso == LocationPermission.denied || permiso == LocationPermission.deniedForever) {
      estado = EstadoEmisor.sinPermiso;
      notifyListeners();
      return;
    }

    inicioTurno = DateTime.now();
    await WakelockPlus.enable().catchError((_) {}); // en web, mantener la pantalla encendida ayuda a no pausar el GPS
    _sub = Geolocator.getPositionStream(locationSettings: _ajustesGps()).listen(
      _alLeer,
      onError: (e) {
        ultimoError = 'GPS: $e';
        notifyListeners();
      },
    );
    // Cada 15 s: reintentar la cola y revisar fin de turno.
    _reloj = Timer.periodic(const Duration(seconds: 15), (_) {
      if (inicioTurno != null && DateTime.now().difference(inicioTurno!).inHours >= config.horasTurno) {
        detener();
        return;
      }
      _vaciarCola();
      notifyListeners();
    });
    estado = EstadoEmisor.transmitiendo;
    notifyListeners();
  }

  LocationSettings _ajustesGps() {
    const filtro = 10; // el GPS solo avisa si hubo un cambio de al menos 10 m (ahorra batería)
    if (kIsWeb) return WebSettings(accuracy: LocationAccuracy.high, distanceFilter: filtro, maximumAge: const Duration(seconds: 5));
    if (defaultTargetPlatform == TargetPlatform.android) {
      return AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: filtro,
        intervalDuration: const Duration(seconds: 5),
        // Servicio en primer plano: sigue transmitiendo con la pantalla apagada y lo indica con una notificación.
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationTitle: 'BusCol Piloto transmitiendo',
          notificationText: 'Se envía solo la ubicación de esta unidad. Toca para abrir.',
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
    }
    return const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: filtro);
  }

  void _alLeer(Position p) => recibirLectura(Lectura(
        lat: p.latitude,
        lon: p.longitude,
        hora: p.timestamp,
        velocidadMs: p.speed < 0 ? 0 : p.speed,
        rumbo: p.heading < 0 ? 0 : p.heading,
        precisionM: p.accuracy,
      ));

  /// Procesa una lectura del GPS: decide si se manda y vacía la cola. Pública para pruebas.
  Future<void> recibirLectura(Lectura l) async {
    ultimaLectura = l;
    if (debeEnviar(ultimaEnviada, l, config)) {
      ultimaEnviada = l;
      cola.agregar(l.consulta(config.dispositivo));
      await _vaciarCola();
    } else {
      descartadas++;
    }
    notifyListeners();
  }

  /// Manda la cola en orden (la más vieja primero). Si falla, se queda para el siguiente intento.
  Future<void> reintentar() => _vaciarCola();

  Future<void> _vaciarCola() async {
    if (_vaciando || cola.isEmpty || !config.completa) return;
    _vaciando = true;
    try {
      while (!cola.isEmpty) {
        final q = cola.primera!;
        final r = await _http.get(Uri.parse('${config.servidor}/?$q')).timeout(const Duration(seconds: 10));
        if (r.statusCode != 200) throw http.ClientException('El servidor respondió ${r.statusCode}');
        cola.quitarPrimera();
        enviadosHoy++;
        bytesHoy += bytesPorEnvio(q);
        ultimoEnvioOk = DateTime.now();
        ultimoError = null;
      }
    } catch (e) {
      ultimoError = e is TimeoutException ? 'Sin señal: se guardan las posiciones y se mandan al volver' : '$e';
    } finally {
      _vaciando = false;
      await _prefs.setStringList('cola', cola.items);
      await _prefs.setString('bytes_dia', _clave(DateTime.now()));
      await _prefs.setInt('bytes', bytesHoy);
      notifyListeners();
    }
  }

  Future<void> detener() async {
    await _sub?.cancel();
    _sub = null;
    _reloj?.cancel();
    _reloj = null;
    inicioTurno = null;
    await WakelockPlus.disable().catchError((_) {});
    estado = EstadoEmisor.detenido;
    notifyListeners();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _reloj?.cancel();
    super.dispose();
  }
}
