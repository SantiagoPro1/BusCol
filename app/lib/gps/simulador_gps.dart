import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../core/hora.dart';
import '../data/modelos.dart';
import 'fuente_gps.dart';

/// GPS SIMULADO: port a Dart de extractores/gps_simulado.py.
///
/// Misma lógica que el simulador Python (duración base = OSRM × 1.35 + paradas × 0.5;
/// hora pico ×1.25 metropolitana / ×1.12 foránea; fin de semana ×0.9; ruido lognormal σ=0.08;
/// 2 % de incidentes de 10–40 min; salida con desfase |N(0, 2.5)| min). Es determinista: mismo
/// día y ruta, mismos viajes. Los números no son idénticos a los de Python (otro generador
/// aleatorio), pero el comportamiento estadístico sí.
class SimuladorGps implements FuenteGps {
  SimuladorGps(List<Ruta> rutas)
      : _rutas = {for (final r in rutas) r.id: r},
        _geometria = {for (final r in rutas) r.id: Trazo(r.trazo)};

  final Map<String, Ruta> _rutas;
  final Map<String, Trazo> _geometria;
  final Map<String, List<Viaje>> _cache = {};

  @override
  bool get esSimulado => true;

  Trazo trazo(String rutaId) => _geometria[rutaId]!;

  @override
  List<Viaje> viajesDelDia(String rutaId, DateTime fecha) {
    final dia = fechaDe(fecha);
    final clave = '$rutaId|${dia.toIso8601String().substring(0, 10)}';
    return _cache.putIfAbsent(clave, () => generarViajes(_rutas[rutaId]!, dia, semilla: clave));
  }

  /// Igual que `viajes_del_dia` en gps_simulado.py.
  static List<Viaje> generarViajes(Ruta ruta, DateTime fecha, {required String semilla}) {
    final rnd = _Aleatorio(semilla);
    final metropolitana = ruta.tipo == TipoRuta.metropolitana;
    final paradas = ruta.metros / (metropolitana ? 1500 : 5000);
    final minutosBase = ruta.minutosOsrm * 1.35 + paradas * 0.5;
    var t = aHora(fecha, ruta.primera);
    final fin = aHora(fecha, ruta.ultima);
    final viajes = <Viaje>[];
    var n = 0;
    while (!t.isAfter(fin)) {
      var factor = 1.0;
      if (esPico(t.hour)) factor *= metropolitana ? 1.25 : 1.12;
      if (esFinDeSemana(fecha)) factor *= 0.9;
      factor *= math.exp(rnd.gauss(0, 0.08)); // lognormvariate(0, 0.08)
      final incidente = rnd.siguiente() < 0.02;
      final minutos = minutosBase * factor + (incidente ? rnd.uniforme(10, 40) : 0);
      final salida = t.add(Duration(milliseconds: (rnd.gauss(0, 2.5).abs() * 60000).round()));
      viajes.add(Viaje(
        rutaId: ruta.id,
        // Las corridas foráneas comparten el prefijo "foranea_": se usa su sigla (GDL, MZO, GZM).
        unidad: 'SIM-${ruta.id.startsWith('foranea_') ? ruta.sigla : ruta.id.substring(0, 3).toUpperCase()}-${(n % ruta.unidades + 1).toString().padLeft(2, '0')}',
        salidaProgramada: t,
        salidaReal: salida,
        llegadaReal: salida.add(Duration(milliseconds: (minutos * 60000).round())),
        minutosBase: minutosBase,
        incidente: incidente,
      ));
      t = t.add(Duration(minutes: ruta.cadaMin));
      n++;
    }
    return viajes;
  }

  /// Viajes que pueden estar circulando en [t]: los de hoy y los de ayer que cruzan la medianoche.
  Iterable<Viaje> _viajesCerca(String rutaId, DateTime t) sync* {
    yield* viajesDelDia(rutaId, t.subtract(const Duration(days: 1))).where((v) => v.llegadaReal.isAfter(t));
    yield* viajesDelDia(rutaId, t);
  }

  @override
  List<UnidadEnVivo> unidadesEn(DateTime t, {String? rutaId}) {
    final ids = rutaId == null ? _rutas.keys : [rutaId];
    return [
      for (final id in ids)
        for (final v in _viajesCerca(id, t))
          if (v.progresoEn(t) case final f?) _unidad(v, f),
    ];
  }

  UnidadEnVivo _unidad(Viaje v, double f) {
    final (pos, rumbo) = _geometria[v.rutaId]!.puntoEn(f);
    return UnidadEnVivo(viaje: v, posicion: pos, rumbo: rumbo, progreso: f);
  }

  @override
  List<Llegada> proximasLlegadas(Parada parada, DateTime t, {int maximo = 6, String? rutaId}) {
    final llegadas = <Llegada>[];
    for (final paso in parada.rutas) {
      if (rutaId != null && paso.rutaId != rutaId) continue;
      final ruta = _rutas[paso.rutaId]!;
      final candidatos = [
        ..._viajesCerca(paso.rutaId, t),
        ...viajesDelDia(paso.rutaId, t.add(const Duration(days: 1))),
      ];
      var deEstaRuta = 0;
      for (final v in candidatos) {
        final hora = v.pasoPor(paso.avance);
        if (hora.isBefore(t)) continue;
        final enCamino = !t.isBefore(v.salidaReal);
        llegadas.add(Llegada(
          viaje: v,
          ruta: ruta,
          // Si aún no sale, lo que se "sabe" es el horario más la duración típica.
          hora: enCamino ? hora : v.pasoProgramadoPor(paso.avance),
          horaProgramada: v.pasoProgramadoPor(paso.avance),
          estado: enCamino ? EstadoLlegada.enCamino : EstadoLlegada.porSalir,
        ));
        if (++deEstaRuta >= maximo) break;
      }
    }
    llegadas.sort((a, b) => a.hora.compareTo(b.hora));
    return llegadas.take(maximo).toList();
  }
}

/// Polilínea con distancias acumuladas en metros (proyección equirectangular local,
/// la misma que usa app/tool/exportar_assets.py para calcular el avance de cada parada).
class Trazo {
  Trazo(this.puntos) {
    final lat0 = puntos.first.latitude * math.pi / 180;
    final k = 111320.0;
    _xy = [for (final p in puntos) (p.longitude * k * math.cos(lat0), p.latitude * k)];
    _acumulado = [0];
    for (var i = 1; i < _xy.length; i++) {
      final (ax, ay) = _xy[i - 1];
      final (bx, by) = _xy[i];
      _acumulado.add(_acumulado.last + math.sqrt(math.pow(bx - ax, 2) + math.pow(by - ay, 2)));
    }
  }

  final List<LatLng> puntos;
  late final List<(double, double)> _xy;
  late final List<double> _acumulado;

  double get metros => _acumulado.last;

  /// Punto y rumbo (grados) a la fracción [f] (0–1) de la distancia, como `posicion` en Python.
  (LatLng, double) puntoEn(double f) {
    final objetivo = f.clamp(0.0, 1.0) * metros;
    for (var i = 1; i < puntos.length; i++) {
      if (objetivo <= _acumulado[i] && _acumulado[i] > _acumulado[i - 1]) {
        final k = (objetivo - _acumulado[i - 1]) / (_acumulado[i] - _acumulado[i - 1]);
        final a = puntos[i - 1], b = puntos[i];
        return (
          LatLng(a.latitude + (b.latitude - a.latitude) * k, a.longitude + (b.longitude - a.longitude) * k),
          _rumbo(i),
        );
      }
    }
    return (puntos.last, _rumbo(puntos.length - 1));
  }

  /// Proyecta un punto GPS sobre el trazo: fracción de avance (0–1) del punto más cercano
  /// y distancia en metros a la ruta (sirve para detectar si el camión va fuera de ruta).
  ({double avance, double distanciaM}) proyectar(LatLng p) {
    final lat0 = puntos.first.latitude * math.pi / 180;
    const k = 111320.0;
    final px = p.longitude * k * math.cos(lat0), py = p.latitude * k;
    var mejor = double.infinity, avance = 0.0;
    for (var i = 1; i < _xy.length; i++) {
      final (ax, ay) = _xy[i - 1];
      final (bx, by) = _xy[i];
      final d = _acumulado[i] - _acumulado[i - 1];
      final u = d == 0 ? 0.0 : (((px - ax) * (bx - ax) + (py - ay) * (by - ay)) / (d * d)).clamp(0.0, 1.0);
      final qx = ax + u * (bx - ax), qy = ay + u * (by - ay);
      final dist = math.sqrt(math.pow(px - qx, 2) + math.pow(py - qy, 2));
      if (dist < mejor) {
        mejor = dist;
        avance = (_acumulado[i - 1] + u * d) / metros;
      }
    }
    return (avance: avance, distanciaM: mejor);
  }

  /// Parte del trazo ya recorrida hasta la fracción [f].
  List<LatLng> hasta(double f) {
    final (p, _) = puntoEn(f);
    final objetivo = f.clamp(0.0, 1.0) * metros;
    return [for (var i = 0; i < puntos.length && _acumulado[i] < objetivo; i++) puntos[i], p];
  }

  double _rumbo(int i) {
    final (ax, ay) = _xy[math.max(0, i - 1)];
    final (bx, by) = _xy[i];
    return (math.atan2(bx - ax, by - ay) * 180 / math.pi + 360) % 360;
  }
}

/// Generador determinista a partir de una cadena (como `random.Random(f"{ruta}|{fecha}")`).
class _Aleatorio {
  _Aleatorio(String semilla) : _r = math.Random(_hash(semilla));

  final math.Random _r;
  double? _gaussGuardado;

  static int _hash(String s) {
    var h = 7;
    for (final c in s.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return h;
  }

  double siguiente() => _r.nextDouble();

  double uniforme(double a, double b) => a + (b - a) * _r.nextDouble();

  /// Normal(μ, σ) con Box–Muller.
  double gauss(double mu, double sigma) {
    final guardado = _gaussGuardado;
    if (guardado != null) {
      _gaussGuardado = null;
      return mu + sigma * guardado;
    }
    final u1 = 1 - _r.nextDouble(), u2 = _r.nextDouble();
    final radio = math.sqrt(-2 * math.log(u1));
    _gaussGuardado = radio * math.sin(2 * math.pi * u2);
    return mu + sigma * radio * math.cos(2 * math.pi * u2);
  }
}
