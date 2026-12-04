import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/hora.dart';
import '../../core/tema.dart';
import '../../core/widgets.dart';
import '../../data/modelos.dart';
import '../../estado.dart';
import '../comun.dart';

/// "¿Cuándo llega mi camión?": próximas llegadas a una parada con cuenta regresiva.
class ParadaPage extends ConsumerStatefulWidget {
  const ParadaPage({super.key, required this.paradaId});

  final String paradaId;

  @override
  ConsumerState<ParadaPage> createState() => _ParadaPageState();
}

class _ParadaPageState extends ConsumerState<ParadaPage> {
  String? _ruta;

  @override
  Widget build(BuildContext context) {
    final datos = ref.watch(datosProvider);
    final parada = datos.parada(widget.paradaId);
    if (parada == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EstadoVacio(icono: Icons.wrong_location_outlined, titulo: 'No encontramos esa parada'),
      );
    }
    final ahora = ref.watch(relojProvider);
    final favorita = ref.watch(favoritasProvider).contains(parada.id);
    final llegadas = ref.watch(fuenteGpsProvider).proximasLlegadas(parada, ahora, maximo: 8, rutaId: _ruta);
    final t = Theme.of(context);
    final nombre = datos.nombreParada(parada);
    final amplio = MediaQuery.sizeOf(context).width >= Tokens.anchoAmplio;

    final encabezado = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(nombre, style: t.textTheme.headlineSmall),
      const SizedBox(height: 6),
      Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        if (parada.refugio) const _Amenidad(icono: Icons.roofing_rounded, texto: 'Techo'),
        if (parada.banca) const _Amenidad(icono: Icons.event_seat_outlined, texto: 'Banca'),
        _Amenidad(icono: Icons.tag_rounded, texto: 'OSM ${parada.osmId}'),
      ]),
      const SizedBox(height: 16),
      if (parada.rutas.length > 1)
        Wrap(spacing: 8, runSpacing: 8, children: [
          ChoiceChip(label: const Text('Todas'), selected: _ruta == null, onSelected: (_) => setState(() => _ruta = null)),
          for (final paso in parada.rutas)
            ChoiceChip(
              avatar: Container(width: 8, height: 8, decoration: BoxDecoration(color: colorRuta(paso.rutaId), shape: BoxShape.circle)),
              label: Text('${datos.ruta(paso.rutaId).sigla} ${datos.ruta(paso.rutaId).nombre}'),
              selected: _ruta == paso.rutaId,
              onSelected: (_) => setState(() => _ruta = paso.rutaId),
            ),
        ]),
    ]);

    final cuerpoLlegadas = llegadas.isEmpty
        ? const EstadoVacio(
            icono: Icons.bedtime_outlined,
            titulo: 'No hay más camiones por hoy',
            detalle: 'El servicio empieza de nuevo mañana temprano.',
          )
        : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _LlegadaPrincipal(llegada: llegadas.first, ahora: ahora),
            if (llegadas.length > 1) ...[
              const EtiquetaSeccion('Siguientes llegadas', padding: EdgeInsets.fromLTRB(2, 24, 2, 8)),
              Card(
                clipBehavior: Clip.antiAlias,
                child: Column(children: [
                  for (final (i, l) in llegadas.skip(1).indexed) ...[
                    if (i > 0) const Divider(),
                    _FilaLlegada(llegada: l, ahora: ahora),
                  ],
                ]),
              ),
            ],
            const SizedBox(height: 12),
            Text(
              'Sentido: saliendo de Los Rojos. Los camiones que aún no salen se estiman con el horario y la duración típica.',
              style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant),
            ),
          ]);

    final mapa = Container(
      height: amplio ? double.infinity : 200,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Tokens.radioTarjeta),
        border: Border.all(color: t.colorScheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: _MiniMapa(parada: parada, rutaFiltro: _ruta, llegada: llegadas.firstOrNull),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Parada'),
        actions: [
          const AvisoSimulado(compacto: true),
          IconButton(
            tooltip: favorita ? 'Quitar de mis paradas' : 'Guardar en mis paradas',
            onPressed: () => ref.read(favoritasProvider.notifier).alternar(parada.id),
            icon: Icon(favorita ? Icons.star_rounded : Icons.star_outline_rounded, color: favorita ? t.colorScheme.primary : null),
          ),
          IconButton(
            tooltip: 'Reportar algo en esta parada',
            onPressed: () => context.go(Uri(path: '/reportar', queryParameters: {
              'parada': parada.id,
              'ruta': ?_ruta,
            }).toString()),
            icon: const Icon(Icons.flag_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: amplio
          ? Padding(
              padding: const EdgeInsets.all(24),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 460,
                  child: ListView(children: [encabezado, const SizedBox(height: 20), cuerpoLlegadas]),
                ),
                const SizedBox(width: 24),
                Expanded(child: mapa),
              ]),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [encabezado, const SizedBox(height: 16), mapa, const SizedBox(height: 20), cuerpoLlegadas],
            ),
    );
  }
}

class _Amenidad extends StatelessWidget {
  const _Amenidad({required this.icono, required this.texto});

  final IconData icono;
  final String texto;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icono, size: 16, color: t.colorScheme.onSurfaceVariant),
      const SizedBox(width: 4),
      Text(texto, style: t.textTheme.labelMedium?.copyWith(color: t.colorScheme.onSurfaceVariant)),
    ]);
  }
}

/// Tarjeta principal: "Llega en 6 min".
class _LlegadaPrincipal extends ConsumerWidget {
  const _LlegadaPrincipal({required this.llegada, required this.ahora});

  final Llegada llegada;
  final DateTime ahora;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final enVivo = rutasEnVivo(ref).contains(llegada.ruta.id);
    final espera = llegada.hora.difference(ahora);
    final inminente = espera.inSeconds < 60;
    final enCamino = llegada.estado == EstadoLlegada.enCamino;
    final gris = t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant, fontFeatures: cifras);

    Widget dato(String etiqueta, String valor) => Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(etiqueta.toUpperCase(), style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
            const SizedBox(height: 4),
            Text(valor, style: t.textTheme.titleSmall?.copyWith(fontFeatures: cifras)),
          ]),
        );

    return Semantics(
      liveRegion: true,
      label: inminente
          ? 'Tu camión está por llegar, menos de un minuto'
          : 'Ruta ${llegada.ruta.nombre} llega en ${formatoEspera(espera)}',
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(enCamino ? 'PRÓXIMA LLEGADA' : 'PRÓXIMO CAMIÓN (PROGRAMADO)',
                style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
              const Spacer(),
              // Programado: el encabezado ya lo dice; solo se marca la fuente y el estado si va en camino.
              if (enCamino) ...[
                EtiquetaFuente(enVivo: enVivo),
                const SizedBox(width: 6),
                ChipRetraso(retrasoMin: llegada.retrasoMin, incidente: llegada.viaje.incidente),
              ],
            ]),
            const SizedBox(height: 12),
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: AnimatedSwitcher(
                  duration: Tokens.respuesta,
                  layoutBuilder: (actual, previos) => Stack(
                    alignment: Alignment.centerLeft,
                    children: [...previos, ?actual],
                  ),
                  child: Text(
                    // Sin GPS no se sabe el minuto exacto: el dato principal es la hora del horario.
                    !enCamino ? 'Pasa a las ${hhmm(llegada.hora)}' : (inminente ? 'Llegando' : 'Llega en ${formatoEspera(espera)}'),
                    key: ValueKey('${llegada.estado}${formatoEspera(espera)}'),
                    style: t.textTheme.displaySmall?.copyWith(fontSize: 34, fontWeight: FontWeight.w600, fontFeatures: cifras),
                  ),
                ),
              ),
              InsigniaRuta(llegada.ruta, tamano: 36),
            ]),
            const SizedBox(height: 6),
            Text(
              !enCamino ? 'En aproximadamente ${formatoEspera(espera)} · rumbo a ${llegada.ruta.nombre}' : 'Rumbo a ${llegada.ruta.nombre} · desde Los Rojos',
              style: t.textTheme.bodyMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 14),
            Row(children: [
              if (enCamino) dato('Hora estimada', hhmm(llegada.hora)),
              dato(enCamino ? 'Programada' : 'Sale de Los Rojos', hhmm(enCamino ? llegada.horaProgramada : llegada.viaje.salidaProgramada)),
              dato(enCamino ? 'Unidad' : 'Ruta', enCamino ? llegada.viaje.unidad : '${llegada.ruta.sigla} · ${llegada.ruta.nombre}'),
            ]),
            if (enCamino && llegada.viaje.incidente) ...[
              const SizedBox(height: 14),
              Text('Incidente reportado en esta ruta. Información pendiente de confirmar.',
                  style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.error)),
            ] else if (!enCamino) ...[
              const SizedBox(height: 14),
              Text('Estimación con el horario y la duración típica; se actualiza cuando la unidad sale.', style: gris),
            ] else ...[
              const SizedBox(height: 14),
              Text(
                enVivo
                    ? 'Calculado con la ubicación real del camión (GPS en vivo).'
                    : 'Ubicación simulada: esta ruta aún no tiene GPS.',
                style: gris,
              ),
            ],
          ]),
        ),
      ),
    );
  }
}

class _FilaLlegada extends StatelessWidget {
  const _FilaLlegada({required this.llegada, required this.ahora});

  final Llegada llegada;
  final DateTime ahora;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final enCamino = llegada.estado == EstadoLlegada.enCamino;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(children: [
        InsigniaRuta(llegada.ruta, tamano: 30),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(llegada.ruta.nombre, style: t.textTheme.titleSmall),
            const SizedBox(height: 4),
            Row(children: [
              Text(hhmm(llegada.hora), style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant, fontFeatures: cifras)),
              const SizedBox(width: 8),
              ChipRetraso(retrasoMin: llegada.retrasoMin, incidente: llegada.viaje.incidente && enCamino, programado: !enCamino),
            ]),
          ]),
        ),
        Text(
          formatoEspera(llegada.hora.difference(ahora)),
          style: t.textTheme.titleMedium?.copyWith(fontFeatures: cifras, color: enCamino ? null : t.colorScheme.onSurfaceVariant),
        ),
      ]),
    );
  }
}

class _MiniMapa extends ConsumerWidget {
  const _MiniMapa({required this.parada, required this.rutaFiltro, required this.llegada});

  final Parada parada;
  final String? rutaFiltro;
  final Llegada? llegada;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosProvider);
    final ahora = ref.watch(relojProvider);
    final ids = {for (final p in parada.rutas) p.rutaId};
    final unidades = ref.watch(fuenteGpsProvider).unidadesEn(ahora).where((u) => ids.contains(u.viaje.rutaId));
    return FlutterMap(
      options: MapOptions(
        initialCenter: parada.posicion,
        initialZoom: 14.5,
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.drag | InteractiveFlag.pinchZoom | InteractiveFlag.scrollWheelZoom),
      ),
      children: [
        ...capasBase(context),
        PolylineLayer(polylines: [
          for (final id in ids)
            trazoRuta(context, datos.ruta(id), opacidad: rutaFiltro == null || rutaFiltro == id ? 1 : .3),
        ]),
        capaEtiquetas(context),
        MarkerLayer(markers: [
          for (final u in unidades)
            Marker(
              point: u.posicion,
              width: 44,
              height: 44,
              child: MarcadorCamion(
                unidad: u,
                ruta: datos.ruta(u.viaje.rutaId),
                seleccionado: llegada?.viaje.unidad == u.viaje.unidad,
              ),
            ),
          Marker(
            point: parada.posicion,
            width: 40,
            height: 40,
            child: Icon(Icons.location_on_rounded, size: 40, color: Theme.of(context).colorScheme.primary),
            alignment: Alignment.topCenter,
          ),
        ]),
        atribucionMapa(),
      ],
    );
  }
}
