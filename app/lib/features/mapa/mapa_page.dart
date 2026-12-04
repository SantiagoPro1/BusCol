import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/hora.dart';
import '../../core/tema.dart';
import '../../core/widgets.dart';
import '../../data/modelos.dart';
import '../../estado.dart';
import '../../gps/gps_traccar.dart';
import '../../viajes/busqueda_en_linea.dart';
import '../comun.dart';
import '../viajes/plan_page.dart';

part 'estado_mapa.dart';
part 'barra_estado.dart';
part 'panel.dart';
part 'ficha_camion.dart';
part 'buscador.dart';

/// Pantalla principal: mapa en vivo con las 8 rutas y los camiones circulando.
class MapaPage extends ConsumerStatefulWidget {
  const MapaPage({super.key});

  @override
  ConsumerState<MapaPage> createState() => _MapaPageState();
}

class _MapaPageState extends ConsumerState<MapaPage> {
  final _mapa = MapController();
  String? _unidadSeleccionada;

  void _ajustar(List<LatLng> puntos, [double margen = 48]) =>
      _mapa.fitCamera(CameraFit.coordinates(coordinates: puntos, padding: EdgeInsets.all(margen)));

  /// Encuadra lo que se ve en el modo actual.
  void _verTodo() {
    final datos = ref.read(datosProvider);
    final modo = ref.read(_modoProvider);
    final puntos = [for (final r in _rutasDelModo(datos, modo)) ...r.trazo];
    if (puntos.isNotEmpty) _ajustar(puntos);
  }

  void _zoom(double delta) => _mapa.move(_mapa.camera.center, _mapa.camera.zoom + delta);

  /// Hoja para usar un punto del mapa como destino u origen del planificador.
  Future<void> _elegirPunto(LatLng punto) async {
    final cerca = ref.read(planificadorProvider).nombreCercano(punto, radioM: 150);
    final lugar = Lugar(
      nombre: cerca == null ? 'Punto en el mapa' : 'Cerca de $cerca',
      alias: const [],
      categoria: 'punto',
      municipio: '',
      punto: punto,
    );
    final eleccion = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.place_rounded, color: Tokens.rojo),
            title: Text(lugar.nombre),
            subtitle: Text('${punto.latitude.toStringAsFixed(5)}, ${punto.longitude.toStringAsFixed(5)}'),
          ),
          const Divider(),
          ListTile(leading: const Icon(Icons.directions_rounded), title: const Text('Ir aquí'), onTap: () => Navigator.pop(context, 'ir')),
          ListTile(leading: const Icon(Icons.trip_origin_rounded), title: const Text('Salir desde aquí'), onTap: () => Navigator.pop(context, 'salir')),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (!mounted || eleccion == null) return;
    if (eleccion == 'salir') {
      ref.read(_origenProvider.notifier).fijar(lugar);
    } else {
      context.go(_enlacePlan(desde: ref.read(_origenProvider), hacia: lugar));
    }
  }

  bool _modoDeEnlaceAplicado = false;

  /// Permite abrir el mapa directo en un modo: #/mapa?modo=foranea (losRojos, foranea).
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_modoDeEnlaceAplicado) return;
    _modoDeEnlaceAplicado = true;
    final pedido = GoRouterState.of(context).uri.queryParameters['modo'];
    final modo = _Modo.values.where((m) => m.name == pedido).firstOrNull;
    if (modo != null) WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(_modoProvider.notifier).cambiar(modo));
  }

  @override
  Widget build(BuildContext context) {
    final datos = ref.watch(datosProvider);
    final gps = ref.watch(fuenteGpsProvider);
    final ahora = ref.watch(relojProvider);
    final filtro = ref.watch(filtroRutasProvider);
    final favoritas = ref.watch(favoritasProvider);
    final amplio = MediaQuery.sizeOf(context).width >= Tokens.anchoAmplio;
    final esquema = Theme.of(context).colorScheme;

    final modo = ref.watch(_modoProvider);
    // Al cambiar de modo se limpian las selecciones y se encuadra lo nuevo.
    ref.listen(_modoProvider, (_, _) {
      setState(() => _unidadSeleccionada = null);
      WidgetsBinding.instance.addPostFrameCallback((_) => _verTodo());
    });
    final idsModo = {for (final r in _rutasDelModo(datos, modo)) r.id};
    final idsVisibles = filtro.isEmpty ? idsModo : filtro.intersection(idsModo);
    final todas = gps.unidadesEn(ahora);
    final unidades = todas.where((u) => idsVisibles.contains(u.viaje.rutaId)).toList();
    UnidadEnVivo? seleccion;
    for (final u in unidades) {
      if (u.viaje.unidad == _unidadSeleccionada) seleccion = u;
    }

    final mapa = FlutterMap(
      mapController: _mapa,
      options: MapOptions(
        initialCenter: const LatLng(19.262, -103.735),
        initialZoom: 12.6,
        minZoom: 8,
        maxZoom: 18,
        backgroundColor: esquema.surfaceContainerLow,
        // Dejar presionado cualquier punto: "Ir aquí" / "Salir desde aquí" (para lugares sin nombre).
        onLongPress: (_, punto) => _elegirPunto(punto),
        onTap: (_, _) => setState(() => _unidadSeleccionada = null),
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
      ),
      children: [
        ...capasBase(context),
        PolylineLayer(polylines: [
          for (final r in datos.rutas)
            if (idsVisibles.contains(r.id))
              trazoRuta(context, r, opacidad: seleccion == null || seleccion.viaje.rutaId == r.id ? 1 : .25),
        ]),
        capaEtiquetas(context),
        MarkerLayer(markers: [
          // Solo paradas sobre la ruta, pegadas a la línea y sin duplicados (ver paradasEnMapa).
          for (final x in paradasEnMapa(datos, rutas: idsVisibles))
            Marker(
              point: x.punto,
              width: 24,
              height: 24,
              child: PuntoParada(
                nombre: datos.nombreParada(x.parada),
                color: colorRuta(x.ruta.id),
                destacada: favoritas.contains(x.parada.id),
                onTap: () => context.go('/mapa/parada/${x.parada.id}'),
              ),
            ),
          Marker(point: datos.central, width: 40, height: 40, child: const MarcadorCentral()),
          for (final terminal in datos.red.terminales)
            if (terminal.posicion case final pos? when terminal.id != 'los_rojos')
              Marker(point: pos, width: 40, height: 40, child: MarcadorCentral(nombre: terminal.nombre, foranea: true)),
          for (final u in unidades)
            Marker(
              point: u.posicion,
              width: 44,
              height: 44,
              child: MarcadorCamion(
                unidad: u,
                ruta: datos.ruta(u.viaje.rutaId),
                seleccionado: u.viaje.unidad == _unidadSeleccionada,
                onTap: () => setState(() => _unidadSeleccionada = u.viaje.unidad),
              ),
            ),
        ]),
        atribucionMapa(),
      ],
    );

    final hayVivo = rutasEnVivo(ref).isNotEmpty;
    final controles = _GrupoControles(botones: [
      if (hayVivo && !amplio)
        (Icons.info_outline_rounded, 'Leyenda', () => showModalBottomSheet<void>(
              context: context,
              showDragHandle: true,
              builder: (_) => const SafeArea(child: Padding(padding: EdgeInsets.fromLTRB(20, 0, 20, 24), child: _Leyenda())),
            )),
      (Icons.add_rounded, 'Acercar', () => _zoom(1)),
      (Icons.remove_rounded, 'Alejar', () => _zoom(-1)),
      (Icons.fit_screen_outlined, 'Ver todas las rutas', _verTodo),
      (Icons.directions_bus_outlined, 'Ir a Los Rojos', () => _mapa.move(datos.central, 14)),
    ]);

    final errorPiloto = gps is FuenteMixta ? gps.ultimoError : null;
    const leyenda = _Leyenda();
    final estado = _BarraEstado(
      texto: '${todas.where((u) => idsModo.contains(u.viaje.rutaId)).length} en servicio · ${modo.etiqueta}',
      conMarca: !amplio,
      errorPiloto: errorPiloto,
    );

    Widget? ficha;
    if (seleccion != null) {
      final s = seleccion;
      ficha = _FichaUnidad(
        unidad: s,
        onCerrar: () => setState(() => _unidadSeleccionada = null),
        onCentrar: () => _mapa.move(s.posicion, 15),
      );
    }

    void enfocarRuta(Ruta r) => _ajustar(r.trazo, 64);

    if (amplio) {
      return Scaffold(
        body: Row(children: [
          Container(
            width: 380,
            decoration: BoxDecoration(color: esquema.surface, border: Border(right: BorderSide(color: esquema.outlineVariant))),
            child: _Panel(
              ahora: ahora,
              unidades: todas,
              onEnfocarRuta: enfocarRuta,
            ),
          ),
          Expanded(
            child: Stack(children: [
              mapa,
              Positioned(top: 16, left: 16, right: 16, child: Align(alignment: Alignment.topLeft, child: estado)),
              Positioned(top: 16, right: 16, child: controles),
              if (hayVivo && ficha == null) const Positioned(left: 16, bottom: 36, child: leyenda),
              if (ficha != null) Positioned(left: 16, bottom: 36, width: 380, child: ficha),
            ]),
          ),
        ]),
      );
    }

    final alto = MediaQuery.sizeOf(context).height;
    return Scaffold(
      body: Stack(children: [
        mapa,
        Positioned(top: 0, left: 0, right: 0, child: SafeArea(child: Padding(padding: const EdgeInsets.all(12), child: estado))),
        Positioned(right: 12, top: MediaQuery.paddingOf(context).top + 72, child: controles),
        DraggableScrollableSheet(
          initialChildSize: .34,
          minChildSize: .14,
          maxChildSize: .92,
          snap: true,
          snapSizes: const [.14, .34, .92],
          builder: (context, scroll) => DecoratedBox(
            decoration: BoxDecoration(
              color: esquema.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(Tokens.radioPanel)),
              border: Border.all(color: esquema.outlineVariant),
              boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .08), blurRadius: 16, offset: const Offset(0, -2))],
            ),
            child: ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(Tokens.radioPanel)),
              child: _Panel(
                ahora: ahora,
                unidades: todas,
                scroll: scroll,
                conAgarradera: true,
                onEnfocarRuta: enfocarRuta,
              ),
            ),
          ),
        ),
        if (ficha != null)
          Positioned(left: 12, right: 12, bottom: alto * .14 + 12, child: SafeArea(top: false, child: ficha)),
      ]),
    );
  }
}
