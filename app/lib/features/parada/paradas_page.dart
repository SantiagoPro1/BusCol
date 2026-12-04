import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/hora.dart';
import '../../core/tema.dart';
import '../../core/widgets.dart';
import '../../data/modelos.dart';
import '../../estado.dart';

/// Buscador de paradas con favoritas arriba y la próxima llegada de cada una.
class ParadasPage extends ConsumerStatefulWidget {
  const ParadasPage({super.key});

  @override
  ConsumerState<ParadasPage> createState() => _ParadasPageState();
}

class _ParadasPageState extends ConsumerState<ParadasPage> {
  String _busqueda = '';

  static String _normalizar(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[áä]'), 'a')
      .replaceAll(RegExp('[éë]'), 'e')
      .replaceAll(RegExp('[íï]'), 'i')
      .replaceAll(RegExp('[óö]'), 'o')
      .replaceAll(RegExp('[úü]'), 'u');

  @override
  Widget build(BuildContext context) {
    final datos = ref.watch(datosProvider);
    final favoritas = ref.watch(favoritasProvider);
    final t = Theme.of(context);
    final q = _normalizar(_busqueda.trim());

    bool coincide(Parada p) {
      if (q.isEmpty) return true;
      final texto = _normalizar([
        datos.nombreParada(p),
        for (final paso in p.rutas) '${datos.ruta(paso.rutaId).nombre} ${datos.ruta(paso.rutaId).sigla}',
      ].join(' '));
      return texto.contains(q);
    }

    final todas = datos.paradasConServicio.where(coincide).toList()
      ..sort((a, b) => datos.nombreParada(a).compareTo(datos.nombreParada(b)));
    final fav = todas.where((p) => favoritas.contains(p.id)).toList();
    final resto = todas.where((p) => !favoritas.contains(p.id)).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Paradas'), actions: const [AvisoSimulado(compacto: true), SizedBox(width: 12)]),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: CustomScrollView(slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextField(
                  onChanged: (v) => setState(() => _busqueda = v),
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search_rounded),
                    hintText: 'Busca una parada o ruta (ej. Comala, La Salada)',
                  ),
                ),
              ),
            ),
            if (todas.isEmpty)
              const SliverFillRemaining(
                hasScrollBody: false,
                child: EstadoVacio(
                  icono: Icons.search_off_rounded,
                  titulo: 'No encontramos paradas con ese nombre',
                  detalle: 'Prueba con el nombre de la ruta o del municipio.',
                ),
              ),
            if (fav.isNotEmpty) ...[
              _encabezado(t, 'Mis paradas'),
              SliverList.list(children: [for (final p in fav) _FilaParada(parada: p, favorita: true)]),
            ],
            if (resto.isNotEmpty) ...[
              _encabezado(t, q.isEmpty ? 'Todas las paradas con servicio (${resto.length})' : 'Resultados (${resto.length})'),
              SliverList.builder(itemCount: resto.length, itemBuilder: (_, i) => _FilaParada(parada: resto[i])),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 24)),
          ]),
        ),
      ),
    );
  }

  Widget _encabezado(ThemeData t, String texto) => SliverToBoxAdapter(
        child: Padding(padding: const EdgeInsets.fromLTRB(20, 16, 20, 4), child: Text(texto, style: t.textTheme.titleMedium)),
      );
}

class _FilaParada extends ConsumerWidget {
  const _FilaParada({required this.parada, this.favorita = false});

  final Parada parada;
  final bool favorita;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosProvider);
    final ahora = ref.watch(relojProvider);
    final l = ref.watch(fuenteGpsProvider).proximasLlegadas(parada, ahora, maximo: 1).firstOrNull;
    final t = Theme.of(context);
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
      leading: Icon(favorita ? Icons.star_rounded : Icons.signpost_outlined, color: favorita ? t.colorScheme.primary : t.colorScheme.onSurfaceVariant),
      title: Text(datos.nombreParada(parada), maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Wrap(spacing: 4, runSpacing: 4, children: [
          for (final paso in parada.rutas) InsigniaRuta(datos.ruta(paso.rutaId), tamano: 24),
        ]),
      ),
      trailing: l == null
          ? Text('Sin servicio', style: t.textTheme.labelMedium)
          : Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(formatoEspera(l.hora.difference(ahora)),
                  style: t.textTheme.titleMedium?.copyWith(fontFeatures: cifras)),
              Text(l.ruta.sigla, style: t.textTheme.labelSmall),
            ]),
      onTap: () => context.go('/paradas/${parada.id}'),
    );
  }
}
