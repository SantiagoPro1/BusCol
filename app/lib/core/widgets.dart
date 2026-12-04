import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/modelos.dart';
import '../estado.dart';
import 'tema.dart';

/// Insignia de ruta: clave (M1…F4) sobre el color de la ruta.
class InsigniaRuta extends StatelessWidget {
  const InsigniaRuta(this.ruta, {super.key, this.tamano = 32});

  final Ruta ruta;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Ruta ${ruta.sigla} ${ruta.nombre}',
      excludeSemantics: true,
      child: Container(
        width: tamano,
        height: tamano,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: colorRuta(ruta.id), borderRadius: BorderRadius.circular(tamano * .22)),
        child: Text(
          ruta.sigla,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: tamano * .38,
            height: 1,
            letterSpacing: .2,
          ),
        ),
      ),
    );
  }
}

/// Aviso permanente y discreto del origen de los datos (docs/etica-datos.md §1.3):
/// "Datos simulados" o, con el piloto activo, "Piloto GPS" (real en sus rutas, simulado el resto).
class AvisoSimulado extends ConsumerWidget {
  const AvisoSimulado({super.key, this.compacto = false});

  final bool compacto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final piloto = ref.watch(configPilotoProvider) != null;
    final ambar = piloto ? ColoresEstado.de(context).exito : ColoresEstado.de(context).advertencia;
    final datos = ref.watch(datosProvider);
    final nombres = [
      for (final id in ref.watch(configPilotoProvider)?.rutas ?? const <String>{})
        if (datos.rutas.any((r) => r.id == id)) datos.ruta(id).nombre,
    ].join(', ');
    final texto = piloto
        ? (compacto ? 'GPS real: $nombres · resto demo' : 'GPS real: $nombres · otras rutas: demostración')
        : (compacto ? 'Demostración' : 'Demostración · datos simulados');
    return Semantics(
      label: piloto ? 'Algunas rutas en vivo con GPS real; las demás son simuladas' : 'Datos simulados. Ubicaciones y llegadas de ejemplo',
      excludeSemantics: true,
      child: Tooltip(
        message: piloto
            ? 'Las rutas del piloto usan GPS real de celulares (Traccar).\nLas demás rutas siguen simuladas.'
            : 'Ubicaciones y llegadas de ejemplo.\nLa concesionaria aún no da acceso al GPS real.',
        child: Container(
          constraints: const BoxConstraints(minHeight: 28),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: t.colorScheme.surface,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: t.colorScheme.outlineVariant),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 6, height: 6, decoration: BoxDecoration(color: ambar, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                texto,
                style: t.textTheme.labelMedium?.copyWith(color: t.colorScheme.onSurfaceVariant),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Logotipo: marca cuadrada + "BusCol".
class Marca extends StatelessWidget {
  const Marca({super.key, this.conTexto = true, this.tamano = 28});

  final bool conTexto;
  final double tamano;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: tamano,
        height: tamano,
        decoration: BoxDecoration(color: Tokens.rojo, borderRadius: BorderRadius.circular(tamano * .25)),
        child: Icon(Icons.directions_bus_filled_rounded, size: tamano * .6, color: Tokens.amarillo),
      ),
      if (conTexto) ...[
        const SizedBox(width: 10),
        Text('BusCol', style: t.textTheme.titleMedium?.copyWith(fontSize: 16, fontWeight: FontWeight.w700, letterSpacing: -.3)),
      ],
    ]);
  }
}

/// Encabezado de sección: texto pequeño en mayúsculas y gris.
class EtiquetaSeccion extends StatelessWidget {
  const EtiquetaSeccion(this.texto, {super.key, this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 8), this.accion});

  final String texto;
  final EdgeInsets padding;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Padding(
      padding: padding,
      child: Row(children: [
        Expanded(
          child: Text(texto.toUpperCase(), style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant)),
        ),
        ?accion,
      ]),
    );
  }
}

/// Indicador "En vivo" con punto verde.
class EnVivo extends StatelessWidget {
  const EnVivo({super.key, required this.texto});

  final String texto;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: ColoresEstado.de(context).exito, shape: BoxShape.circle),
      ),
      const SizedBox(width: 8),
      Flexible(child: Text(texto, style: t.textTheme.labelMedium?.copyWith(color: t.colorScheme.onSurfaceVariant))),
    ]);
  }
}

/// Estado vacío con ícono, título y texto de ayuda.
class EstadoVacio extends StatelessWidget {
  const EstadoVacio({super.key, required this.icono, required this.titulo, this.detalle, this.accion});

  final IconData icono;
  final String titulo;
  final String? detalle;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Tokens.e32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Tokens.radioControl),
              border: Border.all(color: t.colorScheme.outlineVariant),
            ),
            child: Icon(icono, size: 22, color: t.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: Tokens.e16),
          Text(titulo, style: t.textTheme.titleSmall, textAlign: TextAlign.center),
          if (detalle != null) ...[
            const SizedBox(height: Tokens.e4),
            Text(detalle!, style: t.textTheme.bodySmall?.copyWith(color: t.colorScheme.onSurfaceVariant), textAlign: TextAlign.center),
          ],
          if (accion != null) ...[const SizedBox(height: Tokens.e16), accion!],
        ]),
      ),
    );
  }
}

/// Rutas que tienen GPS real (celulares del piloto). Vacío = todo simulado.
Set<String> rutasEnVivo(WidgetRef ref) => ref.watch(configPilotoProvider)?.rutas ?? const {};

/// Punto verde que "late": indica ubicación real en este momento.
class PuntoLatiendo extends StatefulWidget {
  const PuntoLatiendo({super.key, this.tamano = 8});
  final double tamano;

  @override
  State<PuntoLatiendo> createState() => _PuntoLatiendoState();
}

class _PuntoLatiendoState extends State<PuntoLatiendo> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final verde = ColoresEstado.de(context).exito;
    final quieto = MediaQuery.disableAnimationsOf(context);
    final t = widget.tamano;
    return SizedBox(
      width: t * 2.4,
      height: t * 2.4,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => Stack(alignment: Alignment.center, children: [
          if (!quieto)
            Container(
              width: t + t * 1.4 * _c.value,
              height: t + t * 1.4 * _c.value,
              decoration: BoxDecoration(shape: BoxShape.circle, color: verde.withValues(alpha: .35 * (1 - _c.value))),
            ),
          Container(width: t, height: t, decoration: BoxDecoration(color: verde, shape: BoxShape.circle)),
        ]),
      ),
    );
  }
}

/// Etiqueta "EN VIVO" (verde, con punto que late) o "SIMULADO" (gris).
class EtiquetaFuente extends StatelessWidget {
  const EtiquetaFuente({super.key, required this.enVivo});
  final bool enVivo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final color = enVivo ? ColoresEstado.de(context).exito : t.colorScheme.onSurfaceVariant;
    return Container(
      padding: EdgeInsets.only(left: enVivo ? 2 : 8, right: 8),
      height: 22,
      decoration: BoxDecoration(color: color.withValues(alpha: .10), borderRadius: BorderRadius.circular(6)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (enVivo) const PuntoLatiendo(tamano: 6),
        Text(enVivo ? 'EN VIVO' : 'SIMULADO',
            style: t.textTheme.labelSmall?.copyWith(color: color, fontWeight: FontWeight.w700, letterSpacing: .6)),
      ]),
    );
  }
}

/// Aviso de una línea que explica de dónde sale la ubicación que se está viendo.
class AvisoOrigen extends StatelessWidget {
  const AvisoOrigen({super.key, required this.enVivo});
  final bool enVivo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final c = ColoresEstado.de(context);
    final color = enVivo ? c.exito : c.advertencia;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .07),
        borderRadius: BorderRadius.circular(Tokens.radioControl),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Row(children: [
        if (enVivo) const PuntoLatiendo() else Icon(Icons.science_outlined, size: 18, color: color),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(children: [
              TextSpan(
                text: enVivo ? 'Ubicación real. ' : 'Ubicación de ejemplo. ',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              TextSpan(
                text: enVivo
                    ? 'Los camiones de esta ruta llevan un celular con GPS y ves dónde van de verdad.'
                    : 'Esta ruta todavía no tiene GPS: los camiones y tiempos son simulados.',
              ),
            ]),
            style: t.textTheme.bodySmall,
          ),
        ),
      ]),
    );
  }
}

/// Abre un enlace en el navegador o la app correspondiente; si no se puede, avisa.
Future<void> abrirEnlace(BuildContext context, String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('No se pudo abrir $url')));
  }
}

/// Imagen de la empresa: su foto (`assets/images/empresas/<id>.jpg`) o, si no hay, una ilustración
/// del camión con sus colores. Nunca se usan fotos con derechos de autor de terceros.
class ImagenEmpresa extends StatelessWidget {
  const ImagenEmpresa({super.key, required this.empresa, this.alto = 120, this.conLeyenda = true});

  final Empresa? empresa;
  final double alto;
  final bool conLeyenda;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final ilustracion = Stack(children: [
      Positioned.fill(child: CustomPaint(painter: _PintorCamion(empresa?.colores ?? const [], t.colorScheme))),
      if (conLeyenda)
        Positioned(
          right: 8,
          bottom: 6,
          child: Text(
            (empresa?.colores.isEmpty ?? true) ? 'Ilustración · colores por confirmar' : 'Ilustración',
            style: t.textTheme.labelSmall?.copyWith(color: t.colorScheme.onSurfaceVariant, letterSpacing: 0),
          ),
        ),
    ]);
    if (empresa == null) return SizedBox(height: alto, child: ilustracion);
    return SizedBox(
      height: alto,
      child: Image.asset(
        empresa!.foto,
        fit: BoxFit.cover,
        width: double.infinity,
        // Sin foto propia: ilustración.
        errorBuilder: (_, _, _) => ilustracion,
        frameBuilder: (context, child, frame, _) => frame == null
            ? child
            : Stack(fit: StackFit.expand, children: [
                child,
                if (conLeyenda)
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(4)),
                      child: Text(empresa!.fotoCredito ?? 'Foto: equipo BusCol',
                          style: t.textTheme.labelSmall?.copyWith(color: Colors.white, letterSpacing: 0)),
                    ),
                  ),
              ]),
      ),
    );
  }
}

/// Camión de pasajeros visto de lado, pintado con los colores de la empresa.
class _PintorCamion extends CustomPainter {
  _PintorCamion(this.colores, this.esquema);
  final List<int> colores;
  final ColorScheme esquema;

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRect(Offset.zero & s, Paint()..color = esquema.surfaceContainerLow);
    final cuerpo = colores.isEmpty ? const Color(0xFFB8BEC7) : Color(colores.first);
    final franja = colores.length > 1 ? Color(colores[1]) : (colores.isEmpty ? const Color(0xFF8A93A1) : Colors.white);
    final w = s.height * 3.1, h = s.height * .62;
    final x0 = (s.width - w) / 2, y0 = s.height * .14;
    final caja = RRect.fromRectAndCorners(Rect.fromLTWH(x0, y0, w, h),
        topLeft: Radius.circular(h * .18), topRight: Radius.circular(h * .35), bottomLeft: Radius.circular(h * .08), bottomRight: Radius.circular(h * .12));
    canvas.drawRRect(caja.shift(const Offset(0, 3)), Paint()..color = Colors.black.withValues(alpha: .10));
    canvas.drawRRect(caja, Paint()..color = cuerpo);
    if (cuerpo.computeLuminance() > .85) {
      canvas.drawRRect(caja, Paint()
        ..color = esquema.outlineVariant
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1);
    }
    // Franja lateral con el segundo color.
    canvas.drawRect(Rect.fromLTWH(x0 + w * .02, y0 + h * .62, w * .96, h * .12), Paint()..color = franja);
    // Ventanas.
    final vidrio = Paint()..color = const Color(0xFF1F2A37);
    canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x0 + w * .05, y0 + h * .14, w * .74, h * .36), Radius.circular(h * .05)), vidrio);
    canvas.drawRRect(
        RRect.fromRectAndCorners(Rect.fromLTWH(x0 + w * .82, y0 + h * .12, w * .155, h * .42), topRight: Radius.circular(h * .28)), vidrio);
    final marco = Paint()..color = cuerpo;
    for (var i = 1; i < 6; i++) {
      canvas.drawRect(Rect.fromLTWH(x0 + w * .05 + w * .74 * i / 6 - 1.5, y0 + h * .14, 3, h * .36), marco);
    }
    // Puerta delantera.
    canvas.drawRect(Rect.fromLTWH(x0 + w * .84, y0 + h * .56, w * .07, h * .40), Paint()..color = Colors.black.withValues(alpha: .18));
    // Llantas.
    for (final cx in [x0 + w * .18, x0 + w * .74]) {
      canvas.drawCircle(Offset(cx, y0 + h), h * .17, Paint()..color = const Color(0xFF1F2328));
      canvas.drawCircle(Offset(cx, y0 + h), h * .08, Paint()..color = const Color(0xFFB8BEC7));
    }
    // Faro.
    canvas.drawCircle(Offset(x0 + w * .985, y0 + h * .80), h * .04, Paint()..color = Tokens.amarillo);
  }

  @override
  bool shouldRepaint(_PintorCamion old) => old.colores != colores || old.esquema != esquema;
}
