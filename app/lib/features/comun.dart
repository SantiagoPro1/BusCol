import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../core/hora.dart';
import '../core/tema.dart';
import '../core/widgets.dart';
import '../data/modelos.dart';
import '../estado.dart';
import '../gps/simulador_gps.dart';

const _esri = 'https://server.arcgisonline.com/ArcGIS/rest/services/Canvas';

bool _oscuro(BuildContext context) => Theme.of(context).brightness == Brightness.dark;

/// En la web el mapa base sale de mosaicos propios (web/mapa, generados con tool/mapa_sin_conexion.py
/// desde OpenStreetMap), así la app funciona sin internet. Fuera de esa zona usa Esri si hay red.
const _sinConexion = kIsWeb;

/// Mapa base gris neutro: calles discretas para que resalten las rutas.
List<Widget> capasBase(BuildContext context) => [
      if (_sinConexion)
        TileLayer(
          urlTemplate: 'mapa/{z}/{x}/{y}.png',
          fallbackUrl: '$_esri/World_Light_Gray_Base/MapServer/tile/{z}/{y}/{x}',
          userAgentPackageName: 'mx.buscol.buscol',
          maxNativeZoom: 16,
          maxZoom: 19,
          tileBuilder: _oscuro(context) ? darkModeTileBuilder : null,
        )
      else
        TileLayer(
          urlTemplate: '$_esri/${_oscuro(context) ? 'World_Dark_Gray_Base' : 'World_Light_Gray_Base'}/MapServer/tile/{z}/{y}/{x}',
          userAgentPackageName: 'mx.buscol.buscol',
          maxNativeZoom: 16,
          maxZoom: 19,
        ),
    ];

/// Etiquetas (calles, colonias) por encima de las rutas. Los mosaicos sin conexión ya traen los
/// nombres de los poblados.
Widget capaEtiquetas(BuildContext context) => _sinConexion
    ? const SizedBox.shrink()
    : TileLayer(
        urlTemplate: '$_esri/${_oscuro(context) ? 'World_Dark_Gray_Reference' : 'World_Light_Gray_Reference'}/MapServer/tile/{z}/{y}/{x}',
        userAgentPackageName: 'mx.buscol.buscol',
        maxNativeZoom: 16,
        maxZoom: 19,
      );

Widget atribucionMapa() => const RichAttributionWidget(
      alignment: AttributionAlignment.bottomLeft,
      showFlutterMapAttribution: false,
      attributions: [
        TextSourceAttribution(_sinConexion ? 'Mapa: © OpenStreetMap contributors' : 'Esri, HERE, Garmin, © OpenStreetMap contributors'),
        TextSourceAttribution('Paradas: © OpenStreetMap contributors (ODbL)'),
        TextSourceAttribution('Trazos: OSRM'),
      ],
    );

/// Trazo de ruta con borde blanco fino.
Polyline trazoRuta(BuildContext context, Ruta r, {double opacidad = 1, double ancho = 3.5, List<LatLng>? puntos}) => Polyline(
      points: puntos ?? r.trazo,
      color: colorRuta(r.id).withValues(alpha: opacidad),
      strokeWidth: ancho,
      borderColor: (_oscuro(context) ? const Color(0xFF0B0E13) : Colors.white).withValues(alpha: .85 * opacidad),
      borderStrokeWidth: 1.5,
      strokeCap: StrokeCap.round,
      strokeJoin: StrokeJoin.round,
    );

/// Marcador de camión: círculo del color de la ruta con flecha de rumbo.
class MarcadorCamion extends StatelessWidget {
  const MarcadorCamion({super.key, required this.unidad, required this.ruta, this.seleccionado = false, this.onTap});

  final UnidadEnVivo unidad;
  final Ruta ruta;
  final bool seleccionado;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = unidad.fueraDeRuta ? Colors.grey : colorRuta(ruta.id);
    final tam = seleccionado ? 30.0 : 22.0;
    final regreso = unidad.sentido == Sentido.regreso;
    final borde = _oscuro(context) ? const Color(0xFF0B0E13) : Colors.white;
    return Semantics(
      button: true,
      label: 'Camión ${unidad.viaje.unidad}, ruta ${ruta.nombre}${unidad.real ? ', GPS real' : ''}',
      child: GestureDetector(
        onTap: onTap,
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          // En vivo: halo verde que late detrás del camión.
          if (unidad.real) PuntoLatiendo(tamano: tam + 4),
          AnimatedContainer(
            duration: Tokens.transicion,
            width: tam,
            height: tam,
            decoration: BoxDecoration(
              // De regreso a Los Rojos: círculo blanco con borde del color de la ruta.
              // GPS real: aro verde sólido de 3 px (se entiende aunque el pulso esté detenido).
              color: regreso ? borde : color,
              shape: BoxShape.circle,
              border: Border.all(
                color: unidad.real ? ColoresEstado.de(context).exito : (regreso ? color : borde),
                width: unidad.real ? 3 : 2,
              ),
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: .18), blurRadius: 3, offset: const Offset(0, 1)),
                if (seleccionado) BoxShadow(color: color.withValues(alpha: .28), spreadRadius: 6),
              ],
            ),
            child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
              Transform.rotate(
                angle: unidad.rumbo * 3.1415926535 / 180,
                child: Icon(Icons.navigation_rounded, color: regreso ? color : Colors.white, size: tam * .55),
              ),

              if (unidad.viaje.incidente)
                Positioned(
                  right: -3,
                  top: -3,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.error, shape: BoxShape.circle, border: Border.all(color: borde, width: 1.5)),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Punto de parada en el mapa.
class PuntoParada extends StatelessWidget {
  const PuntoParada({super.key, this.destacada = false, this.onTap, required this.nombre, this.color, this.zoomMinimo = 13});

  final bool destacada;
  final VoidCallback? onTap;
  final String nombre;

  /// Color de la ruta a la que pertenece (borde del punto, como en los mapas de transporte).
  final Color? color;

  /// Por debajo de este zoom no se dibuja: a escala de ciudad las paradas solo ensucian el mapa.
  final double zoomMinimo;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    final zoom = MapCamera.maybeOf(context)?.zoom;
    if (!destacada && zoom != null && zoom < zoomMinimo) return const SizedBox.shrink();
    final tam = destacada ? 14.0 : (zoom != null && zoom >= 15 ? 11.0 : 9.0);
    return Semantics(
      button: true,
      label: 'Parada $nombre',
      child: Tooltip(
        message: nombre,
        waitDuration: const Duration(milliseconds: 400),
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Center(
            child: Container(
              width: tam,
              height: tam,
              decoration: BoxDecoration(
                // Siempre blanco (también en modo oscuro), para que se lea sobre la línea de la ruta.
                color: destacada ? esquema.primary : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: destacada ? Colors.white : (color ?? const Color(0xFF4B5563)), width: destacada ? 2 : 2.5),
                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .25), blurRadius: 2)],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Marcador de la Central "Los Rojos".
class MarcadorCentral extends StatelessWidget {
  const MarcadorCentral({super.key, this.nombre = 'Central "Los Rojos"', this.foranea = false});

  final String nombre;

  /// Terminal foránea: se dibuja en blanco con borde rojo para distinguirla de Los Rojos.
  final bool foranea;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Tooltip(
      message: nombre,
      child: Center(
        child: Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: foranea ? esquema.surface : Tokens.rojo,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: foranea ? Tokens.rojo : esquema.surface, width: 2),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .2), blurRadius: 4, offset: const Offset(0, 1))],
          ),
          child: Icon(
            foranea ? Icons.airport_shuttle_rounded : Icons.directions_bus_filled_rounded,
            color: foranea ? Tokens.rojo : Tokens.amarillo,
            size: 17,
          ),
        ),
      ),
    );
  }
}

/// Siguiente parada de un camión en su ruta y cuándo llega a ella.
({Parada parada, double avance, DateTime hora})? proximaParada(DatosBusCol datos, UnidadEnVivo u) {
  ({Parada parada, double avance, DateTime hora})? mejor;
  for (final p in datos.paradasConServicio) {
    for (final paso in p.rutas) {
      if (paso.rutaId != u.viaje.rutaId || paso.avance <= u.progreso) continue;
      if (mejor == null || paso.avance < mejor.avance) {
        mejor = (parada: p, avance: paso.avance, hora: u.viaje.pasoPor(paso.avance));
      }
    }
  }
  return mejor;
}

/// Estado de un viaje: punto de color + texto (a tiempo / retraso / incidente / programado).
class ChipRetraso extends StatelessWidget {
  const ChipRetraso({super.key, required this.retrasoMin, this.incidente = false, this.programado = false});

  final double retrasoMin;
  final bool incidente;
  final bool programado;

  @override
  Widget build(BuildContext context) {
    final c = ColoresEstado.de(context);
    final esquema = Theme.of(context).colorScheme;
    final (color, texto) = switch (this) {
      _ when incidente => (esquema.error, 'Incidente'),
      _ when programado => (esquema.onSurfaceVariant, 'Programado'),
      _ when retrasoMin >= 3 => (c.advertencia, 'Retraso ${formatoRetraso(retrasoMin)}'),
      _ => (c.exito, retrasoMin <= -1 ? 'Adelantado' : 'A tiempo'),
    };
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 6, height: 6, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(texto, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

/// Reloj de la app con controles de demostración (velocidad y saltar a hora pico).
class RelojDemo extends ConsumerWidget {
  const RelojDemo({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ahora = ref.watch(relojProvider);
    final reloj = ref.read(relojProvider.notifier);
    final t = Theme.of(context);
    final acelerado = reloj.velocidad > 1;
    return MenuAnchor(
      alignmentOffset: const Offset(0, 4),
      builder: (context, control, _) => Material(
        color: t.colorScheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6), side: BorderSide(color: t.colorScheme.outlineVariant)),
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => control.isOpen ? control.close() : control.open(),
          child: SizedBox(
            height: 28,
            child: Padding(
              padding: const EdgeInsets.only(left: 10, right: 4),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(acelerado ? Icons.fast_forward_rounded : Icons.schedule_rounded, size: 14, color: t.colorScheme.onSurfaceVariant),
                const SizedBox(width: 6),
                Text(
                  acelerado ? '${hhmm(ahora)} · ×${reloj.velocidad}' : hhmm(ahora),
                  style: t.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w600, fontFeatures: cifras),
                ),
                Icon(Icons.expand_more_rounded, size: 18, color: t.colorScheme.onSurfaceVariant),
              ]),
            ),
          ),
        ),
      ),
      menuChildren: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
          child: Text('MODO DEMOSTRACIÓN', style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        ),
        for (final v in const [1, 10, 60])
          MenuItemButton(
            leadingIcon: Icon(reloj.velocidad == v ? Icons.check_rounded : null, size: 18),
            onPressed: () => reloj.cambiarVelocidad(v),
            child: Text(v == 1 ? 'Tiempo real' : 'Acelerar ×$v'),
          ),
        const Divider(),
        MenuItemButton(
          leadingIcon: const Icon(Icons.wb_sunny_outlined, size: 18),
          onPressed: () => reloj.irA(aHora(fechaDe(ahora), '07:40')),
          child: const Text('Ir a hora pico (7:40)'),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.restore_rounded, size: 18),
          onPressed: reloj.volverAhora,
          child: const Text('Volver a la hora actual'),
        ),
      ],
    );
  }
}

/// Botón de tema claro/oscuro.
class BotonTema extends ConsumerWidget {
  const BotonTema({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final oscuro = _oscuro(context);
    return IconButton(
      tooltip: oscuro ? 'Tema claro' : 'Tema oscuro',
      onPressed: () => ref.read(modoTemaProvider.notifier).cambiar(oscuro ? ThemeMode.light : ThemeMode.dark),
      icon: Icon(oscuro ? Icons.light_mode_outlined : Icons.dark_mode_outlined, size: 20),
    );
  }
}

/// Parada lista para dibujar: pegada al trazo de su ruta.
class ParadaEnMapa {
  const ParadaEnMapa({required this.parada, required this.ruta, required this.punto, required this.avance});
  final Parada parada;
  final Ruta ruta;
  final LatLng punto;
  final double avance;
}

/// Reglas para que las paradas del mapa "tengan sentido":
/// - solo las que están sobre la ruta ([distanciaMaxM] del trazo; el corredor de 300 m de la
///   capa Oro sigue usándose para el análisis, pero no se dibuja);
/// - se pegan al trazo (punto proyectado), para que caigan sobre la línea;
/// - se fusionan las que quedan a menos de [separacionM] sobre la misma ruta (OSM suele tener una
///   por sentido), prefiriendo la que tiene nombre;
/// - se omiten las que están encima de una terminal (ya tiene su propio marcador).
List<ParadaEnMapa> paradasEnMapa(DatosBusCol datos, {double distanciaMaxM = 80, double separacionM = 60, Set<String>? rutas}) {
  const terminalM = 120.0;
  final terminales = [datos.central, for (final t in datos.red.terminales) ?t.posicion];
  const dist = Distance();
  final porRuta = <String, List<ParadaEnMapa>>{};
  for (final p in datos.paradasConServicio) {
    if (terminales.any((t) => dist(t, p.posicion) < terminalM)) continue;
    // La ruta más cercana a la que pertenece la parada.
    PasoRuta? mejor;
    for (final paso in p.rutas) {
      if (rutas != null && !rutas.contains(paso.rutaId)) continue;
      if (paso.distanciaM <= distanciaMaxM && (mejor == null || paso.distanciaM < mejor.distanciaM)) mejor = paso;
    }
    if (mejor == null || !datos.rutas.any((r) => r.id == mejor!.rutaId)) continue;
    final ruta = datos.ruta(mejor.rutaId);
    final (punto, _) = _trazos.putIfAbsent(ruta.id, () => Trazo(ruta.trazo)).puntoEn(mejor.avance);
    porRuta.putIfAbsent(ruta.id, () => []).add(ParadaEnMapa(parada: p, ruta: ruta, punto: punto, avance: mejor.avance));
  }
  final salida = <ParadaEnMapa>[];
  for (final lista in porRuta.values) {
    lista.sort((a, b) => a.avance.compareTo(b.avance));
    for (final x in lista) {
      final previa = salida.isEmpty || salida.last.ruta.id != x.ruta.id ? null : salida.last;
      if (previa != null && (x.avance - previa.avance) * x.ruta.metros < separacionM) {
        if (previa.parada.sinNombre && !x.parada.sinNombre) salida[salida.length - 1] = x;
        continue;
      }
      salida.add(x);
    }
  }
  return salida;
}

final _trazos = <String, Trazo>{};
