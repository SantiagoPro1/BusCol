import 'package:buscol/core/hora.dart';
import 'package:buscol/data/modelos.dart';
import 'package:buscol/data/repositorio.dart';
import 'package:buscol/gps/gps_traccar.dart';
import 'package:buscol/gps/simulador_gps.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

class _ClienteFalso implements ClienteTraccar {
  List<PosicionGps> lista = [];
  @override
  Future<List<PosicionGps>> posiciones() async => lista;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DatosBusCol datos;
  late FuenteMixta fuente;
  late SimuladorGps sim;
  const config = ConfigPiloto(servidor: 'http://x', token: null, dispositivos: {
    'cel-1': (rutaId: 'comala', unidad: 'COM-01'),
    'cel-2': (rutaId: 'comala', unidad: 'COM-02'),
  });

  PosicionGps en(String uid, double f, {Duration hace = const Duration(seconds: 5), double desvioLon = 0}) {
    final (p, rumbo) = sim.trazo('comala').puntoEn(f);
    return PosicionGps(
      uniqueId: uid,
      posicion: LatLng(p.latitude, p.longitude + desvioLon),
      hora: ahoraColima().subtract(hace),
      velocidadKmh: 30,
      rumbo: rumbo,
    );
  }

  setUp(() async {
    datos = await cargarDatos(rootBundle);
    sim = SimuladorGps(datos.rutas);
    fuente = FuenteMixta(config: config, cliente: _ClienteFalso(), simulador: sim, rutas: datos.rutas, factores: datos.factores);
  });

  test('proyectar devuelve el avance de un punto sobre el trazo', () {
    final t = sim.trazo('comala');
    final (p, _) = t.puntoEn(.4);
    final r = t.proyectar(p);
    expect(r.avance, closeTo(.4, 1e-3));
    expect(r.distanciaM, lessThan(1));
    expect(t.proyectar(const LatLng(19.5, -103.2)).distanciaM, greaterThan(10000));
  });

  test('detecta ida y regreso por cómo cambia el avance', () {
    fuente.recibir(en('cel-1', .20));
    fuente.recibir(en('cel-1', .25));
    fuente.recibir(en('cel-2', .60));
    fuente.recibir(en('cel-2', .55));
    final unidades = {for (final u in fuente.unidadesReales()) u.viaje.unidad: u};
    expect(unidades['COM-01']!.sentido, Sentido.ida);
    expect(unidades['COM-02']!.sentido, Sentido.regreso);
    expect(unidades.values.every((u) => u.real), isTrue);
  });

  test('sin señal reciente no se muestra; fuera de ruta se marca', () {
    fuente.recibir(en('cel-1', .3, hace: const Duration(minutes: 10)));
    expect(fuente.unidadesReales(), isEmpty);
    fuente.recibir(en('cel-2', .3, desvioLon: .015)); // ~1.6 km al este (la ruta va al norte)
    expect(fuente.unidadesReales().single.fueraDeRuta, isTrue);
  });

  test('la ruta del piloto usa solo camiones reales; las demás siguen simuladas', () {
    fuente.recibir(en('cel-1', .3));
    final ahora = ahoraColima();
    final todas = fuente.unidadesEn(ahora);
    expect(todas.where((u) => u.viaje.rutaId == 'comala').every((u) => u.real), isTrue);
    expect(todas.where((u) => u.viaje.rutaId != 'comala').every((u) => !u.real), isTrue);
  });

  test('ETA: un camión real de ida antes de la parada llega en el futuro, en orden', () {
    final parada = datos.parada('osm_node_4038926886')!; // Bodega Aurrera, avance ≈ 0.19 en Comala
    fuente.recibir(en('cel-1', .05));
    fuente.recibir(en('cel-1', .08));
    final llegadas = fuente.proximasLlegadas(parada, ahoraColima(), rutaId: 'comala');
    final real = llegadas.firstWhere((l) => l.viaje.unidad == 'COM-01');
    expect(real.estado, EstadoLlegada.enCamino);
    expect(real.hora.isAfter(ahoraColima()), isTrue);
    // ~11 % del recorrido con la duración típica (≈ 20–25 min) ⇒ unos 2–3 minutos.
    expect(real.hora.difference(ahoraColima()).inSeconds, inInclusiveRange(60, 300));
    for (var i = 1; i < llegadas.length; i++) {
      expect(llegadas[i].hora.isBefore(llegadas[i - 1].hora), isFalse);
    }
  });

  test('un camión que ya pasó la parada o va de regreso no cuenta como llegada', () {
    final parada = datos.parada('osm_node_4038926886')!;
    fuente.recibir(en('cel-1', .50));
    fuente.recibir(en('cel-1', .52));
    fuente.recibir(en('cel-2', .15));
    fuente.recibir(en('cel-2', .10)); // de regreso
    final llegadas = fuente.proximasLlegadas(parada, ahoraColima(), rutaId: 'comala');
    expect(llegadas.where((l) => l.viaje.unidad.startsWith('COM-0')), isEmpty);
  });

  test('ConfigPiloto: apagado por defecto (activo=false y sin TRACCAR_URL)', () {
    expect(ConfigPiloto.desde({'activo': false, 'servidor': 'http://localhost:8082', 'dispositivos': []}), isNull);
    final c = ConfigPiloto.desde({
      'activo': true,
      'servidor': 'http://localhost:8082/',
      'dispositivos': [
        {'uniqueId': 'a', 'ruta': 'comala', 'unidad': 'A'},
      ],
    })!;
    expect(c.servidor, 'http://localhost:8082');
    expect(c.rutas, {'comala'});
  });

  test('reconoce sola los celulares de la app BusCol Piloto por su identificador', () {
    final c = ConfigPiloto.desde({
      'activo': true,
      'servidor': 'http://x:8082',
      'rutas': ['comala', 'foranea_guadalajara'],
      'dispositivos': [],
    })!;
    expect(c.destinoDe('buscol-comala-01'), (rutaId: 'comala', unidad: 'COM-01'));
    expect(c.destinoDe('buscol-foranea_guadalajara-3'), (rutaId: 'foranea_guadalajara', unidad: 'GUA-03'));
    expect(c.destinoDe('buscol-tecoman-01'), isNull, reason: 'Tecomán no está en el piloto');
    expect(c.destinoDe('celular-de-alguien'), isNull);
    expect(c.rutas, {'comala', 'foranea_guadalajara'});
  });
}
