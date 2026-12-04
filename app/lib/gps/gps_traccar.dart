import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../core/hora.dart';
import '../data/modelos.dart';
import 'fuente_gps.dart';
import 'simulador_gps.dart';

/// Piloto con celulares Android: cada celular (app Traccar Client) va en un camión y manda su
/// posición a un servidor Traccar. Esta clase lee ese servidor y lo convierte en unidades en vivo.
///
/// Configuración: assets/data/piloto.json (qué celular va en qué ruta) y, al compilar,
/// `--dart-define=TRACCAR_URL=http://IP:8082` (más `TRACCAR_TOKEN` si el servidor lo pide).
/// Guía paso a paso: docs/piloto-gps.md.
class ConfigPiloto {
  const ConfigPiloto({
    required this.servidor,
    required this.token,
    required this.dispositivos,
    this.rutasDeclaradas = const {},
    this.intervalo = const Duration(seconds: 10),
  });

  final String servidor;
  final String? token;

  /// uniqueId del celular en Traccar → (ruta, nombre de la unidad).
  final Map<String, ({String rutaId, String unidad})> dispositivos;
  final Duration intervalo;

  /// Rutas que forman parte del piloto (en ellas solo se muestran camiones reales).
  final Set<String> rutasDeclaradas;

  Set<String> get rutas => {...rutasDeclaradas, for (final d in dispositivos.values) d.rutaId};

  /// A qué ruta pertenece un celular. Primero el alta manual (piloto.json → dispositivos);
  /// si no, la convención de la app BusCol Piloto: `buscol-<ruta>-<unidad>`, p. ej. buscol-comala-01.
  ({String rutaId, String unidad})? destinoDe(String uniqueId) {
    final manual = dispositivos[uniqueId];
    if (manual != null) return manual;
    final m = RegExp(r'^buscol-(.+)-(\d{1,3})$').firstMatch(uniqueId);
    if (m == null || !rutasDeclaradas.contains(m.group(1))) return null;
    final ruta = m.group(1)!;
    final numero = m.group(2)!.padLeft(2, '0');
    final sigla = ruta.startsWith('foranea_') ? ruta.substring(8, 11) : ruta.substring(0, 3);
    return (rutaId: ruta, unidad: '${sigla.toUpperCase()}-$numero');
  }

  /// Lee piloto.json y los --dart-define. Devuelve null si el piloto no está activado.
  static ConfigPiloto? desde(Map<String, dynamic>? json) {
    const url = String.fromEnvironment('TRACCAR_URL');
    const token = String.fromEnvironment('TRACCAR_TOKEN');
    final servidor = url.isNotEmpty ? url : (json?['servidor'] as String? ?? '');
    if (servidor.isEmpty || json == null || json['activo'] == false && url.isEmpty) return null;
    return ConfigPiloto(
      servidor: servidor.replaceFirst(RegExp(r'/+$'), ''),
      token: token.isEmpty ? null : token,
      intervalo: Duration(seconds: (json['intervalo_s'] as num? ?? 10).toInt()),
      rutasDeclaradas: {for (final r in json['rutas'] as List? ?? const []) r as String},
      dispositivos: {
        for (final d in json['dispositivos'] as List? ?? const [])
          d['uniqueId'] as String: (rutaId: d['ruta'] as String, unidad: d['unidad'] as String),
      },
    );
  }
}

/// Última posición de un dispositivo según Traccar.
class PosicionGps {
  const PosicionGps({required this.uniqueId, required this.posicion, required this.hora, required this.velocidadKmh, required this.rumbo});

  final String uniqueId;
  final LatLng posicion;

  /// Hora de Colima (hora de pared) del fix GPS.
  final DateTime hora;
  final double velocidadKmh;
  final double rumbo;
}

/// Acceso a Traccar; se separa para poder probar sin servidor.
abstract interface class ClienteTraccar {
  Future<List<PosicionGps>> posiciones();
}

/// Cliente HTTP de la API REST de Traccar (GET /api/devices y /api/positions).
class HttpClienteTraccar implements ClienteTraccar {
  HttpClienteTraccar(this.config, [http.Client? cliente]) : _http = cliente ?? http.Client();

  final ConfigPiloto config;
  final http.Client _http;
  final Map<int, String> _uniquePorId = {};

  Map<String, String> get _cabeceras => {
        'Accept': 'application/json',
        if (config.token != null) 'Authorization': 'Bearer ${config.token}',
      };

  Future<dynamic> _get(String ruta) async {
    final r = await _http.get(Uri.parse('${config.servidor}$ruta'), headers: _cabeceras).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) throw http.ClientException('Traccar respondió ${r.statusCode} en $ruta');
    return jsonDecode(utf8.decode(r.bodyBytes));
  }

  @override
  Future<List<PosicionGps>> posiciones() async {
    if (_uniquePorId.isEmpty) {
      for (final d in await _get('/api/devices') as List) {
        _uniquePorId[(d['id'] as num).toInt()] = d['uniqueId'] as String;
      }
    }
    return [
      for (final p in await _get('/api/positions') as List)
        if (_uniquePorId[(p['deviceId'] as num).toInt()] case final uid?)
          PosicionGps(
            uniqueId: uid,
            posicion: LatLng((p['latitude'] as num).toDouble(), (p['longitude'] as num).toDouble()),
            hora: aColima(DateTime.parse(p['fixTime'] as String)),
            velocidadKmh: (p['speed'] as num? ?? 0).toDouble() * 1.852, // Traccar da nudos
            rumbo: (p['course'] as num? ?? 0).toDouble(),
          ),
    ];
  }
}

/// Fuente mixta: GPS real en las rutas del piloto y simulador en todas las demás.
class FuenteMixta implements FuenteGps {
  FuenteMixta({required this.config, required this.cliente, required this.simulador, required List<Ruta> rutas, required this.factores})
      : _rutas = {for (final r in rutas) r.id: r};

  final ConfigPiloto config;
  final ClienteTraccar cliente;
  final SimuladorGps simulador;
  final Map<String, Ruta> _rutas;

  /// Capa Oro: de aquí sale la duración típica de cada ruta por franja horaria.
  final List<FactorOro> factores;

  /// Una posición sin actualizar por más de esto se considera "sin señal" y no da llegadas.
  static const vigencia = Duration(minutes: 3);
  static const fueraDeRutaM = 300.0;

  final Map<String, PosicionGps> _ultimas = {};
  final Map<String, ({double avance, Sentido sentido})> _historial = {};
  Timer? _timer;

  /// Error de la última consulta (para mostrarlo en la app), o null si todo bien.
  String? ultimoError;
  DateTime? ultimaConsulta;

  void iniciar() {
    _consultar();
    _timer = Timer.periodic(config.intervalo, (_) => _consultar());
  }

  void detener() => _timer?.cancel();

  Future<void> _consultar() async {
    try {
      for (final p in await cliente.posiciones()) {
        if (config.destinoDe(p.uniqueId) != null) recibir(p);
      }
      ultimoError = null;
    } catch (e) {
      ultimoError = '$e';
    }
    ultimaConsulta = ahoraColima();
  }

  /// Registra una posición y actualiza el sentido (ida/regreso) según cómo cambia el avance.
  void recibir(PosicionGps p) {
    final destino = config.destinoDe(p.uniqueId)!;
    final avance = simulador.trazo(destino.rutaId).proyectar(p.posicion).avance;
    final previo = _historial[p.uniqueId];
    var sentido = previo?.sentido ?? Sentido.ida;
    if (previo != null) {
      final delta = avance - previo.avance;
      if (delta > .002) sentido = Sentido.ida;
      if (delta < -.002) sentido = Sentido.regreso;
    }
    _ultimas[p.uniqueId] = p;
    _historial[p.uniqueId] = (avance: avance, sentido: sentido);
  }

  @override
  bool get esSimulado => false;

  /// Duración esperada de la ruta para esta hora: duración media de la capa Oro para la franja
  /// (pico/valle, entre semana/fin de semana); si no hay dato, la duración base del simulador.
  double duracionEsperada(String rutaId, DateTime t) {
    for (final f in factores) {
      if (f.rutaId == rutaId && f.esPico == esPico(t.hour) && f.esFinSemana == esFinDeSemana(t)) return f.duracionMedia;
    }
    final hoy = simulador.viajesDelDia(rutaId, t);
    return hoy.isEmpty ? _rutas[rutaId]!.minutosOsrm * 1.35 : hoy.first.minutosBase;
  }

  /// Unidades reales (del piloto) con señal vigente.
  List<UnidadEnVivo> unidadesReales({String? rutaId}) {
    final ahora = ahoraColima();
    final lista = <UnidadEnVivo>[];
    for (final MapEntry(key: uid, value: p) in _ultimas.entries) {
      final destino = config.destinoDe(uid)!;
      if (rutaId != null && destino.rutaId != rutaId) continue;
      if (ahora.difference(p.hora) > vigencia) continue;
      final proy = simulador.trazo(destino.rutaId).proyectar(p.posicion);
      final h = _historial[uid]!;
      final minutos = duracionEsperada(destino.rutaId, ahora);
      final salida = ahora.subtract(Duration(milliseconds: (proy.avance * minutos * 60000).round()));
      final base = simulador.viajesDelDia(destino.rutaId, ahora);
      lista.add(UnidadEnVivo(
        viaje: Viaje(
          rutaId: destino.rutaId,
          unidad: destino.unidad,
          salidaProgramada: _salidaProgramadaCercana(base, salida, _rutas[destino.rutaId]!.cadaMin) ?? salida,
          salidaReal: salida,
          llegadaReal: salida.add(Duration(milliseconds: (minutos * 60000).round())),
          minutosBase: base.isEmpty ? minutos : base.first.minutosBase,
          incidente: false,
        ),
        posicion: p.posicion,
        rumbo: p.rumbo,
        progreso: proy.avance,
        real: true,
        sentido: h.sentido,
        ultimaSenal: p.hora,
        fueraDeRuta: proy.distanciaM > fueraDeRutaM,
      ));
    }
    return lista;
  }

  /// Salida del horario más cercana a la salida estimada del camión real, si está a menos de
  /// media frecuencia; si no, no se puede saber qué corrida es y no se calcula retraso.
  static DateTime? _salidaProgramadaCercana(List<Viaje> viajes, DateTime salida, int cadaMin) {
    DateTime? mejor;
    var menor = Duration(minutes: cadaMin) ~/ 2;
    for (final v in viajes) {
      final d = v.salidaProgramada.difference(salida).abs();
      if (d <= menor) {
        menor = d;
        mejor = v.salidaProgramada;
      }
    }
    return mejor;
  }

  @override
  List<Viaje> viajesDelDia(String rutaId, DateTime fecha) => simulador.viajesDelDia(rutaId, fecha);

  @override
  List<UnidadEnVivo> unidadesEn(DateTime t, {String? rutaId}) => [
        ...unidadesReales(rutaId: rutaId),
        ...simulador.unidadesEn(t, rutaId: rutaId).where((u) => !config.rutas.contains(u.viaje.rutaId)),
      ];

  @override
  List<Llegada> proximasLlegadas(Parada parada, DateTime t, {int maximo = 6, String? rutaId}) {
    final llegadas = <Llegada>[];
    final ahora = ahoraColima();
    for (final paso in parada.rutas) {
      if (rutaId != null && paso.rutaId != rutaId) continue;
      final ruta = _rutas[paso.rutaId]!;
      if (!config.rutas.contains(paso.rutaId)) {
        llegadas.addAll(simulador.proximasLlegadas(parada, t, maximo: maximo, rutaId: paso.rutaId));
        continue;
      }
      // Camiones reales de ida que aún no pasan por la parada.
      for (final u in unidadesReales(rutaId: paso.rutaId)) {
        if (u.sentido != Sentido.ida || u.fueraDeRuta || u.progreso > paso.avance) continue;
        llegadas.add(Llegada(
          viaje: u.viaje,
          ruta: ruta,
          hora: u.viaje.pasoPor(paso.avance),
          horaProgramada: u.viaje.pasoProgramadoPor(paso.avance),
          estado: EstadoLlegada.enCamino,
        ));
      }
      // Salidas programadas que todavía no ocurren (estimadas por horario).
      for (final v in [...simulador.viajesDelDia(paso.rutaId, ahora), ...simulador.viajesDelDia(paso.rutaId, ahora.add(const Duration(days: 1)))]) {
        if (!v.salidaProgramada.isAfter(ahora)) continue;
        llegadas.add(Llegada(
          viaje: v,
          ruta: ruta,
          hora: v.pasoProgramadoPor(paso.avance),
          horaProgramada: v.pasoProgramadoPor(paso.avance),
          estado: EstadoLlegada.porSalir,
        ));
        if (llegadas.length >= maximo * 2) break;
      }
    }
    llegadas.sort((a, b) => a.hora.compareTo(b.hora));
    return llegadas.take(maximo).toList();
  }
}
