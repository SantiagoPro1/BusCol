import 'package:buscol/data/modelos.dart';
import 'package:buscol/data/repositorio.dart';
import 'package:buscol/features/viaje/viaje_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DatosBusCol datos;
  setUpAll(() async => datos = await cargarDatos(rootBundle));

  test('busca por apodo, sin acentos y por inicio de palabra', () {
    expect(datos.guia.buscar('coqui').first.id, 'coquimatlan');
    expect(datos.guia.buscar('TECOMAN').first.id, 'tecoman');
    expect(datos.guia.buscar('manza').first.id, 'manzanillo');
    expect(datos.guia.buscar('gdl').first.id, 'guadalajara');
    expect(datos.guia.buscar('juarez').map((d) => d.id), contains('pueblo_juarez'));
    expect(datos.guia.buscar('zzz'), isEmpty);
    expect(datos.guia.buscar('  '), isEmpty);
  });

  test('todas las opciones apuntan a empresas y terminales que existen', () {
    for (final d in datos.guia.destinos) {
      expect(d.opciones, isNotEmpty, reason: d.id);
      for (final o in d.opciones) {
        if (o.empresaId != null) expect(datos.red.empresa(o.empresaId), isNotNull, reason: '${d.id}: ${o.empresaId}');
        if (o.terminalId != null) expect(datos.red.terminal(o.terminalId), isNotNull, reason: '${d.id}: ${o.terminalId}');
        expect(o.fuentes, isNotEmpty, reason: '${d.id}: cada dato necesita fuente');
      }
    }
    for (final c in datos.guia.comoLlegar.keys) {
      expect(datos.red.terminal(c), isNotNull, reason: c);
    }
  });

  test('recomienda lo confirmado antes que lo pendiente', () {
    final tecoman = ViajePage.ordenar(datos, datos.guia.destino('tecoman')!);
    expect(tecoman.first.certeza, Certeza.confirmado);
    expect(tecoman.last.empresaId, 'rapidos_colima'); // terminal por confirmar
    final coqui = ViajePage.ordenar(datos, datos.guia.destino('coquimatlan')!);
    expect(coqui.first.terminalId, 'los_rojos');
    expect(ViajePage.rutaDeApp(datos, datos.guia.destino('coquimatlan')!, coqui.first)?.id, 'coquimatlan');
  });

  test('Villa de Álvarez se recomienda en camión urbano', () {
    final villa = ViajePage.ordenar(datos, datos.guia.destino('villa_de_alvarez')!);
    expect(villa.first.empresaId, 'urbano');
    expect(villa.first.tarifa, contains(r'$12'));
  });
}
