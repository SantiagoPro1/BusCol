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

/// "¿Cómo llego a…?": qué camión tomar, en qué terminal, cuánto cuesta y cuándo sale.
class ViajePage extends ConsumerWidget {
  const ViajePage({super.key, required this.destinoId});

  final String destinoId;

  /// Orden de recomendación: lo confirmado primero; entre iguales, lo más barato de abordar
  /// (urbano < suburbano < foráneo) y lo que tiene seguimiento en la app.
  static List<OpcionViaje> ordenar(DatosBusCol datos, Destino d) {
    int servicio(String s) =>
        s.startsWith('urb') ? 0 : (s.startsWith('sub') ? 1 : 2);
    int certeza(Certeza c) => c.index; // confirmado < equipo < porConfirmar
    int enApp(OpcionViaje o) => rutaDeApp(datos, d, o) == null ? 1 : 0;
    return [...d.opciones]..sort((a, b) {
      for (final c in [
        certeza(a.certeza) - certeza(b.certeza),
        enApp(a) - enApp(b),
        servicio(a.servicio) - servicio(b.servicio),
      ]) {
        if (c != 0) return c;
      }
      return 0;
    });
  }

  /// Ruta de la app (con mapa y horario) que corresponde a esta opción, si existe.
  static Ruta? rutaDeApp(DatosBusCol datos, Destino d, OpcionViaje o) {
    for (final op in datos.red.operaciones) {
      if (op.destinoId != d.id || op.terminalId != o.terminalId) continue;
      if (!datos.rutas.any((r) => r.id == op.rutaId)) continue;
      final otraEmpresa = o.empresaId != null && op.empresaIds.isNotEmpty && !op.empresaIds.contains(o.empresaId);
      if (otraEmpresa) continue;
      return datos.ruta(op.rutaId);
    }
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosProvider);
    final destino = datos.guia.destino(destinoId);
    final t = Theme.of(context);
    if (destino == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const EstadoVacio(
          icono: Icons.travel_explore_rounded,
          titulo: 'No encontramos ese destino',
        ),
      );
    }
    final opciones = ordenar(datos, destino);
    final amplio = MediaQuery.sizeOf(context).width >= Tokens.anchoAmplio;

    final encabezado = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Cómo llegar a ${destino.nombre}',
          style: t.textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          'Desde Colima · ${destino.municipio} · ${opciones.length} ${opciones.length == 1 ? 'opción' : 'opciones'}',
          style: t.textTheme.bodyMedium?.copyWith(
            color: t.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );

    final tarjetas = [
      for (final (i, o) in opciones.indexed)
        _TarjetaOpcion(
          destino: destino,
          opcion: o,
          recomendada: i == 0 && o.certeza != Certeza.porConfirmar,
        ),
    ];

    final mapa = destino.posicion == null
        ? null
        : Container(
            height: amplio ? 360 : 200,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Tokens.radioTarjeta),
              border: Border.all(color: t.colorScheme.outlineVariant),
            ),
            clipBehavior: Clip.antiAlias,
            child: _MapaViaje(destino: destino, opciones: opciones),
          );

    final aviso = Text(
      'Tarifas y empresas con fuente publicada; los horarios de la app son simulados mientras no haya GPS. '
      'Confirma en la terminal antes de viajar.',
      style: t.textTheme.bodySmall?.copyWith(
        color: t.colorScheme.onSurfaceVariant,
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('¿A dónde vas?')),
      body: amplio
          ? ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: Tokens.anchoContenido,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          flex: 6,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              encabezado,
                              const SizedBox(height: 20),
                              for (final c in tarjetas)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12),
                                  child: c,
                                ),
                              aviso,
                            ],
                          ),
                        ),
                        if (mapa != null) ...[
                          const SizedBox(width: 24),
                          Expanded(flex: 5, child: mapa),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                encabezado,
                const SizedBox(height: 16),
                if (mapa != null) ...[mapa, const SizedBox(height: 16)],
                for (final c in tarjetas)
                  Padding(padding: const EdgeInsets.only(bottom: 12), child: c),
                aviso,
              ],
            ),
    );
  }
}

class _TarjetaOpcion extends ConsumerStatefulWidget {
  const _TarjetaOpcion({
    required this.destino,
    required this.opcion,
    required this.recomendada,
  });

  final Destino destino;
  final OpcionViaje opcion;
  final bool recomendada;

  @override
  ConsumerState<_TarjetaOpcion> createState() => _TarjetaOpcionState();
}

class _TarjetaOpcionState extends ConsumerState<_TarjetaOpcion> {
  /// La recomendada muestra los pasos; las demás los pliegan para no repetir lo mismo.
  late bool _pasos = widget.recomendada;

  Destino get destino => widget.destino;
  OpcionViaje get opcion => widget.opcion;
  bool get recomendada => widget.recomendada;

  @override
  Widget build(BuildContext context) {
    final datos = ref.watch(datosProvider);
    final t = Theme.of(context);
    final gris = t.textTheme.bodySmall?.copyWith(
      color: t.colorScheme.onSurfaceVariant,
    );
    final empresa = datos.red.empresa(opcion.empresaId);
    final terminal = datos.red.terminal(opcion.terminalId);
    final como = datos.guia.comoLlegar[opcion.terminalId];
    final ruta = ViajePage.rutaDeApp(datos, destino, opcion);
    final ahora = ref.watch(relojProvider);

    Viaje? siguiente;
    if (ruta != null) {
      final gps = ref.watch(fuenteGpsProvider);
      for (final v in [
        ...gps.viajesDelDia(ruta.id, ahora),
        ...gps.viajesDelDia(ruta.id, ahora.add(const Duration(days: 1))),
      ]) {
        if (v.salidaProgramada.isAfter(ahora)) {
          siguiente = v;
          break;
        }
      }
    }
    final enVivo = ruta != null && rutasEnVivo(ref).contains(ruta.id);

    final dondeSube = terminal == null
        ? 'Terminal por confirmar'
        : terminal.tipo == TipoTerminal.urbana
        ? 'Parada de camión urbano'
        : terminal.nombre;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Tokens.radioTarjeta),
        side: BorderSide(
          color: recomendada ? Tokens.rojo : t.colorScheme.outlineVariant,
          width: recomendada ? 1.5 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: SizedBox(
                    width: 84,
                    child: ImagenEmpresa(
                      empresa: empresa,
                      alto: 48,
                      conLeyenda: false,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        empresa?.nombre ?? 'Empresa por confirmar',
                        style: t.textTheme.titleMedium,
                      ),
                      Text(
                        'Camión ${opcion.servicio.replaceAll('foraneo', 'foráneo')}',
                        style: gris,
                      ),
                    ],
                  ),
                ),
                if (recomendada)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Tokens.rojo,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      'RECOMENDADA',
                      style: t.textTheme.labelSmall?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  )
                else if (opcion.certeza != Certeza.confirmado)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: t.colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      opcion.certeza == Certeza.equipo
                          ? 'Dato local'
                          : 'Información pendiente',
                      style: t.textTheme.labelMedium?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 20,
              runSpacing: 8,
              children: [
                _Dato('Pasaje', opcion.tarifa ?? 'por confirmar'),
                _Dato(
                  'Tiempo',
                  opcion.duracionMin == null
                      ? 'por confirmar'
                      : '${opcion.duracionEstimada ? '≈ ' : ''}${formatoEspera(Duration(minutes: opcion.duracionMin!))}',
                ),
                if (siguiente != null)
                  _Dato(
                    enVivo ? 'Próxima salida' : 'Próxima salida (simulada)',
                    hhmm(siguiente.salidaProgramada),
                  ),
                if (opcion.frecuencia != null)
                  _Dato('Frecuencia', opcion.frecuencia!),
              ],
            ),
            const SizedBox(height: 14),
            const Divider(),
            const SizedBox(height: 12),
            if (!_pasos)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: InkWell(
                  onTap: () => setState(() => _pasos = true),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Ver cómo llegar · sale de ${terminal?.apodos.firstOrNull ?? dondeSube}',
                          style: t.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const Icon(Icons.expand_more_rounded, size: 20),
                      ],
                    ),
                  ),
                ),
              ),
            if (_pasos) ...[
              _Paso(
                n: 1,
                titulo: terminal?.tipo == TipoTerminal.urbana
                    ? 'Ve a una parada del camión urbano'
                    : 'Ve a $dondeSube',
                detalle: [
                  if (terminal != null && terminal.tipo != TipoTerminal.urbana)
                    terminal.direccion,
                  if (como != null) como.texto,
                ].join('\n'),
              ),
              _Paso(
                n: 2,
                titulo:
                    'Toma el camión ${empresa == null ? '' : 'de ${empresa.nombre} '}a ${destino.nombre}',
                // Notas largas (metodología de la fuente) van en "Detalles y fuentes".
                detalle: (opcion.nota?.length ?? 0) <= 90
                    ? (opcion.nota ?? '')
                    : '',
              ),
              _Paso(
                n: 3,
                titulo: 'Bájate en ${destino.nombre}',
                detalle: destino.municipio == destino.nombre
                    ? ''
                    : destino.municipio,
                ultimo: true,
              ),
            ],
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (ruta != null)
                  FilledButton.icon(
                    onPressed: () => context.go('/mapa/ruta/${ruta.id}'),
                    icon: Icon(
                      enVivo ? Icons.sensors_rounded : Icons.route_rounded,
                      size: 18,
                    ),
                    label: Text(
                      enVivo ? 'Ver camiones en vivo' : 'Ver ruta y salidas',
                    ),
                  ),
                if (empresa != null)
                  OutlinedButton(
                    onPressed: () => context.go('/empresas'),
                    child: const Text('Sobre la empresa'),
                  ),
              ],
            ),
            if (opcion.fuentes.isNotEmpty)
              _FuentesOpcion(
                fuentes: opcion.fuentes,
                nota: (opcion.nota?.length ?? 0) > 90 ? opcion.nota : null,
              ),
          ],
        ),
      ),
    );
  }
}

class _Dato extends StatelessWidget {
  const _Dato(this.etiqueta, this.valor);
  final String etiqueta;
  final String valor;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          etiqueta.toUpperCase(),
          style: t.textTheme.labelSmall?.copyWith(
            color: t.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          valor,
          style: t.textTheme.titleSmall?.copyWith(fontFeatures: cifras),
        ),
      ],
    );
  }
}

class _Paso extends StatelessWidget {
  const _Paso({
    required this.n,
    required this.titulo,
    required this.detalle,
    this.ultimo = false,
  });
  final int n;
  final String titulo;
  final String detalle;
  final bool ultimo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: t.colorScheme.onSurface,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$n',
                  style: t.textTheme.labelMedium?.copyWith(
                    color: t.colorScheme.surface,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (!ultimo)
                Expanded(
                  child: Container(
                    width: 2,
                    margin: const EdgeInsets.symmetric(vertical: 2),
                    color: t.colorScheme.outlineVariant,
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 14, top: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(titulo, style: t.textTheme.titleSmall),
                  if (detalle.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      detalle,
                      style: t.textTheme.bodySmall?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _FuentesOpcion extends StatefulWidget {
  const _FuentesOpcion({required this.fuentes, this.nota});
  final List<Fuente> fuentes;
  final String? nota;

  @override
  State<_FuentesOpcion> createState() => _FuentesOpcionState();
}

class _FuentesOpcionState extends State<_FuentesOpcion> {
  bool _abierto = false;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final gris = t.textTheme.bodySmall?.copyWith(
      color: t.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _abierto = !_abierto),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.nota == null
                      ? 'Fuentes (${widget.fuentes.length})'
                      : 'Detalles y fuentes (${widget.fuentes.length})',
                  style: gris?.copyWith(fontWeight: FontWeight.w600),
                ),
                Icon(
                  _abierto
                      ? Icons.expand_less_rounded
                      : Icons.expand_more_rounded,
                  size: 18,
                  color: t.colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
          if (_abierto && widget.nota != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(widget.nota!, style: gris),
            ),
          if (_abierto)
            for (final f in widget.fuentes)
              InkWell(
                onTap: () => abrirEnlace(context, f.url),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Text(
                    '· ${f.titulo}',
                    style: gris?.copyWith(decoration: TextDecoration.underline),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

/// Mapa: terminales de salida, destino y, si la app la tiene, la ruta.
class _MapaViaje extends ConsumerWidget {
  const _MapaViaje({required this.destino, required this.opciones});
  final Destino destino;
  final List<OpcionViaje> opciones;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosProvider);
    final terminales = {
      for (final o in opciones)
        if (datos.red.terminal(o.terminalId) case final x?
            when x.posicion != null)
          x.id: x,
    }.values.toList();
    final rutas = {
      for (final o in opciones) ?ViajePage.rutaDeApp(datos, destino, o),
    }.toList();
    final puntos = [
      destino.posicion!,
      for (final x in terminales) x.posicion!,
      for (final r in rutas) ...r.trazo,
    ];
    return FlutterMap(
      options: MapOptions(
        initialCameraFit: puntos.length < 2
            ? null
            : CameraFit.coordinates(
                coordinates: puntos,
                padding: const EdgeInsets.all(40),
                maxZoom: 15,
              ),
        initialCenter: destino.posicion!,
        initialZoom: 13,
        interactionOptions: const InteractionOptions(
          flags:
              InteractiveFlag.drag |
              InteractiveFlag.pinchZoom |
              InteractiveFlag.scrollWheelZoom,
        ),
      ),
      children: [
        ...capasBase(context),
        PolylineLayer(
          polylines: [for (final r in rutas) trazoRuta(context, r)],
        ),
        capaEtiquetas(context),
        MarkerLayer(
          markers: [
            for (final x in terminales)
              Marker(
                point: x.posicion!,
                width: 40,
                height: 40,
                child: MarcadorCentral(
                  nombre: x.nombre,
                  foranea: x.tipo == TipoTerminal.foranea,
                ),
              ),
            Marker(
              point: destino.posicion!,
              width: 40,
              height: 40,
              alignment: Alignment.topCenter,
              child: const Icon(
                Icons.location_on_rounded,
                size: 40,
                color: Tokens.rojo,
              ),
            ),
          ],
        ),
        atribucionMapa(),
      ],
    );
  }
}
