import 'package:buscol_piloto/rutas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('el identificador lleva la ruta y la unidad, y se puede leer de vuelta', () {
    expect(identificador('comala', 1), 'buscol-comala-01');
    expect(identificador('foranea_guadalajara', 12), 'buscol-foranea_guadalajara-12');
    expect(leerIdentificador('buscol-comala-01'), ('comala', 1));
    expect(leerIdentificador('buscol-foranea_guadalajara-12'), ('foranea_guadalajara', 12));
    expect(leerIdentificador('celular-de-juan'), isNull);
  });

  test('todas las rutas del piloto tienen id único', () {
    expect(rutasPiloto.map((r) => r.id).toSet().length, rutasPiloto.length);
  });
}
