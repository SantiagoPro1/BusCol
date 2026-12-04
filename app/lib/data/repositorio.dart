import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart';

import 'modelos.dart';

/// Carga los datos reales exportados del repo (app/tool/exportar_assets.py).
Future<DatosBusCol> cargarDatos([AssetBundle? bundle]) async {
  final b = bundle ?? rootBundle;
  Future<dynamic> leer(String nombre) async => jsonDecode(await b.loadString('assets/data/$nombre'));

  final rutasJson = await leer('rutas.json') as Map<String, dynamic>;
  final central = rutasJson['central'] as Map<String, dynamic>;
  return DatosBusCol(
    central: LatLng((central['lat'] as num).toDouble(), (central['lon'] as num).toDouble()),
    nombreCentral: central['nombre'],
    rutas: [
      for (final r in rutasJson['rutas'] as List) Ruta.fromJson(r),
      // Corridas simuladas desde la Central Foránea (app/tool/rutas_foraneas.py).
      for (final r in (await leer('rutas_foraneas.json'))['rutas'] as List) Ruta.fromJson(r),
    ],
    paradas: [for (final p in await leer('paradas.json') as List) Parada.fromJson(p)],
    factores: [for (final f in await leer('oro_factores.json') as List) FactorOro.fromJson(f)],
    cobertura: [for (final c in await leer('oro_cobertura.json') as List) CoberturaOro.fromJson(c)],
    red: Red.fromJson(await leer('red.json') as Map<String, dynamic>),
    guia: Guia.fromJson(await leer('destinos.json') as Map<String, dynamic>),
    urbanas: [for (final r in (await leer('urbanas.json'))['rutas'] as List) RutaUrbana.fromJson(r)],
    fuenteUrbanas: (await leer('urbanas.json'))['fuente'],
    lugares: [for (final l in (await leer('lugares.json'))['lugares'] as List) Lugar.fromJson(l)],
  );
}
