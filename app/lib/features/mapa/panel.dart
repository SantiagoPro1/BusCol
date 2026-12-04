// Panel lateral (escritorio) / hoja inferior (móvil) y sus filas.
part of 'mapa_page.dart';

/// Panel lateral (escritorio) u hoja inferior (móvil). Arriba el buscador y el selector de modo;
/// abajo, solo el contenido del modo elegido (cada ruta aparece una vez).
class _Panel extends ConsumerWidget {
  const _Panel({
    required this.ahora,
    required this.unidades,
    required this.onEnfocarRuta,
    this.scroll,
    this.conAgarradera = false,
  });

  final DateTime ahora;
  final List<UnidadEnVivo> unidades;
  final ScrollController? scroll;
  final bool conAgarradera;
  final void Function(Ruta) onEnfocarRuta;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosProvider);
    final modo = ref.watch(_modoProvider);
    final t = Theme.of(context);
    const modos = _Modo.values;
    final buscando = ref.watch(_busquedaProvider).trim().isNotEmpty || ref.watch(_busquedaOrigenProvider).trim().isNotEmpty;

    return ListView(
      controller: scroll,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        if (conAgarradera)
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 8, bottom: 4),
              width: 32,
              height: 4,
              decoration: BoxDecoration(color: t.colorScheme.outline, borderRadius: BorderRadius.circular(2)),
            ),
          ),
        SizedBox(height: conAgarradera ? 4 : 16),
        const _Buscador(),
        if (buscando)
          const _Resultados()
        else ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: SegmentedButton<_Modo>(
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(visualDensity: VisualDensity.compact),
              segments: [
                for (final m in modos)
                  ButtonSegment(value: m, label: Text(m.etiqueta), tooltip: m.descripcion),
              ],
              selected: {modo},
              onSelectionChanged: (s) => ref.read(_modoProvider.notifier).cambiar(s.single),
            ),
          ),
          ...switch (modo) {
            _Modo.losRojos => _rutasSimuladas(context, ref, datos, modo),
            _Modo.foranea => [..._rutasSimuladas(context, ref, datos, modo), ..._otrasEmpresasForanea(context, datos)],
          },
        ],
      ],
    );
  }

  Widget _titulo(BuildContext context, String titulo, String subtitulo) {
    final t = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(titulo, style: t.textTheme.headlineSmall),
        const SizedBox(height: 2),
        Text(subtitulo, style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
      ]),
    );
  }

  /// Modos Los Rojos y Foránea: filtro por empresa y rutas agrupadas por tipo de servicio.
  List<Widget> _rutasSimuladas(BuildContext context, WidgetRef ref, DatosBusCol datos, _Modo modo) {
    final t = Theme.of(context);
    final red = datos.red;
    final filtro = ref.watch(filtroRutasProvider);
    final favoritas = ref.watch(favoritasProvider);
    final rutas = _rutasDelModo(datos, modo);
    final idsModo = {for (final r in rutas) r.id};
    final enServicio = unidades.where((u) => idsModo.contains(u.viaje.rutaId)).length;

    // Empresas que operan en este modo, para el filtro (una ruta puede tener varias).
    final porEmpresa = <String?, List<Ruta>>{};
    for (final r in rutas) {
      final ids = red.operacion(r.id)?.empresaIds ?? const [];
      for (final id in ids.isEmpty ? const <String?>[null] : ids) {
        porEmpresa.putIfAbsent(id, () => []).add(r);
      }
    }
    final orden = [for (final e in red.empresas) e.id];
    final claves = porEmpresa.keys.toList()
      ..sort((a, b) => a == null ? 1 : (b == null ? -1 : orden.indexOf(a).compareTo(orden.indexOf(b))));
    final empresaElegida = ref.watch(_empresaElegidaProvider);
    void alternar(String? id) {
      final clave = id ?? _sinEmpresa;
      if (empresaElegida == clave) {
        ref.read(_empresaElegidaProvider.notifier).fijar(null);
        ref.read(filtroRutasProvider.notifier).limpiar();
      } else {
        ref.read(_empresaElegidaProvider.notifier).fijar(clave);
        ref.read(filtroRutasProvider.notifier).fijar({for (final r in porEmpresa[id]!) r.id});
      }
    }

    // Secciones por tipo de servicio, como se dice en Colima.
    const secciones = [('suburbano', 'Suburbanas'), ('foráneo', 'Foráneas'), ('urbano', 'Urbana (demostración)')];
    String servicio(Ruta r) => red.operacion(r.id)?.servicio ?? 'foráneo';
    final visibles = rutas.where((r) => filtro.isEmpty || filtro.contains(r.id)).toList();

    final esForanea = modo == _Modo.foranea;
    return [
      _titulo(
        context,
        esForanea ? 'Central Foránea' : 'Central Los Rojos',
        '${fechaCorta(ahora)[0].toUpperCase()}${fechaCorta(ahora).substring(1)} · $enServicio camiones en servicio',
      ),
      if (claves.length > 1) ...[
        const EtiquetaSeccion('Filtrar por empresa', padding: EdgeInsets.fromLTRB(20, 16, 20, 6)),
        SizedBox(
          height: 40,
          child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
            for (final id in claves)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: ChoiceChip(
                  avatar: _MuestraEmpresa(empresa: red.empresa(id)),
                  label: Text(red.empresa(id)?.nombre ?? 'Por confirmar'),
                  selected: empresaElegida == (id ?? _sinEmpresa),
                  onSelected: (_) => alternar(id),
                ),
              ),
          ]),
        ),
      ],
      if (!esForanea && favoritas.isNotEmpty) ...[
        const EtiquetaSeccion('Mis paradas'),
        for (final id in favoritas)
          if (datos.parada(id) case final p?) _FilaFavorita(parada: p, ahora: ahora),
      ],
      for (final (clave, titulo) in secciones)
        if (visibles.any((r) => servicio(r) == clave)) ...[
          EtiquetaSeccion(
            esForanea ? 'Corridas (horario simulado)' : titulo,
            accion: Text('Próxima salida', style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
          ),
          const Divider(),
          for (final r in visibles.where((r) => servicio(r) == clave)) ...[
            _FilaRuta(
              ruta: r,
              ahora: ahora,
              activos: unidades.where((u) => u.viaje.rutaId == r.id).length,
              empresas: [for (final id in red.operacion(r.id)?.empresaIds ?? const <String>[]) red.empresa(id)?.nombre ?? id],
              onEnfocar: () => onEnfocarRuta(r),
            ),
            const Divider(indent: 64),
          ],
        ],
    ];
  }

  /// Foránea: además de las corridas simuladas, quién más sale y a dónde.
  List<Widget> _otrasEmpresasForanea(BuildContext context, DatosBusCol datos) {
    final t = Theme.of(context);
    final empresas = datos.red.empresas.where((e) => e.terminales.contains('foranea')).toList();
    if (empresas.isEmpty) return const [];
    return [
      const EtiquetaSeccion('Empresas y destinos'),
      const Divider(),
      for (final e in empresas) ...[
        InkWell(
          onTap: () => context.go('/empresas'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            child: Row(children: [
              _MuestraEmpresa(empresa: e, tamano: 28),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(e.nombre, style: t.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(e.destinos.join(' · '), style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, size: 20, color: t.colorScheme.outline),
            ]),
          ),
        ),
        const Divider(indent: 60),
      ],
    ];
  }

}

/// Muestra de color de la empresa (sus colores de unidad) o un cuadro gris si no se conocen.
class _MuestraEmpresa extends StatelessWidget {
  const _MuestraEmpresa({required this.empresa, this.tamano = 14});
  final Empresa? empresa;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final colores = empresa?.colores ?? const [];
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(tamano * .25),
        border: Border.all(color: esquema.outlineVariant),
        color: colores.isEmpty ? esquema.surfaceContainerHigh : null,
        gradient: colores.length < 2
            ? null
            : LinearGradient(colors: [for (final c in colores) Color(c)], stops: [
                for (var i = 0; i < colores.length; i++) i / (colores.length - 1),
              ]),
      ),
      child: colores.length == 1 ? ColoredBox(color: Color(colores.first)) : null,
    );
  }
}

class _FilaRuta extends ConsumerWidget {
  const _FilaRuta({required this.ruta, required this.ahora, required this.activos, required this.onEnfocar, this.empresas = const []});

  /// Empresas que la operan (se muestran en la fila en vez de repetir la ruta por empresa).
  final List<String> empresas;
  final Ruta ruta;
  final DateTime ahora;
  final int activos;
  final VoidCallback onEnfocar;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final gps = ref.watch(fuenteGpsProvider);
    final t = Theme.of(context);
    Viaje? siguiente;
    for (final v in [...gps.viajesDelDia(ruta.id, ahora), ...gps.viajesDelDia(ruta.id, ahora.add(const Duration(days: 1)))]) {
      if (v.salidaProgramada.isAfter(ahora)) {
        siguiente = v;
        break;
      }
    }
    final espera = siguiente?.salidaProgramada.difference(ahora);
    return InkWell(
      onTap: () => context.go('/mapa/ruta/${ruta.id}'),
      onLongPress: onEnfocar,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(children: [
          InsigniaRuta(ruta, tamano: 32),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(child: Text(ruta.nombre, style: t.textTheme.titleSmall, overflow: TextOverflow.ellipsis)),
                if (rutasEnVivo(ref).contains(ruta.id)) ...[const SizedBox(width: 8), const EtiquetaFuente(enVivo: true)],
              ]),
              const SizedBox(height: 2),
              Text(
                [
                  if (empresas.isNotEmpty) empresas.join(' · ') else 'Empresa por confirmar',
                  activos == 0 ? 'sin unidades ahora' : '$activos en servicio',
                ].join('  ·  '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
              ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(
              espera == null ? '—' : formatoEspera(espera),
              style: t.textTheme.titleMedium?.copyWith(fontFeatures: cifras),
            ),
            const SizedBox(height: 2),
            Text(
              siguiente == null ? 'sin salidas' : hhmm(siguiente.salidaProgramada),
              style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant, fontFeatures: cifras),
            ),
          ]),
          const SizedBox(width: 4),
          Icon(Icons.chevron_right_rounded, size: 20, color: t.colorScheme.outline),
        ]),
      ),
    );
  }
}

class _FilaFavorita extends ConsumerWidget {
  const _FilaFavorita({required this.parada, required this.ahora});

  final Parada parada;
  final DateTime ahora;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosProvider);
    final l = ref.watch(fuenteGpsProvider).proximasLlegadas(parada, ahora, maximo: 1).firstOrNull;
    final t = Theme.of(context);
    return InkWell(
      onTap: () => context.go('/mapa/parada/${parada.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
        child: Row(children: [
          Icon(Icons.star_rounded, size: 20, color: t.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(datos.nombreParada(parada), style: t.textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(l == null ? 'Sin llegadas próximas' : '${l.ruta.sigla} · ${l.ruta.nombre}',
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            ]),
          ),
          if (l != null)
            Text(formatoEspera(l.hora.difference(ahora)),
                style: t.textTheme.titleMedium?.copyWith(fontFeatures: cifras)),
        ]),
      ),
    );
  }
}
