import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../data/modelos.dart';

/// Búsqueda de respaldo cuando un lugar no está en el catálogo local: Photon (komoot), el buscador
/// abierto sobre OpenStreetMap pensado para "buscar mientras escribes". Limitado al estado de Colima.
/// Uso moderado: solo con 3+ letras, medio segundo después de dejar de escribir y si el catálogo
/// local trajo pocos resultados.
class BuscadorEnLinea {
  BuscadorEnLinea([http.Client? cliente]) : _http = cliente ?? http.Client();
  final http.Client _http;

  static const _bbox = '-104.75,18.65,-103.45,19.55'; // oeste,sur,este,norte

  Future<List<Lugar>> buscar(String texto) async {
    final uri = Uri.https('photon.komoot.io', '/api/', {'q': texto, 'limit': '8', 'bbox': _bbox});
    final r = await _http.get(uri).timeout(const Duration(seconds: 8));
    if (r.statusCode != 200) return const [];
    final features = (jsonDecode(utf8.decode(r.bodyBytes))['features'] as List?) ?? const [];
    return [
      for (final f in features) ?_lugar(f as Map<String, dynamic>),
    ];
  }

  static Lugar? _lugar(Map<String, dynamic> f) {
    final p = f['properties'] as Map<String, dynamic>? ?? const {};
    final c = (f['geometry']?['coordinates'] as List?) ?? const [];
    if (c.length < 2) return null;
    final calle = [p['street'], p['housenumber']].whereType<String>().join(' ');
    final nombre = (p['name'] as String?) ?? (calle.isEmpty ? null : calle);
    if (nombre == null) return null;
    final detalle = [if (p['name'] != null && calle.isNotEmpty) calle, p['city'] ?? p['county'] ?? p['state']].whereType<String>().join(', ');
    return Lugar(
      nombre: nombre,
      alias: const [],
      categoria: p['osm_key'] == 'highway' ? 'calle' : 'en_linea',
      municipio: detalle,
      punto: LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
    );
  }
}

final buscadorEnLineaProvider = Provider<BuscadorEnLinea>((ref) => BuscadorEnLinea());

/// Resultados en línea para un texto, con espera de medio segundo: si el texto cambia antes, la
/// consulta se cancela (no se manda una petición por cada letra).
final resultadosEnLineaProvider = FutureProvider.autoDispose.family<List<Lugar>, String>((ref, texto) async {
  var vigente = true;
  ref.onDispose(() => vigente = false);
  await Future<void>.delayed(const Duration(milliseconds: 500));
  if (!vigente || texto.trim().length < 3) return const [];
  try {
    return await ref.read(buscadorEnLineaProvider).buscar(texto.trim());
  } catch (_) {
    return const []; // sin internet: solo se muestra el catálogo local
  }
});
