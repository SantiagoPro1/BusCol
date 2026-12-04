import '../../core/hora.dart';
import '../../data/modelos.dart';

/// Porcentaje con retraso <= [limiteMin]. Sin muestra devuelve null.
/// Los valores negativos (adelantados) también cumplen este umbral.
double? puntualidad(Iterable<double> retrasos, {double limiteMin = 5}) {
  final valores = retrasos.toList();
  if (valores.isEmpty) return null;
  return 100 * valores.where((r) => r <= limiteMin).length / valores.length;
}

/// Percentil con interpolación lineal sobre el índice (n - 1) * p.
/// [p] va de 0 a 1. No modifica la muestra original.
double? percentil(Iterable<double> valores, double p) {
  if (!p.isFinite || p < 0 || p > 1) {
    throw ArgumentError.value(p, 'p', 'Debe estar entre 0 y 1');
  }
  final ordenados = valores.toList()..sort();
  if (ordenados.isEmpty) return null;
  final indice = (ordenados.length - 1) * p;
  final inferior = indice.floor();
  final superior = indice.ceil();
  return ordenados[inferior] +
      (ordenados[superior] - ordenados[inferior]) * (indice - inferior);
}

double? mediana(Iterable<double> valores) => percentil(valores, .5);
double? p90(Iterable<double> valores) => percentil(valores, .9);

/// Media de Oro ponderada por totalViajes; filas sin viajes no aportan peso.
double? retrasoPonderado(Iterable<FactorOro> factores) {
  var viajes = 0;
  var suma = 0.0;
  for (final factor in factores) {
    if (factor.totalViajes <= 0) continue;
    viajes += factor.totalViajes;
    suma += factor.retrasoMedio * factor.totalViajes;
  }
  return viajes == 0 ? null : suma / viajes;
}

class MetricasHoy {
  const MetricasHoy({
    required this.completados,
    required this.puntualidadPorcentaje,
    required this.retrasoMediano,
    required this.retrasoP90,
    required this.incidentes,
    required this.adelantados,
  });

  final int completados;
  final double? puntualidadPorcentaje;
  final double? retrasoMediano;
  final double? retrasoP90;
  final int incidentes;
  final int adelantados;
}

/// Viajes programados hoy y terminados al corte, incluido llegadaReal == ahora.
/// Incidentes cuenta viajes terminados con incidente, no reportes del buzón.
MetricasHoy calcularMetricasHoy(Iterable<Viaje> viajes, DateTime ahora) {
  final hoy = fechaDe(ahora);
  final terminados = viajes
      .where(
        (v) =>
            fechaDe(v.salidaProgramada) == hoy && !v.llegadaReal.isAfter(ahora),
      )
      .toList();
  final retrasos = terminados.map((v) => v.retrasoMin).toList();
  return MetricasHoy(
    completados: terminados.length,
    puntualidadPorcentaje: puntualidad(retrasos),
    retrasoMediano: mediana(retrasos),
    retrasoP90: p90(retrasos),
    incidentes: terminados.where((v) => v.incidente).length,
    adelantados: retrasos.where((r) => r < 0).length,
  );
}
