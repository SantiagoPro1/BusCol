import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../core/tema.dart';
import '../../core/widgets.dart';
import '../../data/modelos.dart';
import '../../estado.dart';
import '../../viajes/planificador.dart';
import '../comun.dart';
import '../viaje/viaje_page.dart';

/// Red de viajes (se construye una vez): urbanas + suburbanas + foráneas, y lugares para nombrar
/// las paradas ("sube cerca de Soriana").
final planificadorProvider = Provider<Planificador>((ref) {
  final datos = ref.watch(datosProvider);
  return Planificador.desde(datos, lugares: [
    for (final l in datos.lugares)
      // Solo lugares reconocibles para nombrar paradas (sin colonias, localidades ni calles).
      if (!const {'colonia', 'localidad', 'calle'}.contains(l.categoria)) (nombre: l.nombre, punto: l.punto),
  ]);
});

/// Origen y destino resueltos (el origen puede venir del GPS del teléfono).
typedef _Extremos = ({LatLng origen, String nombreOrigen, LatLng destino, String nombreDestino, Destino? fuera, OpcionViaje? opcionFuera});

/// "¿Cómo llego?": de un lugar (o mi ubicación) a otro, en camión.
/// Parámetros: d=lat,lon&dn=nombre (sin d = mi ubicación) · h=lat,lon&hn=nombre · hd=destino fuera de la ciudad.
class PlanPage extends ConsumerStatefulWidget {
  const PlanPage({super.key, required this.parametros});
  final Map<String, String> parametros;

  @override
  ConsumerState<PlanPage> createState() => _PlanPageState();
}

class _PlanPageState extends ConsumerState<PlanPage> {
  late final Future<_Extremos> _extremos = _resolver();
  int _elegido = 0;

  /// Se calcula una sola vez (cambiar de alternativa no recalcula).
  List<Itinerario>? _planes;

  static LatLng? _leer(String? v) {
    final p = v?.split(',');
    if (p == null || p.length != 2) return null;
    final lat = double.tryParse(p[0]), lon = double.tryParse(p[1]);
    return lat == null || lon == null ? null : LatLng(lat, lon);
  }

  Future<_Extremos> _resolver() async {
    final datos = ref.read(datosProvider);
    final q = widget.parametros;
    // Destino: un lugar, o un destino fuera de la ciudad (se va a su terminal de salida).
    LatLng? destino = _leer(q['h']);
    var nombreDestino = q['hn'] ?? 'Destino';
    Destino? fuera;
    OpcionViaje? opcion;
    if (destino == null && q['hd'] != null) {
      fuera = datos.guia.destino(q['hd']!);
      if (fuera == null) throw 'No encontramos ese destino.';
      opcion = ViajePage.ordenar(datos, fuera).firstOrNull;
      final terminal = datos.red.terminal(opcion?.terminalId);
      destino = terminal?.posicion ?? fuera.posicion;
      nombreDestino = terminal?.posicion != null ? terminal!.nombre : fuera.nombre;
      if (destino == null) throw 'No sabemos desde dónde sale el camión a ${fuera.nombre}.';
    }
    if (destino == null) throw 'Elige a dónde vas.';
    // Origen: el elegido, o la ubicación del teléfono.
    final origen = _leer(q['d']);
    if (origen != null) {
      return (origen: origen, nombreOrigen: q['dn'] ?? 'Origen', destino: destino, nombreDestino: nombreDestino, fuera: fuera, opcionFuera: opcion);
    }
    if (!await Geolocator.isLocationServiceEnabled()) throw 'Activa la ubicación del teléfono o escribe de dónde sales.';
    var permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) permiso = await Geolocator.requestPermission();
    if (permiso == LocationPermission.denied || permiso == LocationPermission.deniedForever) {
      throw 'Sin permiso de ubicación: escribe de dónde sales en "Desde".';
    }
    final p = await Geolocator.getCurrentPosition(locationSettings: const LocationSettings(accuracy: LocationAccuracy.high))
        .timeout(const Duration(seconds: 15));
    return (origen: LatLng(p.latitude, p.longitude), nombreOrigen: 'Mi ubicación', destino: destino, nombreDestino: nombreDestino, fuera: fuera, opcionFuera: opcion);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('¿Cómo llego?')),
      body: FutureBuilder<_Extremos>(
        future: _extremos,
        builder: (context, s) {
          if (s.hasError) {
            return EstadoVacio(
              icono: Icons.location_off_outlined,
              titulo: '${s.error}',
              accion: OutlinedButton(onPressed: () => context.go('/mapa'), child: const Text('Volver al buscador')),
            );
          }
          if (!s.hasData) return const Center(child: CircularProgressIndicator());
          final e = s.data!;
          final planes = _planes ??= ref.read(planificadorProvider).planear(e.origen, e.destino);
          return _Contenido(extremos: e, planes: planes, elegido: _elegido.clamp(0, (planes.length - 1).clamp(0, 99)), onElegir: (i) => setState(() => _elegido = i));
        },
      ),
    );
  }
}

class _Contenido extends ConsumerWidget {
  const _Contenido({required this.extremos, required this.planes, required this.elegido, required this.onElegir});
  final _Extremos extremos;
  final List<Itinerario> planes;
  final int elegido;
  final ValueChanged<int> onElegir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosProvider);
    final t = Theme.of(context);
    final amplio = MediaQuery.sizeOf(context).width >= Tokens.anchoAmplio;
    final gris = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);

    final encabezado = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Icon(Icons.trip_origin_rounded, size: 16, color: t.colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(child: Text(extremos.nombreOrigen, style: t.textTheme.titleSmall, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ]),
      const SizedBox(height: 6),
      Row(children: [
        const Icon(Icons.place_rounded, size: 16, color: Tokens.rojo),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            extremos.fuera == null ? extremos.nombreDestino : '${extremos.fuera!.nombre} (sale de ${extremos.nombreDestino})',
            style: t.textTheme.titleSmall,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ]),
    ]);

    final tarjetas = planes.isEmpty
        ? [
            EstadoVacio(
              icono: Icons.directions_walk_rounded,
              titulo: 'No encontramos un camión que te deje cerca',
              detalle: 'Ninguna ruta pasa a menos de 700 m del origen y del destino. Prueba con un lugar cercano.',
            ),
          ]
        : [
            for (final (i, p) in planes.indexed)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _TarjetaItinerario(plan: p, indice: i, elegido: i == elegido, onTap: () => onElegir(i)),
              ),
          ];

    final despues = extremos.fuera == null
        ? null
        : Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('LUEGO, EN LA TERMINAL', style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 6),
                Text(
                  'Toma ${datos.red.empresa(extremos.opcionFuera?.empresaId)?.nombre ?? 'el camión'} a ${extremos.fuera!.nombre}'
                  '${extremos.opcionFuera?.tarifa == null ? '' : ' · ${extremos.opcionFuera!.tarifa}'}',
                  style: t.textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                OutlinedButton(onPressed: () => context.go('/mapa/viaje/${extremos.fuera!.id}'), child: const Text('Ver todas las opciones')),
              ]),
            ),
          );

    final aviso = Text(
      'Tiempos estimados: caminando a 4.5 km/h y espera de media frecuencia. Camiones en modo demostración '
      '(GPS simulado). Lugares: © OpenStreetMap contributors.',
      style: gris,
    );

    final mapa = Container(
      height: amplio ? double.infinity : 260,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(Tokens.radioTarjeta), border: Border.all(color: t.colorScheme.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: _MapaPlan(extremos: extremos, plan: planes.isEmpty ? null : planes[elegido]),
    );

    final lista = [encabezado, const SizedBox(height: 16), ...tarjetas, ?despues, const SizedBox(height: 12), aviso];
    if (amplio) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 460, child: ListView(children: lista)),
          const SizedBox(width: 24),
          Expanded(child: mapa),
        ]),
      );
    }
    return ListView(padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [mapa, const SizedBox(height: 16), ...lista]);
  }
}

class _TarjetaItinerario extends StatelessWidget {
  const _TarjetaItinerario({required this.plan, required this.indice, required this.elegido, required this.onTap});
  final Itinerario plan;
  final int indice;
  final bool elegido;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final gris = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    final tarifas = {for (final c in plan.camiones) c.tramo.tarifa ?? 'por confirmar'}.toList();
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Tokens.radioTarjeta),
        side: BorderSide(color: elegido ? Tokens.rojo : t.colorScheme.outlineVariant, width: elegido ? 1.5 : 1),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Tokens.radioTarjeta),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text('${plan.tiempoEstimado ? '≈ ' : ''}${plan.minutos.round()} min',
                  style: t.textTheme.headlineSmall?.copyWith(fontFeatures: cifras)),
              const SizedBox(width: 10),
              Expanded(child: _Secuencia(plan: plan)),
              if (indice == 0)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: Tokens.rojo, borderRadius: BorderRadius.circular(6)),
                  child: Text('RECOMENDADA', style: t.textTheme.labelSmall?.copyWith(color: Colors.white)),
                ),
            ]),
            const SizedBox(height: 4),
            Text(
              [
                if (plan.soloCaminar) 'Solo caminando' else plan.transbordos == 0 ? 'Sin transbordo' : '${plan.transbordos} transbordo',
                'caminas ${plan.metrosCaminando.round()} m',
                if (!plan.soloCaminar) 'pasaje ${tarifas.join(' + ')}',
              ].join(' · '),
              style: gris,
            ),
            if (elegido) ...[
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 8),
              for (final (i, p) in plan.pasos.indexed)
                if (p is! PasoCaminar || p.metros >= 30) _FilaPaso(paso: p, numero: i + 1, ultimo: i == plan.pasos.length - 1),
            ] else
              Padding(padding: const EdgeInsets.only(top: 6), child: Text('Toca para ver los pasos', style: gris)),
          ]),
        ),
      ),
    );
  }
}

/// "🚶 › [13] › 🚶" en una línea.
class _Secuencia extends StatelessWidget {
  const _Secuencia({required this.plan});
  final Itinerario plan;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final piezas = <Widget>[];
    for (final p in plan.pasos) {
      if (p is PasoCaminar && p.metros < 30) continue;
      if (piezas.isNotEmpty) piezas.add(Icon(Icons.chevron_right_rounded, size: 16, color: t.colorScheme.outline));
      piezas.add(switch (p) {
        PasoCaminar() => Icon(Icons.directions_walk_rounded, size: 18, color: t.colorScheme.onSurfaceVariant),
        PasoCamion(:final tramo) => Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: Color(tramo.color), borderRadius: BorderRadius.circular(5)),
            child: Text(tramo.sigla, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
          ),
      });
    }
    return Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: piezas);
  }
}

class _FilaPaso extends StatelessWidget {
  const _FilaPaso({required this.paso, required this.numero, required this.ultimo});
  final Paso paso;
  final int numero;
  final bool ultimo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final gris = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant);
    final (icono, color, titulo, detalle) = switch (paso) {
      PasoCaminar(:final metros, :final transbordo) => (
          Icons.directions_walk_rounded,
          t.colorScheme.onSurfaceVariant,
          transbordo ? 'Camina ${metros.round()} m para cambiar de camión' : 'Camina ${metros.round()} m',
          '${paso.minutos.round()} min${ultimo ? ' · llegas a tu destino' : ''}',
        ),
      PasoCamion(:final tramo, :final sube, :final baja, :final hacia, :final minutosViaje) => (
          Icons.directions_bus_filled_rounded,
          Color(tramo.color),
          'Toma ${tramo.nombre} $hacia',
          [
            if (sube != null) 'Sube cerca de $sube',
            if (baja != null) 'bájate cerca de $baja',
            'espera ≈ ${tramo.esperaMin.round()} min, viaje ≈ ${minutosViaje.round()} min',
            if (!tramo.confirmado) 'ruta por confirmar',
          ].join(' · '),
        ),
    };
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Column(children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(color: color.withValues(alpha: .12), shape: BoxShape.circle),
            child: Icon(icono, size: 16, color: color),
          ),
          if (!ultimo) Expanded(child: Container(width: 2, margin: const EdgeInsets.symmetric(vertical: 2), color: t.colorScheme.outlineVariant)),
        ]),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 14, top: 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(titulo, style: t.textTheme.titleSmall),
              Text(detalle, style: gris),
              if (paso case PasoCamion(:final tramo) when tramo.rutaAppId != null)
                TextButton(
                  style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 32)),
                  onPressed: () => context.go('/mapa/ruta/${tramo.rutaAppId}'),
                  child: const Text('Ver horarios de esta ruta'),
                ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _MapaPlan extends StatelessWidget {
  const _MapaPlan({required this.extremos, required this.plan});
  final _Extremos extremos;
  final Itinerario? plan;

  @override
  Widget build(BuildContext context) {
    final p = plan;
    final puntos = [extremos.origen, extremos.destino, if (p != null) for (final c in p.camiones) ...c.trazo];
    Marker punto(LatLng x, Color c, {double tam = 14}) => Marker(
          point: x,
          width: tam + 6,
          height: tam + 6,
          child: Center(
            child: Container(
              width: tam,
              height: tam,
              decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle, border: Border.all(color: c, width: 3)),
            ),
          ),
        );
    return FlutterMap(
      options: MapOptions(
        initialCameraFit: CameraFit.coordinates(coordinates: puntos, padding: const EdgeInsets.all(40), maxZoom: 16),
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.drag | InteractiveFlag.pinchZoom | InteractiveFlag.scrollWheelZoom),
      ),
      children: [
        ...capasBase(context),
        if (p != null)
          PolylineLayer(polylines: [
            for (final paso in p.pasos)
              switch (paso) {
                PasoCaminar(:final desde, :final hasta) => Polyline(
                    points: [desde, hasta],
                    strokeWidth: 3,
                    color: const Color(0xFF4B5563),
                    pattern: StrokePattern.dotted(spacingFactor: 2),
                  ),
                PasoCamion(:final trazo, :final tramo) => Polyline(
                    points: trazo,
                    strokeWidth: 5,
                    color: Color(tramo.color),
                    borderColor: Colors.white,
                    borderStrokeWidth: 1.5,
                  ),
              },
          ]),
        capaEtiquetas(context),
        MarkerLayer(markers: [
          if (p != null)
            for (final c in p.camiones) ...[punto(c.trazo.first, Color(c.tramo.color), tam: 12), punto(c.trazo.last, Color(c.tramo.color), tam: 12)],
          punto(extremos.origen, const Color(0xFF111827)),
          Marker(
            point: extremos.destino,
            width: 36,
            height: 36,
            alignment: Alignment.topCenter,
            child: const Icon(Icons.location_on_rounded, size: 36, color: Tokens.rojo),
          ),
        ]),
        atribucionMapa(),
      ],
    );
  }
}
