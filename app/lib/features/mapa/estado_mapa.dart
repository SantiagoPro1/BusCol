// Estado del mapa: modo (Los Rojos / Foránea), empresa elegida y texto del buscador.
part of 'mapa_page.dart';

/// Cada modo separa un tipo de servicio: el mapa y el panel muestran solo lo suyo.
enum _Modo {
  losRojos('Los Rojos', 'Suburbano y costa', Icons.directions_bus_filled_outlined),
  foranea('Foránea', 'Larga distancia', Icons.airport_shuttle_outlined);

  const _Modo(this.etiqueta, this.descripcion, this.icono);
  final String etiqueta;
  final String descripcion;
  final IconData icono;
}

class _ModoMapa extends Notifier<_Modo> {
  @override
  _Modo build() => _Modo.losRojos;

  void cambiar(_Modo m) {
    state = m;
    ref.read(_empresaElegidaProvider.notifier).fijar(null);
    ref.read(filtroRutasProvider.notifier).limpiar();
  }
}

final _modoProvider = NotifierProvider<_ModoMapa, _Modo>(_ModoMapa.new);

/// Rutas simuladas que pertenecen a un modo.
List<Ruta> _rutasDelModo(DatosBusCol datos, _Modo modo) => switch (modo) {
      _Modo.foranea => datos.rutas.where((r) => datos.red.operacion(r.id)?.terminalId == 'foranea').toList(),
      _Modo.losRojos => datos.rutas.where((r) => datos.red.operacion(r.id)?.terminalId != 'foranea').toList(),
    };

/// Empresa elegida en el filtro del panel (null = todas).
class _EmpresaElegida extends Notifier<String?> {
  @override
  String? build() => null;
  void fijar(String? id) => state = id;
}

final _empresaElegidaProvider = NotifierProvider<_EmpresaElegida, String?>(_EmpresaElegida.new);
const _sinEmpresa = '_sin_empresa';

/// Texto del buscador "¿A dónde vas?" (compartido entre el panel de escritorio y la hoja móvil).
class _Busqueda extends Notifier<String> {
  @override
  String build() => '';
  void cambiar(String v) => state = v;
}

final _busquedaProvider = NotifierProvider<_Busqueda, String>(_Busqueda.new);
