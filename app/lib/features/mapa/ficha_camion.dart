// Ficha del camión (suburbano/foráneo) seleccionado en el mapa.
part of 'mapa_page.dart';

/// Ficha del camión seleccionado en el mapa.
class _FichaUnidad extends ConsumerWidget {
  const _FichaUnidad({required this.unidad, required this.onCerrar, required this.onCentrar});

  final UnidadEnVivo unidad;
  final VoidCallback onCerrar;
  final VoidCallback onCentrar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosProvider);
    final ahora = ref.watch(relojProvider);
    final t = Theme.of(context);
    final v = unidad.viaje;
    final ruta = datos.ruta(v.rutaId);
    final regreso = unidad.sentido == Sentido.regreso;
    final origen = datos.red.terminal(datos.red.operacion(ruta.id)?.terminalId)?.apodos.firstOrNull ?? 'Los Rojos';
    final siguiente = regreso || unidad.fueraDeRuta ? null : proximaParada(datos, unidad);
    final senal = unidad.ultimaSenal == null ? null : ahoraColima().difference(unidad.ultimaSenal!);
    final retrasoActual = ahora.difference(v.pasoProgramadoPor(unidad.progreso)).inSeconds / 60;

    Widget dato(String etiqueta, String valor) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(etiqueta.toUpperCase(), style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            Text(valor, style: t.textTheme.titleSmall?.copyWith(fontFeatures: cifras), maxLines: 2, overflow: TextOverflow.ellipsis),
          ]),
        );

    return Container(
      decoration: BoxDecoration(
        color: t.colorScheme.surface,
        borderRadius: BorderRadius.circular(Tokens.radioPanel),
        border: Border.all(color: t.colorScheme.outlineVariant),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .10), blurRadius: 24, offset: const Offset(0, 8))],
      ),
      padding: const EdgeInsets.all(16),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          InsigniaRuta(ruta, tamano: 36),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                regreso ? '${ruta.nombre} → $origen' : '$origen → ${ruta.nombre}',
                style: t.textTheme.titleMedium,
              ),
              Text(
                unidad.real
                    ? '${v.unidad} · GPS real · hace ${senal == null ? '—' : senal.inSeconds < 60 ? '${senal.inSeconds} s' : '${senal.inMinutes} min'}'
                    : '${v.unidad} · simulado · salió ${hhmm(v.salidaReal)}',
                style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant, fontFeatures: cifras),
              ),
            ]),
          ),
          IconButton(tooltip: 'Cerrar', onPressed: onCerrar, icon: const Icon(Icons.close_rounded, size: 20)),
        ]),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(2),
          child: LinearProgressIndicator(
            value: unidad.progreso,
            minHeight: 4,
            color: colorRuta(ruta.id),
            backgroundColor: t.colorScheme.outlineVariant,
          ),
        ),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          dato('Avance', '${(unidad.progreso * 100).round()} %'),
          dato(
            'Siguiente parada',
            unidad.fueraDeRuta
                ? 'Fuera de ruta'
                : regreso
                    ? 'De regreso'
                    : siguiente == null
                        ? 'Destino ${hhmm(v.llegadaReal)}'
                        : formatoEspera(siguiente.hora.difference(unidad.real ? ahoraColima() : ahora)),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('ESTADO', style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 4),
              ChipRetraso(retrasoMin: retrasoActual, incidente: v.incidente),
            ]),
          ),
        ]),
        if (siguiente != null) ...[
          const SizedBox(height: 10),
          Text(datos.nombreParada(siguiente.parada),
              style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant), maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
        const SizedBox(height: 16),
        Row(children: [
          Expanded(
            child: FilledButton(onPressed: () => context.go('/mapa/ruta/${ruta.id}'), child: const Text('Ver ruta')),
          ),
          const SizedBox(width: 8),
          OutlinedButton(onPressed: onCentrar, child: const Text('Centrar')),
          const SizedBox(width: 8),
          OutlinedButton(
            onPressed: () => context.go(Uri(path: '/reportar', queryParameters: {'ruta': ruta.id, 'unidad': v.unidad}).toString()),
            child: const Text('Reportar'),
          ),
        ]),
      ]),
    );
  }
}
