import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/tema.dart';
import '../../core/widgets.dart';
import '../../data/modelos.dart';
import '../../estado.dart';

/// Directorio de terminales y empresas: quién opera cada ruta, desde dónde y con qué camiones.
class EmpresasPage extends ConsumerWidget {
  const EmpresasPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosProvider);
    final red = datos.red;
    final t = Theme.of(context);
    final amplio = MediaQuery.sizeOf(context).width >= Tokens.anchoAmplio;

    final sinTerminal = red.empresas
        .where((e) => e.terminales.isEmpty)
        .toList();
    final sinSalida = red.operaciones
        .where((o) => o.terminalId == null && o.empresaIds.isEmpty)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Empresas y terminales'),
        actions: [
          if (MediaQuery.sizeOf(context).width >= 520)
            const AvisoSimulado(compacto: true),
          const SizedBox(width: 16),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.all(amplio ? 24 : 16),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: Tokens.anchoContenido,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Quién opera cada ruta',
                    style: t.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Cada empresa tiene sus propios camiones, terminal y destinos. '
                    '"Información pendiente" indica datos que aún no confirma una fuente oficial.'
                    '${red.actualizado.isEmpty ? '' : ' Revisado: ${red.actualizado}.'}',
                    style: t.textTheme.bodySmall?.copyWith(
                      color: t.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  for (final terminal in red.terminales) ...[
                    EtiquetaSeccion(
                      terminal.tipo.etiqueta,
                      padding: const EdgeInsets.fromLTRB(2, 24, 2, 8),
                    ),
                    _TarjetaTerminal(terminal: terminal),
                    const SizedBox(height: 12),
                    _Rejilla(
                      children: [
                        for (final e in red.empresas.where(
                          (e) => e.terminales.contains(terminal.id),
                        ))
                          _TarjetaEmpresa(empresa: e),
                        for (final o in red.operaciones.where(
                          (o) =>
                              o.terminalId == terminal.id &&
                              o.empresaIds.isEmpty,
                        ))
                          _TarjetaSinEmpresa(operacion: o),
                      ],
                    ),
                  ],
                  if (sinTerminal.isNotEmpty) ...[
                    const EtiquetaSeccion(
                      'Otras empresas · terminal por confirmar',
                      padding: EdgeInsets.fromLTRB(2, 24, 2, 8),
                    ),
                    _Rejilla(
                      children: [
                        for (final e in sinTerminal)
                          _TarjetaEmpresa(empresa: e),
                      ],
                    ),
                  ],
                  if (sinSalida.isNotEmpty) ...[
                    const EtiquetaSeccion(
                      'Rutas sin salida confirmada',
                      padding: EdgeInsets.fromLTRB(2, 24, 2, 8),
                    ),
                    _Rejilla(
                      children: [
                        for (final o in sinSalida)
                          _TarjetaSinEmpresa(operacion: o),
                      ],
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

class _Rejilla extends StatelessWidget {
  const _Rejilla({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, c) {
        final columnas = c.maxWidth >= 840 ? 3 : (c.maxWidth >= 520 ? 2 : 1);
        final ancho = (c.maxWidth - 12 * (columnas - 1)) / columnas;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final h in children) SizedBox(width: ancho, child: h),
          ],
        );
      },
    );
  }
}

class _Certeza extends StatelessWidget {
  const _Certeza(this.certeza);
  final Certeza certeza;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final color = switch (certeza) {
      Certeza.confirmado => ColoresEstado.de(context).exito,
      Certeza.equipo => t.colorScheme.onSurface,
      Certeza.porConfirmar => t.colorScheme.onSurfaceVariant,
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        certeza == Certeza.porConfirmar
            ? 'Información pendiente'
            : certeza.etiqueta,
        style: t.textTheme.labelMedium?.copyWith(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _TarjetaTerminal extends StatelessWidget {
  const _TarjetaTerminal({required this.terminal});
  final Terminal terminal;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final gris = t.textTheme.bodySmall?.copyWith(
      color: t.colorScheme.onSurfaceVariant,
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: Tokens.rojo,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                terminal.tipo == TipoTerminal.foranea
                    ? Icons.airport_shuttle_rounded
                    : Icons.directions_bus_filled_rounded,
                color: Tokens.amarillo,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(terminal.nombre, style: t.textTheme.titleMedium),
                      if (terminal.certeza != Certeza.confirmado)
                        _Certeza(terminal.certeza),
                    ],
                  ),
                  if (terminal.apodos.isNotEmpty)
                    Text('También: ${terminal.apodos.join(', ')}', style: gris),
                  const SizedBox(height: 6),
                  Text(terminal.direccion, style: t.textTheme.bodyMedium),
                  if (terminal.telefono != null)
                    Text('Tel. ${terminal.telefono}', style: gris),
                  _Fuentes(fuentes: terminal.fuentes),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TarjetaEmpresa extends ConsumerWidget {
  const _TarjetaEmpresa({required this.empresa});
  final Empresa empresa;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosProvider);
    final ahora = ref.watch(relojProvider);
    final t = Theme.of(context);
    final gris = t.textTheme.bodySmall?.copyWith(
      color: t.colorScheme.onSurfaceVariant,
    );
    final rutas = [
      for (final o in datos.red.operaciones)
        if (o.empresaIds.contains(empresa.id) &&
            datos.rutas.any((r) => r.id == o.rutaId))
          datos.ruta(o.rutaId),
    ];
    final enServicio = rutas.isEmpty
        ? 0
        : ref
              .watch(fuenteGpsProvider)
              .unidadesEn(ahora)
              .where((u) => rutas.any((r) => r.id == u.viaje.rutaId))
              .length;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ImagenEmpresa(empresa: empresa, alto: 110),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        empresa.nombre,
                        style: t.textTheme.titleMedium,
                      ),
                    ),
                    if (empresa.certeza != Certeza.confirmado)
                      _Certeza(empresa.certeza),
                  ],
                ),
                if (empresa.grupo != null || empresa.apodo != null)
                  Text(
                    [
                      empresa.apodo,
                      empresa.grupo,
                    ].whereType<String>().join(' · '),
                    style: gris,
                  ),
                const SizedBox(height: 8),
                Text(empresa.descripcion, style: t.textTheme.bodyMedium),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      'COLORES',
                      style: t.textTheme.labelSmall?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (empresa.colores.isEmpty)
                      Text('sin dato', style: gris)
                    else
                      for (final c in empresa.colores)
                        Container(
                          width: 18,
                          height: 18,
                          margin: const EdgeInsets.only(right: 4),
                          decoration: BoxDecoration(
                            color: Color(c),
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: t.colorScheme.outlineVariant,
                            ),
                          ),
                        ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'DESTINOS',
                  style: t.textTheme.labelSmall?.copyWith(
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final d in empresa.destinos)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: t.colorScheme.outlineVariant,
                          ),
                        ),
                        child: Text(d, style: t.textTheme.labelMedium),
                      ),
                  ],
                ),
                if (rutas.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const Divider(),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      for (final r in rutas)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: InkWell(
                            onTap: () => context.go('/mapa/ruta/${r.id}'),
                            borderRadius: BorderRadius.circular(6),
                            child: InsigniaRuta(r, tamano: 28),
                          ),
                        ),
                      const Spacer(),
                      EnVivo(texto: '$enServicio en servicio'),
                    ],
                  ),
                ],
                if (empresa.telefono != null) ...[
                  const SizedBox(height: 8),
                  Text('Tel. ${empresa.telefono}', style: gris),
                ],
                _Fuentes(fuentes: empresa.fuentes),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Ruta que sale de una terminal pero cuya empresa aún no está identificada.
class _TarjetaSinEmpresa extends ConsumerWidget {
  const _TarjetaSinEmpresa({required this.operacion});
  final Operacion operacion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosProvider);
    if (!datos.rutas.any((r) => r.id == operacion.rutaId)) {
      return const SizedBox.shrink();
    }
    final ruta = datos.ruta(operacion.rutaId);
    final t = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(Tokens.radioTarjeta),
        onTap: () => context.go('/mapa/ruta/${ruta.id}'),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InsigniaRuta(ruta, tamano: 32),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ruta a ${ruta.nombre}',
                      style: t.textTheme.titleSmall,
                    ),
                    Text(
                      'Empresa por identificar',
                      style: t.textTheme.bodySmall?.copyWith(
                        color: t.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (operacion.tarifa != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Tarifa ${operacion.tarifa}',
                        style: t.textTheme.bodyMedium,
                      ),
                    ],
                    if (operacion.nota != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        operacion.nota!,
                        style: t.textTheme.bodySmall?.copyWith(
                          color: t.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Fuentes extends StatefulWidget {
  const _Fuentes({required this.fuentes});
  final List<Fuente> fuentes;

  @override
  State<_Fuentes> createState() => _FuentesState();
}

/// Fuentes plegadas detrás de "Ver fuentes": la verificación existe, pero no estorba.
class _FuentesState extends State<_Fuentes> {
  bool _abierto = false;

  @override
  Widget build(BuildContext context) {
    if (widget.fuentes.isEmpty) return const SizedBox.shrink();
    final t = Theme.of(context);
    final gris = t.textTheme.bodySmall?.copyWith(
      color: t.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _abierto = !_abierto),
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Ver fuentes (${widget.fuentes.length})',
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
          ),
          if (_abierto)
            for (final f in widget.fuentes)
              Tooltip(
                message:
                    '${f.url}\n(toca para abrir · mantén presionado para copiar)',
                child: InkWell(
                  onTap: () => abrirEnlace(context, f.url),
                  onLongPress: () {
                    Clipboard.setData(ClipboardData(text: f.url));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Enlace copiado')),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      '· ${f.titulo}',
                      style: gris?.copyWith(
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}
