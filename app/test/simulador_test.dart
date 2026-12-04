import 'package:buscol/core/hora.dart';
import 'package:buscol/data/modelos.dart';
import 'package:buscol/data/repositorio.dart';
import 'package:buscol/gps/simulador_gps.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DatosBusCol datos;
  late SimuladorGps gps;
  final lunes = DateTime.utc(2026, 11, 9);
  final sabado = DateTime.utc(2026, 11, 14);

  setUpAll(() async {
    datos = await cargarDatos(rootBundle);
    gps = SimuladorGps(datos.rutas);
  });

  test('carga los datos reales del repo', () {
    expect(datos.rutas, hasLength(8 + 3)); // 8 del repo + 3 corridas de la Foránea
    expect(datos.paradas, hasLength(161));
    expect(datos.factores, hasLength(32));
    // Mismo conteo de paradas por corredor de 300 m que la capa Oro.
    for (final c in datos.cobertura) {
      final n = datos.paradas.where((p) => p.rutas.any((r) => r.rutaId == c.rutaId)).length;
      expect(n, c.paradasEnCorredor, reason: c.rutaId);
    }
  });

  test('una parada conocida de Comala queda asignada a su ruta', () {
    final p = datos.parada('osm_node_4038926886')!; // Parada de Bodega Aurrera
    final paso = p.rutas.firstWhere((r) => r.rutaId == 'comala');
    expect(paso.avance, closeTo(0.188, 0.01));
  });

  test('el simulador es determinista', () {
    final a = SimuladorGps.generarViajes(datos.ruta('comala'), lunes, semilla: 'comala|2026-11-09');
    final b = SimuladorGps(datos.rutas).viajesDelDia('comala', lunes);
    expect([for (final v in a) v.llegadaReal], [for (final v in b) v.llegadaReal]);
    expect(a.first.unidad, 'SIM-COM-01');
    expect(a.first.salidaProgramada, DateTime.utc(2026, 11, 9, 5, 30));
  });

  test('hora pico tarda más que hora valle y el fin de semana menos', () {
    double promedio(Iterable<Viaje> vs) => vs.map((v) => v.minutos - (v.incidente ? 25 : 0)).reduce((a, b) => a + b) / vs.length;
    for (final r in datos.rutas.where((r) => r.tipo == TipoRuta.metropolitana)) {
      final vs = gps.viajesDelDia(r.id, lunes).where((v) => !v.incidente);
      final pico = vs.where((v) => esPico(v.salidaProgramada.hour));
      final valle = vs.where((v) => !esPico(v.salidaProgramada.hour));
      expect(promedio(pico), greaterThan(promedio(valle)), reason: r.id);
    }
    final semana = gps.viajesDelDia('tecoman', lunes).where((v) => !v.incidente && !esPico(v.salidaProgramada.hour));
    final finde = gps.viajesDelDia('tecoman', sabado).where((v) => !v.incidente && !esPico(v.salidaProgramada.hour));
    expect(promedio(finde), lessThan(promedio(semana)));
  });

  test('posicion sobre la polilínea (mismos casos que gps_simulado.py --test)', () {
    final linea = Trazo(const [LatLng(0, 0), LatLng(1, 0), LatLng(3, 0)]);
    expect(linea.puntoEn(0).$1, const LatLng(0, 0));
    expect(linea.puntoEn(1).$1, const LatLng(3, 0));
    expect(linea.puntoEn(.5).$1.latitude, closeTo(1.5, 1e-9));
    expect(linea.puntoEn(.5).$2, closeTo(0, 1e-9)); // rumbo norte
  });

  test('unidades en circulación a media mañana y ninguna de madrugada', () {
    final unidades = gps.unidadesEn(DateTime.utc(2026, 11, 9, 10, 0));
    expect(unidades, isNotEmpty);
    expect(unidades.every((u) => u.progreso >= 0 && u.progreso <= 1), isTrue);
    expect(gps.unidadesEn(DateTime.utc(2026, 11, 9, 3, 0)), isEmpty);
  });

  test('ETA: un camión en camino llega a la parada cuando su progreso alcanza el avance de la parada', () {
    final parada = datos.parada('osm_node_4038926886')!;
    final t = gps.viajesDelDia('comala', lunes)[10].salidaReal.add(const Duration(seconds: 30));
    final llegadas = gps.proximasLlegadas(parada, t, rutaId: 'comala');
    expect(llegadas, isNotEmpty);
    expect(llegadas.every((l) => !l.hora.isBefore(t)), isTrue);
    for (var i = 1; i < llegadas.length; i++) {
      expect(llegadas[i].hora.isBefore(llegadas[i - 1].hora), isFalse);
    }
    final enCamino = llegadas.firstWhere((l) => l.estado == EstadoLlegada.enCamino);
    final avance = parada.rutas.firstWhere((r) => r.rutaId == 'comala').avance;
    expect(enCamino.viaje.progresoEn(enCamino.hora), closeTo(avance, 1e-3));
  });

  test('de noche ofrece las salidas de mañana', () {
    final parada = datos.parada('osm_node_4038926886')!;
    final llegadas = gps.proximasLlegadas(parada, DateTime.utc(2026, 11, 9, 23, 30));
    expect(llegadas, isNotEmpty);
    expect(llegadas.first.hora.day, 10);
  });
}
