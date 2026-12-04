// Barra flotante superior, grupo de controles del mapa y leyenda.
part of 'mapa_page.dart';

/// Barra flotante superior: marca (móvil), estado en vivo, reloj de demo y aviso de simulación.
class _BarraEstado extends StatelessWidget {
  const _BarraEstado({
    required this.texto,
    required this.conMarca,
    this.errorPiloto,
  });

  /// Resumen del modo actual, p. ej. "11 en servicio · Los Rojos".
  final String texto;
  final bool conMarca;

  /// Error del servidor del piloto (Traccar), si lo hay.
  final String? errorPiloto;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: esquema.surface,
        borderRadius: BorderRadius.circular(Tokens.radioControl),
        border: Border.all(color: esquema.outlineVariant),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .06), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (conMarca) const Marca(tamano: 24, conTexto: false),
          EnVivo(texto: texto),
          const RelojDemo(),
          const AvisoSimulado(compacto: true),
          if (errorPiloto != null)
            Tooltip(
              message: errorPiloto,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.wifi_off_rounded, size: 16, color: esquema.error),
                const SizedBox(width: 6),
                Text('Piloto sin conexión', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: esquema.error)),
              ]),
            ),
        ],
      ),
    );
  }
}

class _GrupoControles extends StatelessWidget {
  const _GrupoControles({required this.botones});

  final List<(IconData, String, VoidCallback)> botones;

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: esquema.surface,
        borderRadius: BorderRadius.circular(Tokens.radioControl),
        border: Border.all(color: esquema.outlineVariant),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .06), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        for (var i = 0; i < botones.length; i++) ...[
          if (i > 0) SizedBox(width: 44, child: Divider(color: esquema.outlineVariant)),
          IconButton(
            tooltip: botones[i].$2,
            onPressed: botones[i].$3,
            icon: Icon(botones[i].$1, size: 20, color: esquema.onSurface),
          ),
        ],
      ]),
    );
  }
}

/// Leyenda: qué significa cada tipo de camión en el mapa (solo cuando hay rutas en vivo).
class _Leyenda extends StatelessWidget {
  const _Leyenda();

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final esquema = t.colorScheme;
    Widget fila(Widget icono, String titulo, String detalle) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            SizedBox(width: 26, child: Center(child: icono)),
            const SizedBox(width: 8),
            Text.rich(TextSpan(children: [
              TextSpan(text: titulo, style: const TextStyle(fontWeight: FontWeight.w600)),
              TextSpan(text: ' · $detalle', style: TextStyle(color: esquema.onSurfaceVariant)),
            ]), style: t.textTheme.bodySmall),
          ]),
        );
    Widget camion({required bool real}) => Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            color: const Color(0xFF0E7C86),
            shape: BoxShape.circle,
            border: Border.all(color: real ? ColoresEstado.de(context).exito : esquema.surface, width: real ? 3 : 2),
            boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .18), blurRadius: 3, offset: const Offset(0, 1))],
          ),
          child: const Icon(Icons.navigation_rounded, size: 9, color: Colors.white),
        );
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 14, 8),
      decoration: BoxDecoration(
        color: esquema.surface,
        borderRadius: BorderRadius.circular(Tokens.radioControl),
        border: Border.all(color: esquema.outlineVariant),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .06), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        fila(Stack(alignment: Alignment.center, children: [const PuntoLatiendo(tamano: 16), camion(real: true)]), 'GPS real', 'aro verde'),
        fila(camion(real: false), 'Demostración', 'ubicación simulada'),
      ]),
    );
  }
}
