import 'package:buscol_piloto/emisor.dart';
import 'package:buscol_piloto/logica.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('envía, guarda en cola sin señal y reenvía en orden al reconectar', () async {
    SharedPreferences.setMockInitialValues({'servidor': 'http://srv:5055', 'dispositivo': 'buscol-com-01'});
    var hayRed = true;
    final recibidas = <String>[];
    final cliente = MockClient((r) async {
      if (!hayRed) throw http.ClientException('sin red');
      recibidas.add(r.url.queryParameters['lat']!);
      return http.Response('ok', 200);
    });
    final e = Emisor(await SharedPreferences.getInstance(), cliente: cliente);
    final t0 = DateTime.utc(2026, 11, 26, 15);
    Lectura en(int s, double lat) => Lectura(lat: lat, lon: -103.74, hora: t0.add(Duration(seconds: s)), velocidadMs: 8, precisionM: 6);

    await e.recibirLectura(en(0, 19.2500));
    expect(recibidas, ['19.250000']);

    await e.recibirLectura(en(10, 19.2501)); // ~11 m: se ahorra
    expect(e.descartadas, 1);

    hayRed = false;
    await e.recibirLectura(en(20, 19.2505));
    await e.recibirLectura(en(30, 19.2510));
    expect(e.cola.length, 2);
    expect(e.ultimoError, isNotNull);

    hayRed = true;
    await e.reintentar();
    expect(e.cola.isEmpty, isTrue);
    expect(recibidas, ['19.250000', '19.250500', '19.251000']); // en orden
    expect(e.enviadosHoy, 3);
    expect(e.bytesHoy, greaterThan(0));

    // La cola sobrevive a cerrar la app.
    hayRed = false;
    await e.recibirLectura(en(40, 19.2515));
    final e2 = Emisor(await SharedPreferences.getInstance(), cliente: cliente);
    expect(e2.cola.length, 1);
  });
}
