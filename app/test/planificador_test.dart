import 'package:buscol/data/modelos.dart';
import 'package:buscol/data/repositorio.dart';
import 'package:buscol/viajes/planificador.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DatosBusCol datos;
  late Planificador p;
  setUpAll(() async {
    datos = await cargarDatos(rootBundle);
    p = Planificador.desde(datos);
  });

  LatLng mover(LatLng x, double norteM, double esteM) => LatLng(x.latitude + norteM / 111320, x.longitude + esteM / 105000);
  // BusCol ya no trae rutas urbanas de TransCol (están en BusCol Urbano). La lógica de circuitos y
  // transbordos se prueba con rutas sintéticas, como las que daría un GTFS oficial.
  RutaUrbana sintetica(String id, List<LatLng> trazo) =>
      RutaUrbana(id: id, nombre: 'Ruta $id', descripcion: '', color: null, cadaMin: 10, trazo: trazo, paradas: const []);
  final cuadro = sintetica('C', const [
    LatLng(19.240, -103.730), LatLng(19.240, -103.700), LatLng(19.270, -103.700), LatLng(19.270, -103.730), LatLng(19.2401, -103.730),
  ]);
  final sintetico = Planificador([TramoRed.urbano(cuadro)]);
  TramoRed circuito() => sintetico.red.single;

  test('la red trae suburbanas y foráneas simuladas (ida y vuelta) y ninguna urbana de TransCol', () {
    expect(datos.urbanas, isEmpty);
    expect(p.red.where((t) => t.servicio == 'suburbano'), isNotEmpty);
    expect(p.red.where((t) => t.servicio == 'foráneo'), isNotEmpty);
    expect(p.red.every((t) => !t.circuito), isTrue);
    // Trazos rellenados: ningún salto mayor a ~25 m.
    for (final t in p.red) {
      for (var i = 1; i < t.puntos.length; i++) {
        expect(metrosEntre(t.puntos[i - 1], t.puntos[i]), lessThan(30));
      }
    }
  });

  test('viaje directo: sube antes de bajar en el sentido del circuito y camina poco', () {
    final t = circuito();
    final i = t.puntos.length ~/ 5, j = t.puntos.length * 3 ~/ 5;
    final planes = sintetico.planear(mover(t.puntos[i], 60, 0), mover(t.puntos[j], 0, 60));
    final directo = planes.firstWhere((x) => x.camiones.length == 1);
    final c = directo.camiones.single;
    expect(directo.metrosCaminando, lessThan(2 * Planificador.maxCaminataM));
    // El recorrido sigue el orden del trazo: no da la vuelta entera.
    expect(c.metros, lessThan(t.largo));
    expect(c.trazo.length, greaterThan(2));
  });

  test('en un circuito, un destino "atrás" del origen se alcanza dando la vuelta hacia adelante', () {
    final t = circuito();
    final i = t.puntos.length * 4 ~/ 5, j = t.puntos.length ~/ 5;
    expect(t.distanciaViaje(i, j)!, closeTo(t.largo - (t.acumulado[i] - t.acumulado[j]), 1));
    expect(t.subtrazo(i, j).first, t.puntos[i]);
    expect(t.subtrazo(i, j).last, t.puntos[j]);
  });

  test('ida y vuelta: se puede viajar en ambos sentidos', () {
    final t = p.red.firstWhere((t) => !t.circuito);
    expect(t.distanciaViaje(100, 10), t.distanciaViaje(10, 100));
    expect(t.subtrazo(100, 10).first, t.puntos[100]);
  });

  test('a menos de 1 km recomienda caminar', () {
    final o = circuito().puntos.first;
    final planes = sintetico.planear(o, mover(o, 500, 0));
    expect(planes.first.soloCaminar, isTrue);
  });

  test('cuando no hay ruta directa ofrece un transbordo con cambio a ≤ 250 m', () {
    // Dos rutas en "L": una de oeste a este y otra de sur a norte que empieza donde acaba la primera.
    final este = sintetica('A', const [LatLng(19.240, -103.770), LatLng(19.240, -103.700)]);
    final norte = sintetica('B', const [LatLng(19.2405, -103.7002), LatLng(19.290, -103.700)]);
    final planes = Planificador([TramoRed.urbano(este), TramoRed.urbano(norte)])
        .planear(const LatLng(19.2405, -103.768), const LatLng(19.288, -103.7005));
    expect(planes, isNotEmpty);
    final conTransbordo = planes.first;
    expect(conTransbordo.transbordos, 1);
    final cambio = conTransbordo.pasos.whereType<PasoCaminar>().firstWhere((x) => x.transbordo);
    expect(cambio.metros, lessThanOrEqualTo(Planificador.maxTransbordoM));
    expect(conTransbordo.camiones, hasLength(2));
  });

  test('desde Villa de Álvarez se puede llegar en camión a la Central Los Rojos', () {
    final r = datos.rutas.firstWhere((r) => r.id == 'villa_de_alvarez');
    final planes = p.planear(r.trazo.last, datos.central);
    expect(planes, isNotEmpty);
    expect(planes.first.minutos, lessThan(120));
  });

  test('el buscador de lugares ignora acentos y prefiere coincidencias al inicio', () {
    final lugares = [
      Lugar(nombre: 'Colonia El Moralete', alias: const [], categoria: 'colonia', municipio: 'Colima', punto: const LatLng(19.25, -103.72)),
      Lugar(nombre: 'Instituto Tecnológico de Colima', alias: const ['tec'], categoria: 'universidad', municipio: 'Villa de Álvarez', punto: const LatLng(19.26, -103.72)),
      Lugar(nombre: 'Universidad de Colima', alias: const ['udc', 'udec'], categoria: 'universidad', municipio: 'Colima', punto: const LatLng(19.24, -103.70)),
    ];
    expect(Lugar.buscar(lugares, 'udc').single.nombre, 'Universidad de Colima');
    expect(Lugar.buscar(lugares, 'tec').first.nombre, 'Instituto Tecnológico de Colima');
    expect(Lugar.buscar(lugares, 'tecnologico').first.nombre, 'Instituto Tecnológico de Colima');
    expect(Lugar.buscar(lugares, 'moralete').single.categoria, 'colonia');
  });

  test('caso real: de la Central Los Rojos a Comala recomienda la ruta suburbana', () {
    final comala = datos.rutas.firstWhere((r) => r.id == 'comala');
    final planes = Planificador.desde(datos, lugares: [for (final l in datos.lugares) (nombre: l.nombre, punto: l.punto)])
        .planear(datos.central, comala.trazo.last);
    expect(planes, isNotEmpty);
    final mejor = planes.first;
    expect(mejor.camiones, isNotEmpty);
    expect(mejor.camiones.first.tramo.servicio, 'suburbano');
    expect(mejor.metrosCaminando, lessThan(1600));
  });

  test('el buscador real encuentra la UdeC, el Tec, el IMSS y colonias', () {
    expect(Lugar.buscar(datos.lugares, 'udc').first.nombre, startsWith('Universidad de Colima'));
    expect(Lugar.buscar(datos.lugares, 'tec').first.nombre, contains('Tecnológico'));
    expect(Lugar.buscar(datos.lugares, 'imss'), isNotEmpty);
    expect(Lugar.buscar(datos.lugares, 'zentralia').first.categoria, 'compras');
    expect(datos.lugares.where((l) => l.categoria == 'colonia'), isNotEmpty);
  });

  test('para llegar a una terminal no recomienda primero una ruta por confirmar si hay otra opción', () {
    final udc = Lugar.buscar(datos.lugares, 'campus central').first;
    final planes = Planificador.desde(datos).planear(udc.punto, datos.central);
    expect(planes, isNotEmpty);
    if (planes.any((x) => !x.usaRutaPorConfirmar)) expect(planes.first.usaRutaPorConfirmar, isFalse);
  });
}
