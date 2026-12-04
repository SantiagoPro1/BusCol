import '../data/modelos.dart';

/// Contrato de cualquier fuente de posiciones de camiones.
///
/// Hoy lo cumple [SimuladorGps]. Cuando la concesionaria dé acceso al GPS real, se escribe
/// `GpsReal implements FuenteGps` y la app no cambia en nada más.
abstract interface class FuenteGps {
  /// true mientras los datos sean sintéticos (la UI muestra el aviso "GPS simulado").
  bool get esSimulado;

  /// Viajes (de ida desde "Los Rojos") de una ruta en una fecha de Colima.
  List<Viaje> viajesDelDia(String rutaId, DateTime fecha);

  /// Camiones circulando en el instante [t], opcionalmente filtrados por ruta.
  List<UnidadEnVivo> unidadesEn(DateTime t, {String? rutaId});

  /// Próximas llegadas a [parada] después de [t], ordenadas por hora.
  List<Llegada> proximasLlegadas(Parada parada, DateTime t, {int maximo = 6, String? rutaId});
}
