import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

import '../data/modelos.dart';

/// Planificador "¿Cómo llego?": de un punto a otro de Colima en camión (urbano, suburbano o
/// foráneo), caminando lo menos posible. Dart puro y sin red: usa los trazos que ya trae la app.
///
/// Supuestos (se muestran al usuario como "estimado"):
/// - Las rutas urbanas que cierran (inicio y fin a < 300 m) son circuitos de un solo sentido, en el
///   orden del trazo. Las demás (suburbanas, foráneas) van y vuelven por el mismo camino.
/// - Velocidades: caminar 4.5 km/h, urbano 18 km/h; suburbano/foráneo según su duración típica.
/// - Espera: mitad de la frecuencia (urbano sin dato publicado: 15 min → 7.5 min de espera).
class Planificador {
  Planificador(this.red, {this.lugaresConNombre = const []}) {
    for (var t = 0; t < red.length; t++) {
      final propio = <(int, int), List<int>>{};
      for (var i = 0; i < red[t].puntos.length; i++) {
        final c = _celda(red[t].puntos[i]);
        _rejilla.putIfAbsent(c, () => []).add((t, i));
        propio.putIfAbsent(c, () => []).add(i);
      }
      _porTramo.add(propio);
    }
  }

  /// Construye la red con todo lo que trae la app.
  factory Planificador.desde(DatosBusCol datos, {List<({String nombre, LatLng punto})> lugares = const []}) {
    final tramos = <TramoRed>[
      for (final u in datos.urbanas) TramoRed.urbano(u),
      for (final r in datos.rutas)
        TramoRed.simulado(
          r,
          tarifa: datos.red.operacion(r.id)?.tarifa,
          servicio: datos.red.operacion(r.id)?.servicio ?? 'foráneo',
          // Confirmada = hay empresa identificada y la operación tiene respaldo.
          confirmado: (datos.red.operacion(r.id)?.empresaIds.isNotEmpty ?? false) &&
              datos.red.operacion(r.id)?.certeza != Certeza.porConfirmar,
        ),
    ];
    final nombres = <({String nombre, LatLng punto})>[
      for (final u in datos.urbanas) ...u.paradas.map((p) => (nombre: _titulo(p.nombre), punto: p.punto)),
      for (final p in datos.paradas)
        if (!p.sinNombre) (nombre: p.nombreOsm, punto: p.posicion),
      ...lugares,
    ];
    return Planificador(tramos, lugaresConNombre: nombres);
  }

  final List<TramoRed> red;
  final List<({String nombre, LatLng punto})> lugaresConNombre;
  final _rejilla = <(int, int), List<(int, int)>>{};

  /// Índice por ruta: celda → índices de sus puntos (para saber rápido si una ruta pasa cerca).
  final _porTramo = <Map<(int, int), List<int>>>[];

  /// De todos los puntos cercanos de una ruta, el más cercano de cada "pasada" (una ruta puede pasar
  /// cerca dos veces, p. ej. de ida y de regreso). Reduce decenas de candidatos a uno o dos.
  static List<(int, double)> _pasadas(List<(int, double)> c) {
    final orden = [...c]..sort((a, b) => a.$1.compareTo(b.$1));
    final res = <(int, double)>[];
    var ultimo = -100;
    for (final x in orden) {
      if (x.$1 - ultimo > 8 || res.isEmpty) {
        res.add(x);
      } else if (x.$2 < res.last.$2) {
        res[res.length - 1] = x;
      }
      ultimo = x.$1;
    }
    return res;
  }

  static const caminarMxMin = 75.0; // 4.5 km/h
  static const maxCaminataM = 700.0;
  static const maxTransbordoM = 250.0;
  static const soloCaminarM = 1000.0;
  static const _tamCelda = 0.0025; // ~270 m

  static (int, int) _celda(LatLng p) => ((p.latitude / _tamCelda).floor(), (p.longitude / _tamCelda).floor());

  /// Puntos de la red a menos de [radioM] de [p], agrupados por tramo: tramo → [(índice, metros)].
  Map<int, List<(int, double)>> cercanos(LatLng p, double radioM) {
    final r = (radioM / 270).ceil() + 1;
    final (ci, cj) = _celda(p);
    final res = <int, List<(int, double)>>{};
    for (var di = -r; di <= r; di++) {
      for (var dj = -r; dj <= r; dj++) {
        for (final (t, i) in _rejilla[(ci + di, cj + dj)] ?? const <(int, int)>[]) {
          final d = metrosEntre(p, red[t].puntos[i]);
          if (d <= radioM) res.putIfAbsent(t, () => []).add((i, d));
        }
      }
    }
    return res;
  }

  /// Hasta [maximo] itinerarios de [origen] a [destino], del más rápido al más lento.
  List<Itinerario> planear(LatLng origen, LatLng destino, {int maximo = 3}) {
    final directa = metrosEntre(origen, destino);
    final resultados = <Itinerario>[];
    if (directa <= soloCaminarM * 1.6) {
      resultados.add(Itinerario([PasoCaminar(origen, destino, directa * 1.25)]));
    }
    final cerca0 = cercanos(origen, maxCaminataM).map((t, c) => MapEntry(t, _pasadas(c)));
    final cerca1 = cercanos(destino, maxCaminataM).map((t, c) => MapEntry(t, _pasadas(c)));

    // Directos: misma ruta cerca del origen y del destino.
    for (final t in cerca0.keys.where(cerca1.containsKey)) {
      final mejor = _mejorTramo(t, origen, cerca0[t]!, destino, cerca1[t]!);
      if (mejor != null) resultados.add(mejor);
    }
    // Con un transbordo (si no hay directo o para ofrecer alternativas).
    resultados.addAll(_conTransbordo(origen, destino, cerca0, cerca1));

    // Orden: tiempo, pero las rutas sin confirmar pierden prioridad (no se ocultan).
    resultados.sort((a, b) {
      final c = a.orden.compareTo(b.orden);
      return c != 0 ? c : a.transbordos.compareTo(b.transbordos);
    });
    // Si caminar es mucho más lento que ir en camión, se descarta la caminata larga.
    final enCamion = resultados.where((i) => i.pasos.any((p) => p is PasoCamion));
    if (enCamion.isNotEmpty && directa > soloCaminarM) {
      resultados.removeWhere((i) => i.pasos.every((p) => p is PasoCaminar));
    }
    // Sin repetidos (misma combinación de rutas).
    final vistos = <String>{};
    return [
      for (final i in resultados)
        if (vistos.add(i.firma)) i,
    ].take(maximo).toList();
  }

  /// Mejor par subir/bajar en un tramo (respetando el sentido) para un viaje directo.
  Itinerario? _mejorTramo(int t, LatLng origen, List<(int, double)> sube, LatLng destino, List<(int, double)> baja) {
    final tramo = red[t];
    ({int i, int j, double coste, double caminar0, double caminar1, double viaje})? mejor;
    for (final (i, d0) in sube) {
      for (final (j, d1) in baja) {
        final viaje = tramo.distanciaViaje(i, j);
        if (viaje == null || viaje < 150) continue;
        final coste = (d0 + d1) / caminarMxMin + viaje / tramo.metrosPorMin;
        if (mejor == null || coste < mejor.coste) mejor = (i: i, j: j, coste: coste, caminar0: d0, caminar1: d1, viaje: viaje);
      }
    }
    if (mejor == null) return null;
    return Itinerario([
      PasoCaminar(origen, tramo.puntos[mejor.i], mejor.caminar0),
      _paso(tramo, mejor.i, mejor.j),
      PasoCaminar(tramo.puntos[mejor.j], destino, mejor.caminar1),
    ]);
  }

  List<Itinerario> _conTransbordo(LatLng origen, LatLng destino, Map<int, List<(int, double)>> cerca0, Map<int, List<(int, double)>> cerca1) {
    final salida = <Itinerario>[];
    for (final a in cerca0.keys) {
      for (final b in cerca1.keys) {
        if (a == b) continue;
        final ta = red[a], tb = red[b];
        // Mejor costo para llegar a cada punto de A desde el origen, y de cada punto de B al destino.
        ({double coste, int desde, double caminar})? hastaA(int k) {
          ({double coste, int desde, double caminar})? m;
          for (final (i, d) in cerca0[a]!) {
            final v = ta.distanciaViaje(i, k);
            if (v == null || v < 150) continue;
            final c = d / caminarMxMin + v / ta.metrosPorMin;
            if (m == null || c < m.coste) m = (coste: c, desde: i, caminar: d);
          }
          return m;
        }

        ({double coste, int hasta, double caminar})? desdeB(int k) {
          ({double coste, int hasta, double caminar})? m;
          for (final (j, d) in cerca1[b]!) {
            final v = tb.distanciaViaje(k, j);
            if (v == null || v < 150) continue;
            final c = d / caminarMxMin + v / tb.metrosPorMin;
            if (m == null || c < m.coste) m = (coste: c, hasta: j, caminar: d);
          }
          return m;
        }

        // Puntos donde A y B quedan cerca (se revisa cada 4.º punto de A para que sea rápido).
        ({double coste, int ka, int kb, double cambio, ({double coste, int desde, double caminar}) ia, ({double coste, int hasta, double caminar}) ib})? mejor;
        final celdasB = _porTramo[b];
        for (var ka = 0; ka < ta.puntos.length; ka += 3) {
          // ¿Pasa B a menos de 250 m de este punto de A? (solo celdas vecinas, índice de B)
          final (ci, cj) = _celda(ta.puntos[ka]);
          final cercaB = <(int, double)>[];
          for (var di = -1; di <= 1; di++) {
            for (var dj = -1; dj <= 1; dj++) {
              for (final kb in celdasB[(ci + di, cj + dj)] ?? const <int>[]) {
                final d = metrosEntre(ta.puntos[ka], tb.puntos[kb]);
                if (d <= maxTransbordoM) cercaB.add((kb, d));
              }
            }
          }
          if (cercaB.isEmpty) continue;
          final ia = hastaA(ka);
          if (ia == null) continue;
          for (final (kb, dCambio) in _pasadas(cercaB)) {
            final ib = desdeB(kb);
            if (ib == null) continue;
            final coste = ia.coste + dCambio / caminarMxMin + tb.esperaMin + ib.coste;
            if (mejor == null || coste < mejor.coste) mejor = (coste: coste, ka: ka, kb: kb, cambio: dCambio, ia: ia, ib: ib);
          }
        }
        if (mejor == null) continue;
        salida.add(Itinerario([
          PasoCaminar(origen, ta.puntos[mejor.ia.desde], mejor.ia.caminar),
          _paso(ta, mejor.ia.desde, mejor.ka),
          PasoCaminar(ta.puntos[mejor.ka], tb.puntos[mejor.kb], mejor.cambio, transbordo: true),
          _paso(tb, mejor.kb, mejor.ib.hasta),
          PasoCaminar(tb.puntos[mejor.ib.hasta], destino, mejor.ib.caminar),
        ]));
      }
    }
    return salida;
  }

  PasoCamion _paso(TramoRed t, int i, int j) => PasoCamion(
        tramo: t,
        trazo: t.subtrazo(i, j),
        metros: t.distanciaViaje(i, j)!,
        sube: nombreCercano(t.puntos[i]),
        baja: nombreCercano(t.puntos[j]),
        hacia: t.hacia(i, j, this),
      );

  /// Nombre reconocible cerca de un punto (base de TransCol, parada con nombre o lugar), o null.
  String? nombreCercano(LatLng p, {double radioM = 300}) {
    String? mejor;
    var dMin = radioM;
    for (final l in lugaresConNombre) {
      final d = metrosEntre(p, l.punto);
      if (d < dMin) {
        dMin = d;
        mejor = l.nombre;
      }
    }
    return mejor;
  }

  static String _titulo(String s) => s.isEmpty
      ? s
      : s.toLowerCase().split(' ').map((w) => w.isEmpty ? w : '${w[0].toUpperCase()}${w.substring(1)}').join(' ');
}

/// Distancia en metros (equirectangular local; suficiente para distancias urbanas).
double metrosEntre(LatLng a, LatLng b) {
  final x = (b.longitude - a.longitude) * 111320 * math.cos((a.latitude + b.latitude) / 2 * math.pi / 180);
  final y = (b.latitude - a.latitude) * 111320;
  return math.sqrt(x * x + y * y);
}

/// Una ruta de la red, con su trazo rellenado cada ~25 m y distancias acumuladas.
class TramoRed {
  TramoRed({
    required this.id,
    required this.nombre,
    required this.sigla,
    required this.color,
    required this.servicio,
    required this.circuito,
    required List<LatLng> trazo,
    required this.metrosPorMin,
    required this.esperaMin,
    required this.esperaEstimada,
    required this.tarifa,
    this.rutaAppId,
    this.urbanaId,
    this.confirmado = true,
  }) {
    puntos = _rellenar(trazo, 25);
    acumulado = [0];
    for (var i = 1; i < puntos.length; i++) {
      acumulado.add(acumulado.last + metrosEntre(puntos[i - 1], puntos[i]));
    }
  }

  factory TramoRed.urbano(RutaUrbana u) {
    final cierra = metrosEntre(u.trazo.first, u.trazo.last) < 300;
    return TramoRed(
      id: u.id,
      nombre: u.nombre,
      sigla: u.nombre.replaceFirst(RegExp(r'^ruta\s*', caseSensitive: false), ''),
      color: u.color ?? 0xFF6B7280,
      servicio: 'urbano',
      circuito: cierra,
      trazo: u.trazo,
      metrosPorMin: 300, // ~18 km/h con paradas
      esperaMin: (u.cadaMin ?? 15) / 2,
      esperaEstimada: u.cadaMin == null,
      tarifa: r'$12 ($6 preferencial)',
      urbanaId: u.id,
    );
  }

  factory TramoRed.simulado(Ruta r, {String? tarifa, required String servicio, bool confirmado = true}) {
    final minutos = r.minutosOsrm * 1.35 + r.metros / (r.tipo == TipoRuta.metropolitana ? 1500 : 5000) * .5;
    return TramoRed(
      id: r.id,
      nombre: r.nombre,
      sigla: r.sigla,
      color: _colores[r.id] ?? 0xFF4B5563,
      servicio: servicio,
      circuito: false,
      trazo: r.trazo,
      metrosPorMin: r.metros / minutos,
      esperaMin: r.cadaMin / 2,
      esperaEstimada: true, // horarios de demostración
      tarifa: tarifa,
      rutaAppId: r.id,
      confirmado: confirmado,
    );
  }

  // Mismos colores que lib/core/tema.dart (sin importar Flutter: el planificador es Dart puro).
  static const _colores = {
    'villa_de_alvarez': 0xFF2557B8, 'comala': 0xFF0E7C86, 'coquimatlan': 0xFF3F7A3A, 'cuauhtemoc': 0xFF7A6A12,
    'tecoman': 0xFFB0472A, 'manzanillo': 0xFF9B2F62, 'minatitlan': 0xFF6447A6, 'ixtlahuacan': 0xFF4B5563,
    'foranea_guadalajara': 0xFF1D3F8F, 'foranea_manzanillo': 0xFF0B6E69, 'foranea_cd_guzman': 0xFF8A4B08,
  };

  final String id;
  final String nombre;
  final String sigla;
  final int color;
  final String servicio;
  final bool circuito;
  final double metrosPorMin;
  final double esperaMin;
  final bool esperaEstimada;
  final String? tarifa;
  final String? rutaAppId;
  final String? urbanaId;

  /// false si la ruta o su empresa están "por confirmar" en red.json.
  final bool confirmado;
  late final List<LatLng> puntos;
  late final List<double> acumulado;

  double get largo => acumulado.last;

  /// Metros de viaje de i a j. Circuito: hacia adelante (con vuelta). Ida y vuelta: en cualquier sentido.
  double? distanciaViaje(int i, int j) {
    final d = acumulado[j] - acumulado[i];
    if (circuito) return d >= 0 ? d : d + largo;
    return d.abs();
  }

  /// Puntos del recorrido de i a j (para dibujarlo).
  List<LatLng> subtrazo(int i, int j) {
    if (!circuito) return i <= j ? puntos.sublist(i, j + 1) : puntos.sublist(j, i + 1).reversed.toList();
    if (i <= j) return puntos.sublist(i, j + 1);
    return [...puntos.sublist(i), ...puntos.sublist(0, j + 1)];
  }

  /// Texto de sentido: "hacia (lugar)" con el punto con nombre más lejano del recorrido.
  String hacia(int i, int j, Planificador p) {
    if (!circuito) {
      // Ida (hacia el destino de la ruta) o regreso (hacia la terminal).
      return j > i ? 'hacia $nombre' : 'de regreso hacia la terminal';
    }
    final tramo = subtrazo(i, j);
    for (var k = tramo.length - 1; k >= 0; k -= 8) {
      final n = p.nombreCercano(tramo[k], radioM: 400);
      if (n != null) return 'hacia $n';
    }
    return 'en su sentido de circulación';
  }

  static List<LatLng> _rellenar(List<LatLng> trazo, double cadaM) {
    final out = <LatLng>[trazo.first];
    for (var k = 1; k < trazo.length; k++) {
      final a = trazo[k - 1], b = trazo[k];
      final n = (metrosEntre(a, b) / cadaM).floor();
      for (var s = 1; s <= n; s++) {
        final f = s / (n + 1);
        out.add(LatLng(a.latitude + (b.latitude - a.latitude) * f, a.longitude + (b.longitude - a.longitude) * f));
      }
      out.add(b);
    }
    return out;
  }
}

sealed class Paso {
  const Paso();
  double get minutos;
}

class PasoCaminar extends Paso {
  const PasoCaminar(this.desde, this.hasta, this.metros, {this.transbordo = false});
  final LatLng desde;
  final LatLng hasta;
  final double metros;

  /// Caminata entre dos camiones.
  final bool transbordo;

  @override
  double get minutos => metros / Planificador.caminarMxMin;
}

class PasoCamion extends Paso {
  const PasoCamion({required this.tramo, required this.trazo, required this.metros, required this.sube, required this.baja, required this.hacia});
  final TramoRed tramo;
  final List<LatLng> trazo;
  final double metros;
  final String? sube;
  final String? baja;
  final String hacia;

  double get minutosViaje => metros / tramo.metrosPorMin;
  @override
  double get minutos => tramo.esperaMin + minutosViaje;
}

/// Un itinerario completo (caminar, camión, [transbordo, camión], caminar).
class Itinerario {
  Itinerario(this.pasos);
  final List<Paso> pasos;

  double get minutos => pasos.fold(0.0, (s, p) => s + p.minutos);

  /// Para ordenar: tiempo + 15 min si usa una ruta por confirmar.
  double get orden => minutos + (camiones.any((c) => !c.tramo.confirmado) ? 15 : 0);
  bool get usaRutaPorConfirmar => camiones.any((c) => !c.tramo.confirmado);
  double get metrosCaminando => pasos.whereType<PasoCaminar>().fold(0.0, (s, p) => s + p.metros);
  List<PasoCamion> get camiones => pasos.whereType<PasoCamion>().toList();
  int get transbordos => math.max(0, camiones.length - 1);
  bool get soloCaminar => camiones.isEmpty;
  bool get tiempoEstimado => camiones.any((c) => c.tramo.esperaEstimada);
  String get firma => soloCaminar ? 'caminar' : camiones.map((c) => c.tramo.id).join('>');
}
