// Buscador "¿Cómo llego?": Desde (por defecto "Mi ubicación") y Hacia, con lugares, colonias y
// destinos fuera de la ciudad. Al elegir el destino abre el plan de viaje (/mapa/plan).
part of 'mapa_page.dart';

enum _Campo { desde, hacia }

/// Origen elegido (null = "Mi ubicación").
class _Origen extends Notifier<Lugar?> {
  @override
  Lugar? build() => null;
  void fijar(Lugar? l) => state = l;
}

final _origenProvider = NotifierProvider<_Origen, Lugar?>(_Origen.new);

/// Campo que se está escribiendo (define a qué se aplican las sugerencias).
class _CampoActivo extends Notifier<_Campo> {
  @override
  _Campo build() => _Campo.hacia;
  void fijar(_Campo c) => state = c;
}

final _campoProvider = NotifierProvider<_CampoActivo, _Campo>(_CampoActivo.new);

IconData _iconoLugar(String categoria) => switch (categoria) {
      'universidad' => Icons.school_outlined,
      'escuela' => Icons.menu_book_outlined,
      'salud' => Icons.local_hospital_outlined,
      'compras' => Icons.shopping_bag_outlined,
      'terminal' => Icons.directions_bus_outlined,
      'gobierno' => Icons.account_balance_outlined,
      'parque' => Icons.park_outlined,
      'cultura' => Icons.museum_outlined,
      'colonia' => Icons.home_work_outlined,
      'comida' => Icons.restaurant_outlined,
      'servicios' => Icons.local_pharmacy_outlined,
      'hotel' => Icons.hotel_outlined,
      'oficina' => Icons.business_outlined,
      'calle' => Icons.signpost_outlined,
      'en_linea' => Icons.public_outlined,
      _ => Icons.place_outlined,
    };

/// Enlace al plan de viaje. Sin origen = "Mi ubicación".
String _enlacePlan({Lugar? desde, Lugar? hacia, String? destinoId}) => Uri(path: '/mapa/plan', queryParameters: {
      if (desde != null) 'd': '${desde.punto.latitude},${desde.punto.longitude}',
      if (desde != null) 'dn': desde.nombre,
      if (hacia != null) 'h': '${hacia.punto.latitude},${hacia.punto.longitude}',
      if (hacia != null) 'hn': hacia.nombre,
      'hd': ?destinoId,
    }).toString();

class _Buscador extends ConsumerStatefulWidget {
  const _Buscador();

  @override
  ConsumerState<_Buscador> createState() => _BuscadorState();
}

class _BuscadorState extends ConsumerState<_Buscador> {
  late final _hacia = TextEditingController(text: ref.read(_busquedaProvider));
  final _desde = TextEditingController();
  final _focoDesde = FocusNode();
  final _focoHacia = FocusNode();

  @override
  void initState() {
    super.initState();
    _focoDesde.addListener(() {
      if (_focoDesde.hasFocus) ref.read(_campoProvider.notifier).fijar(_Campo.desde);
    });
    _focoHacia.addListener(() {
      if (_focoHacia.hasFocus) ref.read(_campoProvider.notifier).fijar(_Campo.hacia);
    });
  }

  @override
  void dispose() {
    _hacia.dispose();
    _desde.dispose();
    _focoDesde.dispose();
    _focoHacia.dispose();
    super.dispose();
  }

  void _intercambiar() {
    // Solo tiene sentido si el destino escrito es un lugar concreto.
    final datos = ref.read(datosProvider);
    final hacia = Lugar.buscar(datos.lugares, _hacia.text, maximo: 1).firstOrNull;
    final origen = ref.read(_origenProvider);
    if (hacia == null) return;
    ref.read(_origenProvider.notifier).fijar(hacia);
    _hacia.text = origen?.nombre ?? '';
    ref.read(_busquedaProvider.notifier).cambiar(_hacia.text);
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final origen = ref.watch(_origenProvider);
    final vacio = ref.watch(_busquedaProvider).isEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
      child: Row(children: [
        Expanded(
          child: Column(children: [
            TextField(
              controller: _desde,
              focusNode: _focoDesde,
              onChanged: ref.read(_busquedaOrigenProvider.notifier).cambiar,
              decoration: InputDecoration(
                isDense: true,
                hintText: origen?.nombre ?? 'Mi ubicación',
                hintStyle: TextStyle(color: origen == null ? t.colorScheme.primary : t.colorScheme.onSurface),
                prefixIcon: Icon(origen == null ? Icons.my_location_rounded : Icons.trip_origin_rounded, size: 18),
                suffixIcon: origen == null
                    ? null
                    : IconButton(
                        tooltip: 'Usar mi ubicación',
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () => ref.read(_origenProvider.notifier).fijar(null),
                      ),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _hacia,
              focusNode: _focoHacia,
              onChanged: ref.read(_busquedaProvider.notifier).cambiar,
              textInputAction: TextInputAction.search,
              onSubmitted: (v) {
                final datos = ref.read(datosProvider);
                final lugar = Lugar.buscar(datos.lugares, v, maximo: 1).firstOrNull;
                final destino = datos.guia.buscar(v).firstOrNull;
                if (lugar != null) {
                  context.go(_enlacePlan(desde: origen, hacia: lugar));
                } else if (destino != null) {
                  context.go(_enlacePlan(desde: origen, destinoId: destino.id));
                }
              },
              decoration: InputDecoration(
                isDense: true,
                hintText: '¿A dónde vas? (ej. Tec, UdeC, Hospital Regional)',
                prefixIcon: const Icon(Icons.place_rounded, size: 18),
                suffixIcon: vacio
                    ? null
                    : IconButton(
                        tooltip: 'Borrar',
                        icon: const Icon(Icons.close_rounded, size: 18),
                        onPressed: () {
                          _hacia.clear();
                          ref.read(_busquedaProvider.notifier).cambiar('');
                        },
                      ),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 4),
        IconButton(tooltip: 'Intercambiar origen y destino', onPressed: _intercambiar, icon: const Icon(Icons.swap_vert_rounded)),
      ]),
    );
  }
}

/// Texto escrito en "Desde".
class _BusquedaOrigen extends Notifier<String> {
  @override
  String build() => '';
  void cambiar(String v) => state = v;
}

final _busquedaOrigenProvider = NotifierProvider<_BusquedaOrigen, String>(_BusquedaOrigen.new);

/// Sugerencias del campo activo: lugares y colonias; en "Hacia" también destinos fuera de la ciudad.
class _Resultados extends ConsumerWidget {
  const _Resultados();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosProvider);
    final campo = ref.watch(_campoProvider);
    final q = campo == _Campo.desde ? ref.watch(_busquedaOrigenProvider) : ref.watch(_busquedaProvider);
    final origen = ref.watch(_origenProvider);
    final lugares = Lugar.buscar(datos.lugares, q);
    final destinos = campo == _Campo.hacia ? datos.guia.buscar(q).take(5).toList() : const <Destino>[];
    // Respaldo en línea (Photon/OpenStreetMap) si el catálogo local trae pocos resultados.
    final enLinea = lugares.length < 5 && q.trim().length >= 3 ? ref.watch(resultadosEnLineaProvider(q.trim())) : null;
    final yaVistos = {for (final l in lugares) Guia.normalizar(l.nombre)};
    final extra = [
      for (final l in enLinea?.value ?? const <Lugar>[])
        if (!yaVistos.contains(Guia.normalizar(l.nombre))) l,
    ];
    final buscandoEnLinea = enLinea?.isLoading ?? false;
    final t = Theme.of(context);
    final gris = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);

    if (lugares.isEmpty && destinos.isEmpty && extra.isEmpty) {
      if (buscandoEnLinea) {
        return const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator()));
      }
      return EstadoVacio(
        icono: Icons.travel_explore_rounded,
        titulo: 'No encontramos "${q.trim()}"',
        detalle: 'Prueba con una calle, colonia, escuela o negocio, o deja presionado un punto del mapa y elige "Ir aquí".',
      );
    }

    Widget fila({required IconData icono, required String titulo, required String detalle, required VoidCallback onTap}) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            child: Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: t.colorScheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(8)),
                child: Icon(icono, size: 20, color: t.colorScheme.onSurface),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(titulo, style: t.textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(detalle, style: gris, maxLines: 1, overflow: TextOverflow.ellipsis),
                ]),
              ),
              Icon(Icons.chevron_right_rounded, size: 20, color: t.colorScheme.outline),
            ]),
          ),
        );

    void elegir(Lugar l) {
      if (campo == _Campo.desde) {
        ref.read(_origenProvider.notifier).fijar(l);
        ref.read(_busquedaOrigenProvider.notifier).cambiar('');
        ref.read(_campoProvider.notifier).fijar(_Campo.hacia);
      } else {
        context.go(_enlacePlan(desde: origen, hacia: l));
      }
    }

    String etiqueta(Lugar l) => switch (l.categoria) {
          'colonia' => 'Colonia',
          'en_linea' => 'Resultado en línea',
          _ => l.categoria[0].toUpperCase() + l.categoria.substring(1),
        };

    return Column(children: [
      if (lugares.isNotEmpty) ...[
        EtiquetaSeccion(campo == _Campo.desde ? 'Salir desde' : 'Lugares', padding: const EdgeInsets.fromLTRB(20, 4, 20, 8)),
        const Divider(),
        for (final l in lugares) ...[
          fila(
            icono: _iconoLugar(l.categoria),
            titulo: l.nombre,
            detalle: '${etiqueta(l)} · ${l.municipio}',
            onTap: () => elegir(l),
          ),
          const Divider(indent: 68),
        ],
      ],
      if (extra.isNotEmpty || buscandoEnLinea) ...[
        EtiquetaSeccion('Más resultados (OpenStreetMap)',
            accion: buscandoEnLinea ? const SizedBox.square(dimension: 14, child: CircularProgressIndicator(strokeWidth: 2)) : null),
        const Divider(),
        for (final l in extra) ...[
          fila(icono: _iconoLugar(l.categoria), titulo: l.nombre, detalle: l.municipio, onTap: () => elegir(l)),
          const Divider(indent: 68),
        ],
      ],
      if (destinos.isNotEmpty) ...[
        const EtiquetaSeccion('Fuera de la ciudad'),
        const Divider(),
        for (final d in destinos) ...[
          fila(
            icono: Icons.alt_route_rounded,
            titulo: d.nombre,
            detalle: '${d.municipio} · ${d.opciones.length} ${d.opciones.length == 1 ? 'opción' : 'opciones'}',
            onTap: () => context.go(_enlacePlan(desde: origen, destinoId: d.id)),
          ),
          const Divider(indent: 68),
        ],
      ],
    ]);
  }
}
