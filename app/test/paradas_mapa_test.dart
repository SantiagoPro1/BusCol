import 'package:buscol/data/modelos.dart';
import 'package:buscol/data/repositorio.dart';
import 'package:buscol/features/comun.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DatosBusCol datos;
  setUpAll(() async => datos = await cargarDatos(rootBundle));

  test('las paradas del mapa están sobre la ruta, sin duplicados ni encima de terminales', () {
    final visibles = paradasEnMapa(datos);
    const d = Distance();
    expect(visibles, isNotEmpty);
    for (final x in visibles) {
      final paso = x.parada.rutas.firstWhere((p) => p.rutaId == x.ruta.id);
      expect(paso.distanciaM, lessThanOrEqualTo(80), reason: x.parada.id);
      expect(d(x.punto, x.parada.posicion), lessThanOrEqualTo(85), reason: 'pegada al trazo: ${x.parada.id}');
      expect(d(x.punto, datos.central), greaterThan(100), reason: 'no encima de Los Rojos: ${x.parada.id}');
    }
    final porRuta = <String, List<ParadaEnMapa>>{};
    for (final x in visibles) {
      porRuta.putIfAbsent(x.ruta.id, () => []).add(x);
    }
    for (final lista in porRuta.values) {
      lista.sort((a, b) => a.avance.compareTo(b.avance));
      for (var i = 1; i < lista.length; i++) {
        expect((lista[i].avance - lista[i - 1].avance) * lista[i].ruta.metros, greaterThanOrEqualTo(60));
      }
    }
    // Menos puntos que paradas en corredor (antes se dibujaban todas).
    expect(visibles.length, lessThan(datos.paradasConServicio.length));
  });
}
