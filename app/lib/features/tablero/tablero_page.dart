import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/hora.dart';
import '../../core/tema.dart';
import '../../core/widgets.dart';
import '../../data/modelos.dart';
import '../../estado.dart';
import 'metricas.dart';

TextStyle? _gris(BuildContext context) =>
    Theme.of(context).textTheme.bodySmall
        ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

String _minutos(double? valor) =>
    valor == null ? 'Sin datos' : '${valor.toStringAsFixed(1)} min';

class TableroPage extends ConsumerWidget {
  const TableroPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosProvider);
    // En pantallas angostas el aviso baja al contenido para no apretar el título.
    final angosto = MediaQuery.sizeOf(context).width < 520;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Panel de operación'),
        actions: [
          if (!angosto) const AvisoSimulado(compacto: true),
          const SizedBox(width: Tokens.e16),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(Tokens.e24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: Tokens.anchoContenido,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (angosto) ...[
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: AvisoSimulado(compacto: true),
                    ),
                    const SizedBox(height: Tokens.e16),
                  ],
                  const _Hoy(),
                  const SizedBox(height: Tokens.e24),
                  _Historico(datos: datos),
                  const SizedBox(height: Tokens.e24),
                  _Linaje(datos: datos),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Hoy extends ConsumerWidget {
  const _Hoy();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final datos = ref.watch(datosProvider);
    final fuente = ref.watch(fuenteGpsProvider);
    final ahora = ref.watch(relojProvider);
    final viajes = datos.rutas.expand(
      (r) => fuente.viajesDelDia(r.id, fechaDe(ahora)),
    );
    final metricas = calcularMetricasHoy(viajes, ahora);
    final unidades = fuente
        .unidadesEn(ahora)
        .map((u) => u.viaje.unidad)
        .toSet()
        .length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: Tokens.e16,
          runSpacing: Tokens.e8,
          crossAxisAlignment: WrapCrossAlignment.center,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              'Hoy, ${fechaCorta(ahora)} ${ahora.year}',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            EnVivo(texto: 'Actualizado ${hhmm(ahora)}'),
          ],
        ),
        const SizedBox(height: Tokens.e4),
        Text(
          'Operación de las 8 rutas que salen de la Central "Los Rojos" · hora de Colima',
          style: _gris(context),
        ),
        const SizedBox(height: Tokens.e16),
        _Rejilla(
          children: [
            _Kpi(
              'Unidades en circulación',
              '$unidades',
              unidades == 0
                  ? 'No hay camiones activos en esta simulación'
                  : 'Unidades distintas activas ahora.',
            ),
            _Kpi(
              'Puntualidad',
              metricas.puntualidadPorcentaje == null
                  ? 'Sin datos'
                  : '${metricas.puntualidadPorcentaje!.toStringAsFixed(1)} %',
              'Retraso ≤ 5 min / ${metricas.completados} viajes completados.',
            ),
            _Kpi(
              'Retraso mediano',
              _minutos(metricas.retrasoMediano),
              'El punto medio de los retrasos de hoy.',
            ),
            _Kpi(
              'Viajes completados',
              '${metricas.completados}',
              'Llegada real hasta la hora de corte.',
            ),
            _Kpi(
              'Percentil 90',
              _minutos(metricas.retrasoP90),
              'P90 de retraso, con interpolación lineal.',
            ),
            _Kpi(
              'Incidentes hoy',
              '${metricas.incidentes}',
              'Viajes completados con incidente simulado.',
            ),
          ],
        ),
        const SizedBox(height: Tokens.e12),
        Text(
          style: _gris(context),
          'Muestra: ${metricas.completados} viajes programados hoy y ya terminados. '
          'Retraso = duración real menos duración base. '
          'Adelantados: ${metricas.adelantados} (retraso negativo); también cumplen el umbral de puntualidad. '
          'Los incidentes provienen del GPS simulado, no del buzón.',
        ),
      ],
    );
  }
}

class _Kpi extends StatelessWidget {
  const _Kpi(this.titulo, this.valor, this.detalle);
  final String titulo;
  final String valor;
  final String detalle;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: Card(
      child: Padding(
        padding: const EdgeInsets.all(Tokens.e20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              titulo.toUpperCase(),
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: Tokens.e8),
            Text(
              valor,
              style: Theme.of(context).textTheme.headlineMedium
                  ?.copyWith(fontFeatures: cifras),
            ),
            const SizedBox(height: Tokens.e8),
            Text(detalle, style: _gris(context)),
          ],
        ),
      ),
    ),
  );
}

/// Wrap permite altura libre en cada tarjeta, incluso con texto ampliado.
class _Rejilla extends StatelessWidget {
  const _Rejilla({required this.children, this.columnasMax = 3});
  final List<Widget> children;
  final int columnasMax;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columnas = math.min(
        columnasMax,
        constraints.maxWidth >= 840
            ? 3
            : constraints.maxWidth >= 520
            ? 2
            : 1,
      );
      final ancho =
          (constraints.maxWidth - Tokens.e16 * (columnas - 1)) / columnas;
      return Wrap(
        spacing: Tokens.e16,
        runSpacing: Tokens.e16,
        children: [
          for (final child in children) SizedBox(width: ancho, child: child),
        ],
      );
    },
  );
}

class _Panel extends StatelessWidget {
  const _Panel({required this.titulo, required this.child});
  final String titulo;
  final Widget child;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(Tokens.e20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(titulo, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: Tokens.e12),
          DefaultTextStyle.merge(style: _gris(context), child: child),
        ],
      ),
    ),
  );
}

class _Historico extends StatefulWidget {
  const _Historico({required this.datos});
  final DatosBusCol datos;

  @override
  State<_Historico> createState() => _HistoricoState();
}

class _HistoricoState extends State<_Historico> {
  bool _finSemana = false;

  @override
  Widget build(BuildContext context) {
    final factores = widget.datos.factores
        .where((f) => f.esFinSemana == _finSemana)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Comparativo histórico',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: Tokens.e4),
        Text(
          'Últimos 30 días, por ruta, franja horaria y tipo de día. Fuente: capa Oro de BusCol.',
          style: _gris(context),
        ),
        const SizedBox(height: Tokens.e12),
        Align(
          alignment: Alignment.centerLeft,
          child: LayoutBuilder(
            builder: (context, constraints) => SegmentedButton<bool>(
              direction:
                  constraints.maxWidth <
                      480 * MediaQuery.textScalerOf(context).scale(14) / 14
                  ? Axis.vertical
                  : Axis.horizontal,
              style: SegmentedButton.styleFrom(minimumSize: const Size(48, 48)),
              segments: const [
                ButtonSegment(value: false, label: Text('Entre semana')),
                ButtonSegment(value: true, label: Text('Fin de semana')),
              ],
              selected: {_finSemana},
              onSelectionChanged: (seleccion) =>
                  setState(() => _finSemana = seleccion.single),
            ),
          ),
        ),
        const SizedBox(height: Tokens.e12),
        Text(
          'Hora pico: 07:00–10:00, 13:00–16:00 y 18:00–20:00 (fin de franja excluido). '
          'Valle: el resto del día. Hora de Colima. El filtro se aplica a ambas comparaciones.',
          style: _gris(context),
        ),
        const SizedBox(height: Tokens.e16),
        _Panel(
          titulo: 'Retraso medio por ruta (min)',
          child: _BarrasRutas(datos: widget.datos, factores: factores),
        ),
        const SizedBox(height: Tokens.e16),
        _Rejilla(
          columnasMax: 2,
          children: [
            _Panel(
              titulo: 'Cercanas y foráneas',
              child: _Comparacion(factores: factores),
            ),
            _Panel(
              titulo: 'Cobertura por ruta',
              child: _Cobertura(datos: widget.datos),
            ),
          ],
        ),
      ],
    );
  }
}

class _BarrasRutas extends StatelessWidget {
  const _BarrasRutas({required this.datos, required this.factores});
  final DatosBusCol datos;
  final List<FactorOro> factores;

  @override
  Widget build(BuildContext context) {
    if (factores.isEmpty || datos.rutas.isEmpty) {
      return const EstadoVacio(
        icono: Icons.bar_chart,
        titulo: 'No hay datos para este periodo',
      );
    }
    final esquema = Theme.of(context).colorScheme;
    final filas = [
      // Solo las rutas con histórico en la capa Oro (las corridas foráneas simuladas no tienen).
      for (final ruta in datos.rutas.where((r) => datos.factores.any((f) => f.rutaId == r.id)))
        (
          ruta: ruta,
          pico: retrasoPonderado(
            factores.where((f) => f.rutaId == ruta.id && f.esPico),
          ),
          valle: retrasoPonderado(
            factores.where((f) => f.rutaId == ruta.id && !f.esPico),
          ),
          muestra: factores
              .where((f) => f.rutaId == ruta.id)
              .fold<int>(0, (n, f) => n + f.totalViajes),
        ),
    ];
    final valores = filas.expand((f) => [f.pico, f.valle]).whereType<double>();
    final maximo = valores.fold<double>(0, math.max);
    final minimo = valores.fold<double>(0, math.min);
    final techo = math.max(5.0, (maximo / 5).ceil() * 5.0);
    final piso = (minimo / 5).floor() * 5.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Eje vertical: retraso medio (min). Eje horizontal: ruta. Valores negativos = adelanto.',
        ),
        const SizedBox(height: Tokens.e12),
        Wrap(
          spacing: Tokens.e16,
          runSpacing: Tokens.e8,
          children: [
            _Leyenda(color: esquema.primary, texto: 'Hora pico'),
            _Leyenda(color: esquema.secondary, texto: 'Hora valle'),
          ],
        ),
        const SizedBox(height: Tokens.e16),
        Semantics(
          label: 'Gráfica de retraso medio por ruta. Los valores y muestras están en Ver tabla de retrasos.',
          child: ExcludeSemantics(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: math.max(
                    constraints.maxWidth,
                    filas.length * 72.0 + 48,
                  ),
                  height: 280,
                  child: BarChart(
                    BarChartData(
                      minY: piso,
                      maxY: techo,
                      alignment: BarChartAlignment.spaceAround,
                      borderData: FlBorderData(show: false),
                      gridData: FlGridData(
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: esquema.outlineVariant,
                          strokeWidth: 1,
                        ),
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 44,
                            getTitlesWidget: (value, meta) => SideTitleWidget(
                              meta: meta,
                              child: Text(
                                value.toStringAsFixed(0),
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 40,
                            getTitlesWidget: (value, meta) {
                              final i = value.toInt();
                              if (i < 0 || i >= filas.length) {
                                return const SizedBox.shrink();
                              }
                              return SideTitleWidget(
                                meta: meta,
                                child: Text(filas[i].ruta.sigla),
                              );
                            },
                          ),
                        ),
                      ),
                      barTouchData: BarTouchData(
                        touchTooltipData: BarTouchTooltipData(
                          fitInsideHorizontally: true,
                          fitInsideVertically: true,
                          getTooltipColor: (_) => esquema.inverseSurface,
                          getTooltipItem: (grupo, indice, barra, indiceBarra) {
                            final fila = filas[indice];
                            final pico = indiceBarra == 0;
                            return BarTooltipItem(
                              '${fila.ruta.sigla} · ${fila.ruta.nombre}\n${pico ? 'Pico' : 'Valle'}: ${_minutos(pico ? fila.pico : fila.valle)}',
                              TextStyle(color: esquema.onInverseSurface),
                            );
                          },
                        ),
                      ),
                      barGroups: [
                        for (var i = 0; i < filas.length; i++)
                          BarChartGroupData(
                            x: i,
                            barsSpace: 6,
                            barRods: [
                              BarChartRodData(
                                toY: filas[i].pico ?? 0,
                                color: esquema.primary,
                                width: 14,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(3),
                                ),
                              ),
                              BarChartRodData(
                                toY: filas[i].valle ?? 0,
                                color: esquema.secondary,
                                width: 14,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(3),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : Tokens.transicion,
                  ),
                ),
              ),
            ),
          ),
        ),
        const Text(
          'Desliza para ver todas las rutas. Sin barra puede indicar cero o falta de datos; consulta la tabla.',
        ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Ver tabla de retrasos'),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                columns: const [
                  DataColumn(label: Text('Ruta')),
                  DataColumn(label: Text('Pico (min)'), numeric: true),
                  DataColumn(label: Text('Valle (min)'), numeric: true),
                  DataColumn(label: Text('Viajes'), numeric: true),
                ],
                rows: [
                  for (final fila in filas)
                    DataRow(
                      cells: [
                        DataCell(
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              InsigniaRuta(fila.ruta),
                              const SizedBox(width: Tokens.e8),
                              Text(fila.ruta.nombre),
                            ],
                          ),
                        ),
                        DataCell(Text(_minutos(fila.pico))),
                        DataCell(Text(_minutos(fila.valle))),
                        DataCell(Text('${fila.muestra}')),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Leyenda extends StatelessWidget {
  const _Leyenda({required this.color, required this.texto});
  final Color color;
  final String texto;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      const SizedBox(width: Tokens.e8),
      Flexible(child: Text(texto)),
    ],
  );
}

class _Comparacion extends StatelessWidget {
  const _Comparacion({required this.factores});
  final List<FactorOro> factores;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final fuerte = t.textTheme.titleMedium?.copyWith(fontFeatures: cifras);
    Widget celda(TipoRuta tipo, bool pico) {
      final muestra = factores.where((f) => f.tipo == tipo && f.esPico == pico);
      final viajes = muestra.fold<int>(0, (n, f) => n + f.totalViajes);
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_minutos(retrasoPonderado(muestra)), style: fuerte),
            Text('$viajes viajes', style: _gris(context)),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Retraso medio ponderado por número de viajes.'),
        const SizedBox(height: Tokens.e16),
        Row(
          children: [
            const Expanded(child: SizedBox()),
            for (final franja in ['HORA PICO', 'HORA VALLE'])
              Expanded(
                child: Text(
                  franja,
                  style: t.textTheme.labelSmall?.copyWith(
                    color: t.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
        for (final tipo in TipoRuta.values) ...[
          const Padding(
            padding: EdgeInsets.symmetric(vertical: Tokens.e12),
            child: Divider(),
          ),
          Row(
            children: [
              Expanded(child: Text(tipo.plural, style: t.textTheme.titleSmall)),
              celda(tipo, true),
              celda(tipo, false),
            ],
          ),
        ],
      ],
    );
  }
}

class _Cobertura extends StatelessWidget {
  const _Cobertura({required this.datos});
  final DatosBusCol datos;

  @override
  Widget build(BuildContext context) {
    if (datos.cobertura.isEmpty) {
      return const EstadoVacio(
        icono: Icons.pin_drop_outlined,
        titulo: 'Sin datos de cobertura',
      );
    }
    final densidadMax = datos.cobertura.fold<double>(
      0,
      (m, c) => math.max(m, c.densidadPorKm),
    );
    final paradasMax = datos.cobertura.fold<int>(
      0,
      (m, c) => math.max(m, c.paradasEnCorredor),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Paradas dentro del corredor de 300 m. Cada indicador usa la misma escala en todas las rutas.',
        ),
        const SizedBox(height: Tokens.e8),
        Text(
          'Densidad: 0–${densidadMax.toStringAsFixed(2)} paradas/km. Cantidad: 0–$paradasMax paradas.',
        ),
        for (final cobertura in datos.cobertura)
          Padding(
            padding: const EdgeInsets.only(top: Tokens.e24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final ruta in datos.rutas.where(
                  (r) => r.id == cobertura.rutaId,
                ))
                  Row(
                    children: [
                      InsigniaRuta(ruta),
                      const SizedBox(width: Tokens.e8),
                      Expanded(child: Text(ruta.nombre)),
                    ],
                  ),
                const SizedBox(height: Tokens.e8),
                _BarraCobertura(
                  texto:
                      '${cobertura.densidadPorKm.toStringAsFixed(2)} paradas/km',
                  valor: densidadMax == 0
                      ? 0
                      : cobertura.densidadPorKm / densidadMax,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: Tokens.e12),
                _BarraCobertura(
                  texto:
                      '${cobertura.paradasEnCorredor} paradas en corredor de 300 m',
                  valor: paradasMax == 0
                      ? 0
                      : cobertura.paradasEnCorredor / paradasMax,
                  color: Theme.of(context).colorScheme.secondary,
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _BarraCobertura extends StatelessWidget {
  const _BarraCobertura({
    required this.texto,
    required this.valor,
    required this.color,
  });
  final String texto;
  final double valor;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: texto,
    excludeSemantics: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(texto),
        const SizedBox(height: Tokens.e4),
        LinearProgressIndicator(
          value: valor.clamp(0.0, 1.0),
          minHeight: 6,
          borderRadius: BorderRadius.circular(3),
          color: color,
          backgroundColor: Theme.of(context)
              .colorScheme
              .surfaceContainerHighest,
        ),
      ],
    ),
  );
}

class _Linaje extends StatelessWidget {
  const _Linaje({required this.datos});
  final DatosBusCol datos;

  @override
  Widget build(BuildContext context) {
    final periodos = datos.factores.map((f) => f.periodos).toSet();
    final fuentes = datos.cobertura
        .map((c) => (c.archivoBronce, c.fechaIngesta))
        .toSet();
    final registro = datos.factores.isEmpty ? null : datos.factores.first;
    return _Panel(
      titulo: 'Origen de los datos',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Fuente: capa Oro de BusCol · datos GPS simulados'),
          const SizedBox(height: Tokens.e8),
          Text(
            'Periodo agregado: ${periodos.isEmpty ? 'Sin datos' : periodos.join(' · ')}',
          ),
          for (final fuente in fuentes)
            Padding(
              padding: const EdgeInsets.only(top: Tokens.e8),
              child: Text(
                'Archivo bronce: ${fuente.$1}\nFecha de ingesta (UTC): ${fuente.$2}',
              ),
            ),
          if (fuentes.isEmpty) const Text('Sin datos de ingesta de cobertura.'),
          if (registro != null) ...[
            const SizedBox(height: Tokens.e8),
            Text('Registro: ${registro.idOro}'),
            Tooltip(
              message: registro.hash,
              child: Text(
                'SHA-256: ${registro.hash.substring(0, math.min(16, registro.hash.length))}${registro.hash.length > 16 ? '…' : ''}',
              ),
            ),
          ],
        ],
      ),
    );
  }
}
