import 'dart:convert';

import 'package:buscol/viajes/busqueda_en_linea.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('lee resultados de Photon (calles y lugares) limitados a Colima', () async {
    Uri? pedido;
    final respuesta = {
      'features': [
        {'geometry': {'coordinates': [-103.705438, 19.272703]}, 'properties': {'name': 'Avenida Constitución', 'city': 'Colima', 'osm_key': 'highway'}},
        {'geometry': {'coordinates': [-103.72, 19.25]}, 'properties': {'street': 'Calle Madero', 'housenumber': '120', 'city': 'Colima', 'osm_key': 'place'}},
        {'geometry': {'coordinates': [-103.7]}, 'properties': {'name': 'Sin coordenadas'}},
        {'geometry': {'coordinates': [-103.7, 19.2]}, 'properties': {}},
      ],
    };
    final b = BuscadorEnLinea(MockClient((r) async {
      pedido = r.url;
      return http.Response.bytes(utf8.encode(jsonEncode(respuesta)), 200, headers: {'content-type': 'application/json; charset=utf-8'});
    }));
    final r = await b.buscar('constitucion');
    expect(pedido!.queryParameters['bbox'], '-104.75,18.65,-103.45,19.55');
    expect(r.map((l) => l.nombre), ['Avenida Constitución', 'Calle Madero 120']);
    expect(r.first.categoria, 'calle');
    expect(r.first.punto.latitude, closeTo(19.2727, 1e-4));
  });

  test('si el servicio falla devuelve vacío (se queda con el catálogo local)', () async {
    final b = BuscadorEnLinea(MockClient((_) async => http.Response('error', 503)));
    expect(await b.buscar('x'), isEmpty);
  });
}
