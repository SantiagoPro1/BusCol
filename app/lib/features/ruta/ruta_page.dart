import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/hora.dart';
import '../../core/tema.dart';
import '../../core/widgets.dart';
import '../../data/modelos.dart';
import '../../estado.dart';
import '../../gps/simulador_gps.dart';
import '../comun.dart';

/// Detalle de una ruta: recorrido, paradas en orden, unidades en camino y próximas salidas.
class RutaPage extends ConsumerWidget {
  const RutaPage({super.key, required this.rutaId});

  final String rutaId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosProvider);
    if (!datos.rutas.any((r) => r.id == rutaId)) {
      return Scaffold(appBar: AppBar(), body: const EstadoVacio(icono: Icons.route_outlined, titulo: 'No encontramos esa ruta'));
    }
    final ruta = datos.ruta(rutaId);
    final gps = ref.watch(fuenteGpsProvider);
    final ahora = ref.watch(relojProvider);
    final t = Theme.of(context);
    final color = colorRuta(ruta.id);
    final unidades = gps.unidadesEn(ahora, rutaId: ruta.id)..sort((a, b) => b.progreso.compareTo(a.progreso));
    final viajesHoy = gps.viajesDelDia(ruta.id, ahora);
    final terminados = viajesHoy.where((v) => !v.llegadaReal.isAfter(ahora)).toList();
    final duracionHoy = terminados.isEmpty ? null : terminados.map((v) => v.minutos).reduce((a, b) => a + b) / terminados.length;
    final salidas = [
      ...viajesHoy,
      ...gps.viajesDelDia(ruta.id, ahora.add(const Duration(days: 1))),
    ].where((v) => v.salidaProgramada.isAfter(ahora)).take(6).toList();
    final enCorredor = [
      for (final p in datos.paradasConServicio)
        for (final paso in p.rutas)
          if (paso.rutaId == ruta.id) (parada: p, avance: paso.avance),
    ]..sort((a, b) => a.avance.compareTo(b.avance));
    // OSM suele tener la misma parada dos veces (una por sentido): se fusionan las que quedan
    // a menos de 120 m sobre el trazo, prefiriendo la que tiene nombre, y se omite la central.
    final paradas = <({Parada parada, double avance})>[];
    for (final p in enCorredor) {
      if (ruta.km * p.avance < 0.1) continue;
      if (paradas.isNotEmpty && ruta.km * (p.avance - paradas.last.avance) < 0.12) {
        if (paradas.last.parada.sinNombre && !p.parada.sinNombre) paradas.last = p;
        continue;
      }
      paradas.add(p);
    }
    final amplio = MediaQuery.sizeOf(context).width >= Tokens.anchoAmplio;

    final operacion = datos.red.operacion(ruta.id);
    // Terminal de salida real de la ruta (Los Rojos o la Foránea).
    final salida = datos.red.terminal(operacion?.terminalId);
    final nombreSalida = salida?.apodos.firstOrNull ?? 'Los Rojos';
    final enVivo = rutasEnVivo(ref).contains(ruta.id);
    final resumen = _Resumen(datos: [
      // Sin horarios oficiales publicados: la frecuencia es la del simulador.
      ('Frecuencia${enVivo ? '' : ' (simulada)'}', 'Cada ${ruta.cadaMin} min'),
      ('Horario${enVivo ? '' : ' (simulado)'}', '${ruta.primera}–${ruta.ultima}'),
      ('Distancia', '${ruta.km.toStringAsFixed(1)} km'),
      ('Duración típica', '${viajesHoy.isEmpty ? '—' : viajesHoy.first.minutosBase.round()} min'),
      ('Promedio de hoy', duracionHoy == null ? 'Sin viajes aún' : '${duracionHoy.round()} min'),
      ('En servicio', '${unidades.length} de ${ruta.unidades}'),
      (
        (operacion?.empresaIds.length ?? 0) > 1 ? 'Empresas' : 'Empresa',
        operacion == null || operacion.empresaIds.isEmpty
            ? 'Por confirmar'
            : operacion.empresaIds.map((id) => datos.red.empresa(id)?.nombre ?? id).join(' · '),
      ),
      ('Sale de', datos.red.terminal(operacion?.terminalId)?.apodos.firstOrNull ?? 'Por confirmar'),
      ('Tarifa', operacion?.tarifa ?? 'Por confirmar'),
    ]);

    final mapa = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Tokens.radioTarjeta),
        border: Border.all(color: t.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: amplio ? 420 : 240,
        child: FlutterMap(
          options: MapOptions(
            initialCameraFit: CameraFit.coordinates(coordinates: ruta.trazo, padding: const EdgeInsets.all(32)),
            interactionOptions: const InteractionOptions(flags: InteractiveFlag.drag | InteractiveFlag.pinchZoom | InteractiveFlag.scrollWheelZoom),
          ),
          children: [
            ...capasBase(context),
            PolylineLayer(polylines: [trazoRuta(context, ruta, ancho: 4)]),
            capaEtiquetas(context),
            MarkerLayer(markers: [
              for (final p in paradas)
                Marker(
                  // Pegada al trazo, para que caiga sobre la línea de la ruta.
                  point: Trazo(ruta.trazo).puntoEn(p.avance).$1,
                  width: 24,
                  height: 24,
                  child: PuntoParada(
                    nombre: datos.nombreParada(p.parada),
                    color: colorRuta(ruta.id),
                    zoomMinimo: 0,
                    onTap: () => context.go('/mapa/parada/${p.parada.id}'),
                  ),
                ),
              Marker(
                point: salida?.posicion ?? datos.central,
                width: 40,
                height: 40,
                child: MarcadorCentral(nombre: salida?.nombre ?? datos.nombreCentral, foranea: salida?.tipo == TipoTerminal.foranea),
              ),
              Marker(point: ruta.destino, width: 36, height: 36, child: Icon(Icons.flag_rounded, color: color, size: 32)),
              for (final u in unidades) Marker(point: u.posicion, width: 44, height: 44, child: MarcadorCamion(unidad: u, ruta: ruta)),
            ]),
            atribucionMapa(),
          ],
        ),
      ),
    );

    final salidasWidget = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      EtiquetaSeccion('Próximas salidas de $nombreSalida', padding: const EdgeInsets.fromLTRB(2, 0, 2, 4)),
      const SizedBox(height: 8),
      if (salidas.isEmpty) const Text('No hay más salidas programadas.'),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final v in salidas)
          Chip(
            label: Text('${hhmm(v.salidaProgramada)}${fechaDe(v.salidaProgramada) != fechaDe(ahora) ? ' (mañana)' : ''}'),
          ),
      ]),
    ]);

    final lineaTiempo = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const EtiquetaSeccion('Recorrido', padding: EdgeInsets.fromLTRB(2, 0, 2, 0)),
      const SizedBox(height: 4),
      Text('${enCorredor.length} paradas de OpenStreetMap a 300 m o menos del trazo (${paradas.length} puntos de parada)',
          style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
      const SizedBox(height: 12),
      _ParadaLinea(
        titulo: salida?.nombre ?? datos.nombreCentral,
        subtitulo: 'Salida',
        color: color,
        primero: true,
        icono: Icons.directions_bus_filled_rounded,
        camiones: unidades.where((u) => u.progreso < (paradas.firstOrNull?.avance ?? 1)).toList(),
      ),
      for (var i = 0; i < paradas.length; i++)
        _ParadaLinea(
          titulo: paradas[i].parada.sinNombre ? 'Parada sin nombre' : paradas[i].parada.nombreOsm,
          subtitulo: 'km ${(ruta.km * paradas[i].avance).toStringAsFixed(1)} · ${_proxima(gps.proximasLlegadas(paradas[i].parada, ahora, maximo: 1, rutaId: ruta.id), ahora)}',
          color: color,
          onTap: () => context.go('/mapa/parada/${paradas[i].parada.id}'),
          camiones: unidades.where((u) {
            final siguiente = i + 1 < paradas.length ? paradas[i + 1].avance : 1.0;
            return u.progreso >= paradas[i].avance && u.progreso < siguiente;
          }).toList(),
        ),
      _ParadaLinea(titulo: ruta.nombre, subtitulo: 'Destino · ${ruta.km.toStringAsFixed(1)} km', color: color, ultimo: true, icono: Icons.flag_rounded),
    ]);

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          InsigniaRuta(ruta, tamano: 32),
          const SizedBox(width: 10),
          Flexible(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(ruta.nombre, overflow: TextOverflow.ellipsis),
              Text(
                'Desde ${datos.red.terminal(datos.red.operacion(ruta.id)?.terminalId)?.apodos.firstOrNull ?? 'Colima'}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
              ),
            ]),
          ),
        ]),
        actions: [
          const AvisoSimulado(compacto: true),
          IconButton(
            tooltip: 'Reportar algo en esta ruta',
            onPressed: () => context.go(Uri(path: '/reportar', queryParameters: {'ruta': ruta.id}).toString()),
            icon: const Icon(Icons.flag_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: amplio
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                flex: 5,
                child: ListView(padding: const EdgeInsets.all(24), children: [
                  Text('Servicio ${operacion?.servicio ?? ruta.tipo.etiqueta.toLowerCase()}', style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                  const SizedBox(height: 12),
                  AvisoOrigen(enVivo: enVivo),
                  const SizedBox(height: 12),
                  resumen,
                  if (operacion?.nota case final nota?) ...[const SizedBox(height: 8), _Nota(nota)],
                  const SizedBox(height: 24),
                  mapa,
                  const SizedBox(height: 24),
                  salidasWidget,
                ]),
              ),
              Expanded(flex: 4, child: ListView(padding: const EdgeInsets.fromLTRB(8, 24, 24, 24), children: [lineaTiempo])),
            ])
          : ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32), children: [
              Text('Servicio ${operacion?.servicio ?? ruta.tipo.etiqueta.toLowerCase()}', style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
              const SizedBox(height: 12),
              AvisoOrigen(enVivo: enVivo),
              const SizedBox(height: 12),
              resumen,
              if (operacion?.nota case final nota?) ...[const SizedBox(height: 8), _Nota(nota)],
              const SizedBox(height: 16),
              mapa,
              const SizedBox(height: 20),
              salidasWidget,
              const SizedBox(height: 24),
              lineaTiempo,
            ]),
    );
  }

  static String _proxima(List<Llegada> l, DateTime ahora) =>
      l.isEmpty ? 'sin más pasos hoy' : 'pasa en ${formatoEspera(l.first.hora.difference(ahora))}';
}

class _Nota extends StatelessWidget {
  const _Nota(this.texto);
  final String texto;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(Icons.info_outline_rounded, size: 16, color: t.colorScheme.onSurfaceVariant),
      const SizedBox(width: 6),
      Expanded(child: Text(texto, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant))),
    ]);
  }
}

/// Datos clave de la ruta en una tarjeta con celdas separadas por líneas finas.
class _Resumen extends StatelessWidget {
  const _Resumen({required this.datos});

  final List<(String, String)> datos;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return LayoutBuilder(builder: (context, c) {
      final columnas = c.maxWidth >= 560 ? 3 : 2;
      final ancho = (c.maxWidth - 2) / columnas; // 2 px del borde de la tarjeta
      return Card(
        clipBehavior: Clip.antiAlias,
        child: Wrap(children: [
          for (final (i, (etiqueta, valor)) in datos.indexed)
            Container(
              width: ancho,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              decoration: BoxDecoration(
                border: Border(
                  right: (i + 1) % columnas == 0 ? BorderSide.none : BorderSide(color: t.colorScheme.outlineVariant),
                  bottom: i >= datos.length - columnas ? BorderSide.none : BorderSide(color: t.colorScheme.outlineVariant),
                ),
              ),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(etiqueta.toUpperCase(), style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                const SizedBox(height: 6),
                Text(valor, style: t.textTheme.titleMedium?.copyWith(fontFeatures: cifras)),
              ]),
            ),
        ]),
      );
    });
  }
}

/// Un nodo de la línea vertical del recorrido, con los camiones que van en ese tramo.
class _ParadaLinea extends StatelessWidget {
  const _ParadaLinea({
    required this.titulo,
    required this.subtitulo,
    required this.color,
    this.primero = false,
    this.ultimo = false,
    this.icono,
    this.camiones = const [],
    this.onTap,
  });

  final String titulo;
  final String subtitulo;
  final Color color;
  final bool primero;
  final bool ultimo;
  final IconData? icono;
  final List<UnidadEnVivo> camiones;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final extremo = icono != null;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Tokens.radioControl),
      child: IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            width: 36,
            child: Stack(alignment: Alignment.topCenter, children: [
              Positioned(
                top: primero ? 18 : 0,
                bottom: ultimo ? null : 0,
                height: ultimo ? 18 : null,
                child: Container(width: 2, color: color.withValues(alpha: .7)),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: extremo
                    ? Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(6)),
                        child: Icon(icono, size: 13, color: Colors.white),
                      )
                    : Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(top: 6),
                        decoration: BoxDecoration(color: t.colorScheme.surface, shape: BoxShape.circle, border: Border.all(color: color, width: 2)),
                      ),
              ),
            ]),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(titulo, style: t.textTheme.titleSmall?.copyWith(fontWeight: extremo ? FontWeight.w600 : FontWeight.w500)),
                Text(subtitulo, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
                for (final u in camiones)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: t.colorScheme.surface,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: t.colorScheme.outlineVariant),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.directions_bus_rounded, size: 16, color: color),
                        const SizedBox(width: 6),
                        Text('${u.viaje.unidad} · ${(u.progreso * 100).round()} %',
                            style: t.textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
                        if (u.viaje.incidente) ...[
                          const SizedBox(width: 6),
                          Icon(Icons.warning_amber_rounded, size: 16, color: t.colorScheme.error),
                        ],
                      ]),
                    ),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
