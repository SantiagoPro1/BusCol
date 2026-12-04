import 'package:flutter/material.dart';

/// Tokens de diseño de BusCol — "corporativo claro" con paleta rojo, blanco y amarillo:
/// 60 % blanco/gris neutro, 30 % superficies con borde de 1 px, 10 % rojo para marca, acciones
/// y datos clave; amarillo solo como acento (logotipo, serie secundaria, resaltes).
/// Sin sombras decorativas ni degradados. Inter con cifras tabulares.
abstract final class Tokens {
  static const radioControl = 8.0;
  static const radioTarjeta = 8.0;
  static const radioPanel = 12.0;

  static const e4 = 4.0, e8 = 8.0, e12 = 12.0, e16 = 16.0, e20 = 20.0, e24 = 24.0, e32 = 32.0;

  static const respuesta = Duration(milliseconds: 120);
  static const transicion = Duration(milliseconds: 200);
  static const panel = Duration(milliseconds: 280);

  /// Ancho a partir del cual se usa el layout de escritorio (barra lateral + panel).
  static const anchoAmplio = 900.0;

  /// Ancho máximo del contenido de lectura en escritorio.
  static const anchoContenido = 1200.0;

  static const rojo = Color(0xFFC1121F);
  static const rojoOscuro = Color(0xFF8E0D17);
  static const amarillo = Color(0xFFF5B700);
  static const sobreAmarillo = Color(0xFF1F1500);
}

/// Color de cada ruta: tonos sobrios y distinguibles (contraste ≥ 4.5:1 contra blanco).
const coloresRuta = <String, Color>{
  'villa_de_alvarez': Color(0xFF2557B8),
  'comala': Color(0xFF0E7C86),
  'coquimatlan': Color(0xFF3F7A3A),
  'cuauhtemoc': Color(0xFF7A6A12),
  'tecoman': Color(0xFFB0472A),
  'manzanillo': Color(0xFF9B2F62),
  'minatitlan': Color(0xFF6447A6),
  'ixtlahuacan': Color(0xFF4B5563),
  'foranea_guadalajara': Color(0xFF1D3F8F),
  'foranea_manzanillo': Color(0xFF0B6E69),
  'foranea_cd_guzman': Color(0xFF8A4B08),
};

Color colorRuta(String id) => coloresRuta[id] ?? const Color(0xFF4B5563);

/// Colores semánticos que Material no trae: éxito y advertencia.
@immutable
class ColoresEstado extends ThemeExtension<ColoresEstado> {
  const ColoresEstado({required this.exito, required this.advertencia, required this.sobreExito, required this.sobreAdvertencia});

  final Color exito;
  final Color advertencia;
  final Color sobreExito;
  final Color sobreAdvertencia;

  static ColoresEstado de(BuildContext context) => Theme.of(context).extension<ColoresEstado>()!;

  @override
  ColoresEstado copyWith({Color? exito, Color? advertencia, Color? sobreExito, Color? sobreAdvertencia}) =>
      ColoresEstado(
        exito: exito ?? this.exito,
        advertencia: advertencia ?? this.advertencia,
        sobreExito: sobreExito ?? this.sobreExito,
        sobreAdvertencia: sobreAdvertencia ?? this.sobreAdvertencia,
      );

  @override
  ColoresEstado lerp(ColoresEstado? other, double t) => other == null
      ? this
      : ColoresEstado(
          exito: Color.lerp(exito, other.exito, t)!,
          advertencia: Color.lerp(advertencia, other.advertencia, t)!,
          sobreExito: Color.lerp(sobreExito, other.sobreExito, t)!,
          sobreAdvertencia: Color.lerp(sobreAdvertencia, other.sobreAdvertencia, t)!,
        );
}

/// Estilo para cifras (minutos, KPIs): sin saltos al cambiar dígitos.
const cifras = [FontFeature.tabularFigures()];

ThemeData temaBusCol(Brightness brillo) {
  final claro = brillo == Brightness.light;

  // Neutros (escala "slate" ligeramente azulada).
  final fondo = claro ? const Color(0xFFF7F8FA) : const Color(0xFF0B0E13);
  final superficie = claro ? Colors.white : const Color(0xFF12161D);
  final borde = claro ? const Color(0xFFE5E8EC) : const Color(0xFF232A35);
  final texto = claro ? const Color(0xFF0B1220) : const Color(0xFFE8ECF1);
  final textoSec = claro ? const Color(0xFF5B6472) : const Color(0xFF9AA4B2);
  final acento = claro ? Tokens.rojo : const Color(0xFFFF7A7F);
  final sobreAcento = claro ? Colors.white : const Color(0xFF0B0E13);

  final esquema = ColorScheme(
    brightness: brillo,
    primary: acento,
    onPrimary: sobreAcento,
    primaryContainer: claro ? const Color(0xFFFCECEC) : const Color(0xFF3A1416),
    onPrimaryContainer: claro ? Tokens.rojoOscuro : const Color(0xFFFFD9DA),
    // Secundario amarillo: acento y serie de comparación en gráficas (texto oscuro encima).
    secondary: Tokens.amarillo,
    onSecondary: Tokens.sobreAmarillo,
    tertiary: Tokens.amarillo,
    onTertiary: Tokens.sobreAmarillo,
    secondaryContainer: claro ? const Color(0xFFEEF1F5) : const Color(0xFF1C222C),
    onSecondaryContainer: texto,
    error: claro ? const Color(0xFFB42318) : const Color(0xFFF97066),
    onError: Colors.white,
    surface: superficie,
    onSurface: texto,
    onSurfaceVariant: textoSec,
    surfaceContainerLowest: superficie,
    surfaceContainerLow: fondo,
    surfaceContainer: claro ? const Color(0xFFF1F3F6) : const Color(0xFF161B23),
    surfaceContainerHigh: claro ? const Color(0xFFEBEEF2) : const Color(0xFF1B212B),
    surfaceContainerHighest: claro ? const Color(0xFFE4E8ED) : const Color(0xFF212833),
    outline: claro ? const Color(0xFFC4CAD3) : const Color(0xFF3A4250),
    outlineVariant: borde,
    inverseSurface: claro ? const Color(0xFF0B1220) : const Color(0xFFE8ECF1),
    onInverseSurface: claro ? Colors.white : const Color(0xFF0B1220),
    shadow: Colors.black,
    scrim: Colors.black,
  );

  final base = ThemeData(brightness: brillo).textTheme;
  TextStyle? inter(TextStyle? s, {double? size, FontWeight? peso, double? alto, double? espaciado}) => s?.copyWith(
        fontFamily: 'Inter',
        fontSize: size,
        fontWeight: peso,
        height: alto,
        letterSpacing: espaciado,
      );
  final tipografia = base
      .copyWith(
        displaySmall: inter(base.displaySmall, size: 36, peso: FontWeight.w600, alto: 1.1, espaciado: -0.8),
        headlineMedium: inter(base.headlineMedium, size: 28, peso: FontWeight.w600, alto: 1.15, espaciado: -0.5),
        headlineSmall: inter(base.headlineSmall, size: 22, peso: FontWeight.w600, alto: 1.2, espaciado: -0.3),
        titleLarge: inter(base.titleLarge, size: 18, peso: FontWeight.w600, alto: 1.3, espaciado: -0.2),
        titleMedium: inter(base.titleMedium, size: 15, peso: FontWeight.w600, alto: 1.35, espaciado: -0.1),
        titleSmall: inter(base.titleSmall, size: 14, peso: FontWeight.w600, alto: 1.35),
        bodyLarge: inter(base.bodyLarge, size: 15, peso: FontWeight.w400, alto: 1.5),
        bodyMedium: inter(base.bodyMedium, size: 14, peso: FontWeight.w400, alto: 1.45),
        bodySmall: inter(base.bodySmall, size: 12.5, peso: FontWeight.w400, alto: 1.4),
        labelLarge: inter(base.labelLarge, size: 14, peso: FontWeight.w500),
        labelMedium: inter(base.labelMedium, size: 12.5, peso: FontWeight.w500),
        labelSmall: inter(base.labelSmall, size: 11, peso: FontWeight.w600, espaciado: 0.6),
      )
      .apply(bodyColor: texto, displayColor: texto);

  final forma = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tokens.radioControl));
  final bordeLinea = BorderSide(color: borde);
  OutlineInputBorder bordeCampo(Color c, [double w = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(Tokens.radioControl), borderSide: BorderSide(color: c, width: w));

  return ThemeData(
    useMaterial3: true,
    colorScheme: esquema,
    brightness: brillo,
    scaffoldBackgroundColor: fondo,
    canvasColor: superficie,
    textTheme: tipografia,
    fontFamily: 'Inter',
    visualDensity: VisualDensity.standard,
    materialTapTargetSize: MaterialTapTargetSize.padded,
    splashFactory: InkRipple.splashFactory,
    hoverColor: acento.withValues(alpha: .04),
    highlightColor: acento.withValues(alpha: .06),
    extensions: [
      ColoresEstado(
        exito: claro ? const Color(0xFF067647) : const Color(0xFF47CD89),
        advertencia: claro ? const Color(0xFFB54708) : const Color(0xFFFDB022),
        sobreExito: claro ? Colors.white : const Color(0xFF0B0E13),
        sobreAdvertencia: claro ? Colors.white : const Color(0xFF0B0E13),
      ),
    ],
    appBarTheme: AppBarTheme(
      backgroundColor: superficie,
      surfaceTintColor: Colors.transparent,
      foregroundColor: texto,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 20,
      titleTextStyle: tipografia.titleLarge,
      shape: Border(bottom: bordeLinea),
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      margin: EdgeInsets.zero,
      color: superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tokens.radioTarjeta), side: bordeLinea),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: forma,
        textStyle: tipografia.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 44),
        padding: const EdgeInsets.symmetric(horizontal: 16),
        shape: forma,
        foregroundColor: texto,
        side: BorderSide(color: esquema.outline),
        textStyle: tipografia.labelLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(minimumSize: const Size(48, 44), shape: forma, foregroundColor: acento),
    ),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: textoSec, shape: forma)),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        shape: forma,
        side: BorderSide(color: borde),
        selectedBackgroundColor: esquema.primaryContainer,
        selectedForegroundColor: esquema.onPrimaryContainer,
        textStyle: tipografia.labelLarge,
      ),
    ),
    chipTheme: ChipThemeData(
      shape: forma,
      side: BorderSide(color: borde),
      backgroundColor: superficie,
      selectedColor: esquema.primaryContainer,
      checkmarkColor: esquema.onPrimaryContainer,
      labelStyle: tipografia.labelMedium?.copyWith(color: texto),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      showCheckmark: false,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: superficie,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      hintStyle: tipografia.bodyMedium?.copyWith(color: textoSec),
      labelStyle: tipografia.bodyMedium?.copyWith(color: textoSec),
      border: bordeCampo(esquema.outline),
      enabledBorder: bordeCampo(esquema.outline),
      focusedBorder: bordeCampo(acento, 1.5),
      errorBorder: bordeCampo(esquema.error),
      focusedErrorBorder: bordeCampo(esquema.error, 1.5),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: textoSec,
      titleTextStyle: tipografia.titleSmall,
      subtitleTextStyle: tipografia.bodySmall?.copyWith(color: textoSec),
      shape: forma,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: superficie,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: 64,
      indicatorColor: esquema.primaryContainer,
      indicatorShape: forma,
      labelTextStyle: WidgetStateProperty.resolveWith((s) => tipografia.labelMedium?.copyWith(
            color: s.contains(WidgetState.selected) ? acento : textoSec,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
          )),
      iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(size: 22, color: s.contains(WidgetState.selected) ? acento : textoSec)),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: superficie,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(Tokens.radioPanel))),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(superficie),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(8),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(Tokens.radioControl), side: bordeLinea)),
      ),
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: esquema.inverseSurface, borderRadius: BorderRadius.circular(6)),
      textStyle: tipografia.bodySmall?.copyWith(color: esquema.onInverseSurface),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: forma,
      backgroundColor: esquema.inverseSurface,
      contentTextStyle: tipografia.bodyMedium?.copyWith(color: esquema.onInverseSurface),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: acento, linearTrackColor: borde),
    dividerTheme: DividerThemeData(color: borde, space: 1, thickness: 1),
  );
}
