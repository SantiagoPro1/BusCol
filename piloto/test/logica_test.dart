import 'package:buscol_piloto/logica.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const c = Config(servidor: 'http://x:5055', dispositivo: 'buscol-com-01');
  final t0 = DateTime.utc(2026, 11, 26, 15);
  Lectura en(int s, double lat, {double v = 8, double rumbo = 0, double prec = 8}) =>
      Lectura(lat: lat, lon: -103.74, hora: t0.add(Duration(seconds: s)), velocidadMs: v, rumbo: rumbo, precisionM: prec);

  test('la primera lectura siempre se manda', () => expect(debeEnviar(null, en(0, 19.25), c), isTrue));

  test('no manda si avanzó poco; sí al pasar la distancia mínima', () {
    final a = en(0, 19.25);
    expect(debeEnviar(a, en(10, 19.25010), c), isFalse); // ~11 m
    expect(debeEnviar(a, en(10, 19.25030), c), isTrue); // ~33 m
  });

  test('respeta el intervalo mínimo aunque se haya movido', () {
    expect(debeEnviar(en(0, 19.25), en(2, 19.2505), c), isFalse);
  });

  test('latido: detenido manda cada 2 min, en movimiento cada minuto', () {
    final a = en(0, 19.25, v: 0);
    expect(debeEnviar(a, en(90, 19.25, v: 0), c), isFalse);
    expect(debeEnviar(a, en(121, 19.25, v: 0), c), isTrue);
    expect(debeEnviar(en(0, 19.25), en(61, 19.25), c), isTrue);
  });

  test('una vuelta cuenta aunque no llegue a la distancia mínima', () {
    expect(debeEnviar(en(0, 19.25, rumbo: 10), en(8, 19.25013, rumbo: 80), c), isTrue);
  });

  test('ignora lecturas muy imprecisas', () {
    expect(debeEnviar(en(0, 19.25), en(10, 19.2510, prec: 250), c), isFalse);
  });

  test('la consulta es corta (protocolo OsmAnd) y el gasto por envío es de cientos de bytes', () {
    final q = en(0, 19.243830, v: 10, rumbo: 271).consulta('buscol-com-01');
    expect(q, contains('id=buscol-com-01'));
    expect(q, contains('lat=19.243830'));
    expect(q, contains('speed=19.4')); // 10 m/s en nudos
    expect(bytesPorEnvio(q), lessThan(500));
    // Un turno de 10 h mandando cada ~30 s gasta < 1 MB.
    expect(bytesPorEnvio(q) * 1200, lessThan(1024 * 1024));
  });

  test('la cola guarda en orden y no crece sin límite', () {
    final cola = Cola();
    for (var i = 0; i < Cola.maximo + 50; i++) {
      cola.agregar('q$i');
    }
    expect(cola.length, Cola.maximo);
    expect(cola.primera, 'q50');
  });

  test('formato de bytes legible', () {
    expect(formatoBytes(800), '800 B');
    expect(formatoBytes(35328), '34.5 KB');
  });
}

