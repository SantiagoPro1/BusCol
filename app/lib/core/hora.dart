/// Manejo de hora de Colima (UTC−6 fijo; Colima no tiene horario de verano desde 2022).
///
/// Para no depender de la zona horaria del dispositivo, todas las horas de la app son
/// "hora de pared" de Colima guardadas como `DateTime.utc(...)`: sus campos (hour, minute…)
/// son los que vería alguien en Colima.
library;

const _desfase = Duration(hours: -6);

/// Hora actual de Colima.
DateTime ahoraColima() => DateTime.now().toUtc().add(_desfase);

/// Convierte un instante (p. ej. el fixTime UTC de Traccar) a hora de pared de Colima.
DateTime aColima(DateTime instante) => instante.toUtc().add(_desfase);

DateTime fechaDe(DateTime t) => DateTime.utc(t.year, t.month, t.day);

/// "05:30" en la fecha dada.
DateTime aHora(DateTime fecha, String hhmm) {
  final partes = hhmm.split(':');
  return DateTime.utc(fecha.year, fecha.month, fecha.day, int.parse(partes[0]), int.parse(partes[1]));
}

String hhmm(DateTime t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Hora pico, igual que `es_pico` en extractores/gps_simulado.py.
bool esPico(int hora) => (7 <= hora && hora < 10) || (13 <= hora && hora < 16) || (18 <= hora && hora < 20);

bool esFinDeSemana(DateTime t) => t.weekday >= DateTime.saturday;

/// "Llega en…" legible: "< 1 min", "6 min", "1 h 12 min".
String formatoEspera(Duration d) {
  final min = d.inSeconds / 60;
  if (min < 1) return '< 1 min';
  final m = min.floor();
  if (m < 60) return '$m min';
  return '${m ~/ 60} h ${m % 60} min';
}

/// "+3 min", "−2 min", "a tiempo".
String formatoRetraso(double min) {
  if (min.abs() < 1) return 'a tiempo';
  final m = min.round().abs();
  return min > 0 ? '+$m min' : '−$m min';
}

const diasSemana = ['lunes', 'martes', 'miércoles', 'jueves', 'viernes', 'sábado', 'domingo'];
const meses = ['ene', 'feb', 'mar', 'abr', 'may', 'jun', 'jul', 'ago', 'sep', 'oct', 'nov', 'dic'];

String fechaCorta(DateTime t) => '${diasSemana[t.weekday - 1]} ${t.day} ${meses[t.month - 1]}';
