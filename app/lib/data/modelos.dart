import 'package:latlong2/latlong.dart';

/// Tipo de ruta. Internamente se conserva "metropolitana" porque así viene en los datos del
/// repo (gps_simulado.py, capa Oro); en pantalla se dice "Cercana": en Colima no hay metro.
enum TipoRuta {
  metropolitana,
  foranea;

  String get etiqueta => this == metropolitana ? 'Cercana' : 'Foránea';
  String get plural => this == metropolitana ? 'Cercanas' : 'Foráneas';
  static TipoRuta desde(String s) => s == 'foranea' ? foranea : metropolitana;
}

class Ruta {
  Ruta({
    required this.id,
    required this.nombre,
    required this.tipo,
    required this.cadaMin,
    required this.primera,
    required this.ultima,
    required this.unidades,
    required this.minutosOsrm,
    required this.metros,
    required this.destino,
    required this.trazo,
  });

  final String id;
  final String nombre;
  final TipoRuta tipo;
  final int cadaMin;

  /// Horas en formato "HH:MM" (hora de Colima).
  final String primera;
  final String ultima;
  final int unidades;
  final double minutosOsrm;
  final double metros;
  final LatLng destino;
  final List<LatLng> trazo;

  double get km => metros / 1000;

  /// Clave corta de la insignia: U urbano, S suburbano, F foráneo (como se dice en Colima).
  String get sigla => switch (id) {
        'villa_de_alvarez' => 'U1',
        'comala' => 'S1',
        'coquimatlan' => 'S2',
        'cuauhtemoc' => 'S3',
        'tecoman' => 'F1',
        'manzanillo' => 'F2',
        'minatitlan' => 'F3',
        'ixtlahuacan' => 'F4',
        'foranea_guadalajara' => 'GDL',
        'foranea_manzanillo' => 'MZO',
        'foranea_cd_guzman' => 'GZM',
        _ => id.substring(0, 2).toUpperCase(),
      };

  factory Ruta.fromJson(Map<String, dynamic> j) => Ruta(
        id: j['id'],
        nombre: j['nombre'],
        tipo: TipoRuta.desde(j['tipo']),
        cadaMin: j['cada_min'],
        primera: j['primera'],
        ultima: j['ultima'],
        unidades: j['unidades'],
        minutosOsrm: (j['minutos_osrm'] as num).toDouble(),
        metros: (j['metros'] as num).toDouble(),
        destino: LatLng((j['destino'][0] as num).toDouble(), (j['destino'][1] as num).toDouble()),
        trazo: [
          for (final p in j['trazo'] as List) LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble()),
        ],
      );
}

/// Una ruta que pasa por una parada, con la fracción (0–1) del trazo donde queda la parada.
class PasoRuta {
  const PasoRuta(this.rutaId, this.avance, this.distanciaM);
  final String rutaId;
  final double avance;
  final int distanciaM;
}

class Parada {
  Parada({
    required this.id,
    required this.osmId,
    required this.nombreOsm,
    required this.posicion,
    required this.refugio,
    required this.banca,
    required this.rutas,
  });

  final String id;
  final String osmId;
  final String nombreOsm;
  final LatLng posicion;
  final bool refugio;
  final bool banca;
  final List<PasoRuta> rutas;

  bool get sinNombre => nombreOsm.trim().isEmpty || nombreOsm == 'Parada s/n';

  factory Parada.fromJson(Map<String, dynamic> j) => Parada(
        id: j['id'],
        osmId: j['osm_id'],
        nombreOsm: j['nombre'],
        posicion: LatLng((j['lat'] as num).toDouble(), (j['lon'] as num).toDouble()),
        refugio: j['refugio'],
        banca: j['banca'],
        rutas: [
          for (final r in j['rutas'] as List)
            PasoRuta(r['ruta'], (r['avance'] as num).toDouble(), (r['dist_m'] as num).toInt()),
        ],
      );
}

/// Un viaje de ida desde "Los Rojos" hasta el destino de la ruta.
class Viaje {
  const Viaje({
    required this.rutaId,
    required this.unidad,
    required this.salidaProgramada,
    required this.salidaReal,
    required this.llegadaReal,
    required this.minutosBase,
    required this.incidente,
  });

  final String rutaId;
  final String unidad;

  /// Todas las horas son "hora de pared" de Colima guardadas como DateTime UTC (ver core/hora.dart).
  final DateTime salidaProgramada;
  final DateTime salidaReal;
  final DateTime llegadaReal;
  final double minutosBase;
  final bool incidente;

  double get minutos => llegadaReal.difference(salidaReal).inSeconds / 60;
  double get retrasoMin => minutos - minutosBase;

  /// Progreso 0–1 en el instante [t], o null si no está en circulación.
  double? progresoEn(DateTime t) {
    if (t.isBefore(salidaReal) || t.isAfter(llegadaReal)) return null;
    return t.difference(salidaReal).inMilliseconds / llegadaReal.difference(salidaReal).inMilliseconds;
  }

  /// Cuándo pasa por la fracción [avance] del trazo.
  DateTime pasoPor(double avance) => salidaReal.add(
      Duration(milliseconds: (llegadaReal.difference(salidaReal).inMilliseconds * avance).round()));

  /// Cuándo debería pasar según el horario sin retrasos.
  DateTime pasoProgramadoPor(double avance) =>
      salidaProgramada.add(Duration(milliseconds: (minutosBase * 60000 * avance).round()));
}

/// Sentido del recorrido respecto a Los Rojos.
enum Sentido { ida, regreso }

/// Un camión circulando en este momento.
class UnidadEnVivo {
  const UnidadEnVivo({
    required this.viaje,
    required this.posicion,
    required this.rumbo,
    required this.progreso,
    this.real = false,
    this.sentido = Sentido.ida,
    this.ultimaSenal,
    this.fueraDeRuta = false,
  });

  final Viaje viaje;
  final LatLng posicion;

  /// Grados desde el norte, sentido horario.
  final double rumbo;
  final double progreso;

  /// true si la posición viene de un GPS real (piloto); false si es simulada.
  final bool real;
  final Sentido sentido;

  /// Hora (de Colima) de la última posición recibida, solo para GPS real.
  final DateTime? ultimaSenal;

  /// El GPS real reporta a más de 300 m del trazo de la ruta.
  final bool fueraDeRuta;
}

enum EstadoLlegada { enCamino, porSalir }

/// Próxima llegada de un camión a una parada.
class Llegada {
  const Llegada({
    required this.viaje,
    required this.ruta,
    required this.hora,
    required this.horaProgramada,
    required this.estado,
  });

  final Viaje viaje;
  final Ruta ruta;
  final DateTime hora;
  final DateTime horaProgramada;
  final EstadoLlegada estado;

  /// Minutos de diferencia contra el horario (positivo = retraso).
  double get retrasoMin => hora.difference(horaProgramada).inSeconds / 60;
}

/// Fila de data/oro/factores_retraso_oro.csv
class FactorOro {
  const FactorOro({
    required this.rutaId,
    required this.tipo,
    required this.esPico,
    required this.esFinSemana,
    required this.totalViajes,
    required this.retrasoMedio,
    required this.retrasoStd,
    required this.retrasoMax,
    required this.duracionMedia,
    required this.idOro,
    required this.hash,
    required this.periodos,
  });

  final String rutaId;
  final TipoRuta tipo;
  final bool esPico;
  final bool esFinSemana;
  final int totalViajes;
  final double retrasoMedio;
  final double retrasoStd;
  final double retrasoMax;
  final double duracionMedia;
  final String idOro;
  final String hash;
  final String periodos;

  factory FactorOro.fromJson(Map<String, dynamic> j) => FactorOro(
        rutaId: j['ruta'],
        tipo: TipoRuta.desde(j['tipo']),
        esPico: j['es_pico'] == 1,
        esFinSemana: j['es_fin_semana'] == 1,
        totalViajes: (j['total_viajes'] as num).toInt(),
        retrasoMedio: (j['retraso_medio_min'] as num).toDouble(),
        retrasoStd: (j['retraso_std_min'] as num).toDouble(),
        retrasoMax: (j['retraso_max_min'] as num).toDouble(),
        duracionMedia: (j['duracion_media_min'] as num).toDouble(),
        idOro: j['id_oro'],
        hash: j['lineage_hash_sha256'],
        periodos: j['lineage_periodos_agregados'],
      );
}

/// Fila de data/oro/cobertura_rutas_paradas.csv
class CoberturaOro {
  const CoberturaOro({
    required this.rutaId,
    required this.tipo,
    required this.distanciaKm,
    required this.duracionBaseMin,
    required this.paradasEnCorredor,
    required this.densidadPorKm,
    required this.archivoBronce,
    required this.fechaIngesta,
  });

  final String rutaId;
  final TipoRuta tipo;
  final double distanciaKm;
  final double duracionBaseMin;
  final int paradasEnCorredor;
  final double densidadPorKm;
  final String archivoBronce;
  final String fechaIngesta;

  factory CoberturaOro.fromJson(Map<String, dynamic> j) => CoberturaOro(
        rutaId: j['ruta'],
        tipo: TipoRuta.desde(j['tipo']),
        distanciaKm: (j['distancia_km'] as num).toDouble(),
        duracionBaseMin: (j['duracion_base_min'] as num).toDouble(),
        paradasEnCorredor: (j['paradas_en_corredor_300m'] as num).toInt(),
        densidadPorKm: (j['densidad_paradas_por_km'] as num).toDouble(),
        archivoBronce: j['lineage_archivo_bronce_paradas'],
        fechaIngesta: j['lineage_fecha_ingesta_bronce_utc'],
      );
}

/// Todo lo que la app carga de assets/data al iniciar.
class DatosBusCol {
  DatosBusCol({
    required this.central,
    required this.nombreCentral,
    required this.rutas,
    required this.paradas,
    required this.factores,
    required this.cobertura,
    Red? red,
    this.guia = Guia.vacia,
    this.urbanas = const [],
    this.fuenteUrbanas,
    this.lugares = const [],
  })  : red = red ?? Red.vacia(),
        _rutasPorId = {for (final r in rutas) r.id: r};

  /// Empresas, terminales y quién opera cada ruta.
  final Red red;

  /// Destinos del buscador "¿A dónde vas?".
  final Guia guia;

  /// Rutas urbanas de un GTFS oficial (tool/importar_gtfs.py); vacío mientras Movilidad no lo comparta.
  final List<RutaUrbana> urbanas;
  final String? fuenteUrbanas;

  /// Lugares importantes y colonias para el planificador "¿Cómo llego?".
  final List<Lugar> lugares;

  final LatLng central;
  final String nombreCentral;
  final List<Ruta> rutas;
  final List<Parada> paradas;
  final List<FactorOro> factores;
  final List<CoberturaOro> cobertura;
  final Map<String, Ruta> _rutasPorId;

  Ruta ruta(String id) => _rutasPorId[id]!;

  /// Solo las paradas por las que pasa al menos una ruta.
  List<Parada> get paradasConServicio => paradas.where((p) => p.rutas.isNotEmpty).toList();

  Parada? parada(String id) {
    for (final p in paradas) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Nombre legible: OSM tiene muchas "Parada s/n"; se nombran por ruta y kilómetro.
  String nombreParada(Parada p) {
    if (!p.sinNombre) return p.nombreOsm;
    if (p.rutas.isEmpty) return 'Parada sin nombre';
    final paso = p.rutas.first;
    final r = ruta(paso.rutaId);
    return 'Parada km ${(r.km * paso.avance).toStringAsFixed(1)} · ${r.nombre}';
  }
}

/// Qué tan respaldado está un dato de la red (empresas, terminales, asignaciones).
enum Certeza {
  confirmado,

  /// Lo afirma el equipo por conocimiento local; falta una fuente publicada.
  equipo,
  porConfirmar;

  static Certeza desde(String? s) => switch (s) {
        'confirmado' => confirmado,
        'equipo' => equipo,
        _ => porConfirmar,
      };
  String get etiqueta => switch (this) {
        confirmado => 'Confirmado',
        equipo => 'Dato local',
        porConfirmar => 'Por confirmar',
      };
}

class Fuente {
  const Fuente(this.titulo, this.url);
  final String titulo;
  final String url;

  factory Fuente.fromJson(Map<String, dynamic> j) => Fuente(j['titulo'], j['url']);
}

List<Fuente> _fuentes(dynamic l) => [for (final f in (l as List? ?? const [])) Fuente.fromJson(f)];

enum TipoTerminal {
  suburbana,
  foranea,
  urbana,
  propia;

  static TipoTerminal desde(String s) => switch (s) {
        'suburbana' => suburbana,
        'foranea' => foranea,
        'urbana' => urbana,
        _ => propia,
      };
  String get etiqueta => switch (this) {
        suburbana => 'Central suburbana',
        foranea => 'Central foránea',
        urbana => 'Camiones urbanos',
        propia => 'Terminal por confirmar',
      };
}

/// Terminal o central camionera.
class Terminal {
  const Terminal({
    required this.id,
    required this.nombre,
    required this.apodos,
    required this.direccion,
    required this.posicion,
    required this.tipo,
    required this.telefono,
    required this.certeza,
    required this.fuentes,
  });

  final String id;
  final String nombre;
  final List<String> apodos;
  final String direccion;
  final LatLng? posicion;
  final TipoTerminal tipo;
  final String? telefono;
  final Certeza certeza;
  final List<Fuente> fuentes;

  factory Terminal.fromJson(Map<String, dynamic> j) => Terminal(
        id: j['id'],
        nombre: j['nombre'],
        apodos: [for (final a in (j['apodos'] as List? ?? const [])) a as String],
        direccion: j['direccion'] ?? '',
        posicion: j['lat'] == null ? null : LatLng((j['lat'] as num).toDouble(), (j['lon'] as num).toDouble()),
        tipo: TipoTerminal.desde(j['tipo']),
        telefono: j['telefono'],
        certeza: Certeza.desde(j['certeza']),
        fuentes: _fuentes(j['fuentes']),
      );
}

/// Empresa de autobuses (cada una con sus camiones, colores, terminales y destinos).
class Empresa {
  const Empresa({
    required this.id,
    required this.nombre,
    required this.apodo,
    required this.grupo,
    required this.descripcion,
    required this.colores,
    required this.terminales,
    required this.destinos,
    required this.telefono,
    required this.certeza,
    required this.fuentes,
    this.fotoCredito,
  });

  /// Foto propia en `assets/images/empresas/<id>.jpg` (si no existe, se dibuja una ilustración).
  String get foto => 'assets/images/empresas/$id.jpg';
  final String? fotoCredito;

  final String id;
  final String nombre;
  final String? apodo;

  final String? grupo;
  final String descripcion;

  /// Colores de las unidades (hex), si se conocen.
  final List<int> colores;
  final List<String> terminales;
  final List<String> destinos;
  final String? telefono;
  final Certeza certeza;
  final List<Fuente> fuentes;

  factory Empresa.fromJson(Map<String, dynamic> j) => Empresa(
        id: j['id'],
        nombre: j['nombre'],
        apodo: j['apodo'],
        grupo: j['grupo'],
        descripcion: j['descripcion'] ?? '',
        colores: [for (final c in (j['colores'] as List? ?? const [])) int.parse((c as String).replaceFirst('#', 'FF'), radix: 16)],
        terminales: [for (final t in (j['terminales'] as List? ?? const [])) t as String],
        destinos: [for (final d in (j['destinos'] as List? ?? const [])) d as String],
        telefono: j['telefono'],
        certeza: Certeza.desde(j['certeza']),
        fuentes: _fuentes(j['fuentes']),
        fotoCredito: j['foto_credito'],
      );
}

/// Quién opera una ruta de la app (puede ser más de una empresa) y desde dónde sale.
class Operacion {
  const Operacion({
    required this.rutaId,
    required this.empresaIds,
    required this.terminalId,
    required this.servicio,
    this.tarifa,
    this.nota,
    required this.certeza,
    String? destinoId,
  }) : destinoId = destinoId ?? rutaId;

  final String rutaId;

  /// Destino del buscador al que lleva esta ruta (p. ej. foranea_guadalajara → guadalajara).
  final String destinoId;
  final List<String> empresaIds;
  final String? terminalId;

  /// "urbano", "suburbano" o "foráneo", como se dice en Colima.
  final String servicio;
  final String? tarifa;
  final String? nota;
  final Certeza certeza;

  String? get empresaId => empresaIds.firstOrNull;

  factory Operacion.fromJson(Map<String, dynamic> j) => Operacion(
        rutaId: j['ruta'],
        empresaIds: [for (final e in (j['empresas'] as List? ?? const [])) e as String],
        terminalId: j['terminal'],
        servicio: j['servicio'] ?? 'suburbano',
        tarifa: j['tarifa'],
        nota: j['nota'],
        certeza: Certeza.desde(j['certeza']),
        destinoId: j['destino'],
      );
}

/// Red de transporte: empresas, terminales y quién opera cada ruta (assets/data/red.json).
class Red {
  Red({required this.terminales, required this.empresas, required this.operaciones, required this.actualizado});

  final List<Terminal> terminales;
  final List<Empresa> empresas;
  final List<Operacion> operaciones;
  final String actualizado;

  static Red vacia() => Red(terminales: const [], empresas: const [], operaciones: const [], actualizado: '');

  factory Red.fromJson(Map<String, dynamic> j) => Red(
        terminales: [for (final t in j['terminales'] as List) Terminal.fromJson(t)],
        empresas: [for (final e in j['empresas'] as List) Empresa.fromJson(e)],
        operaciones: [for (final o in j['operaciones'] as List) Operacion.fromJson(o)],
        actualizado: j['actualizado'] ?? '',
      );

  Terminal? terminal(String? id) => terminales.where((t) => t.id == id).firstOrNull;
  Empresa? empresa(String? id) => empresas.where((e) => e.id == id).firstOrNull;
  Operacion? operacion(String rutaId) => operaciones.where((o) => o.rutaId == rutaId).firstOrNull;
}

/// Una forma de llegar a un destino: qué empresa, desde qué terminal, cuánto cuesta.
class OpcionViaje {
  const OpcionViaje({
    required this.empresaId,
    required this.terminalId,
    required this.servicio,
    this.tarifa,
    this.duracionMin,
    this.duracionEstimada = true,
    this.frecuencia,
    this.nota,
    required this.certeza,
    required this.fuentes,
  });

  final String? empresaId;
  final String? terminalId;
  final String servicio;
  final String? tarifa;
  final int? duracionMin;
  final bool duracionEstimada;
  final String? frecuencia;
  final String? nota;
  final Certeza certeza;
  final List<Fuente> fuentes;

  factory OpcionViaje.fromJson(Map<String, dynamic> j) => OpcionViaje(
        empresaId: j['empresa'],
        terminalId: j['terminal'],
        servicio: j['servicio'] ?? 'foráneo',
        tarifa: j['tarifa'],
        duracionMin: (j['duracion_min'] as num?)?.toInt(),
        duracionEstimada: j['duracion_estimada'] ?? true,
        frecuencia: j['frecuencia'],
        nota: j['nota'],
        certeza: Certeza.desde(j['certeza']),
        fuentes: _fuentes(j['fuentes']),
      );
}

/// Destino del buscador "¿A dónde vas?".
class Destino {
  const Destino({required this.id, required this.nombre, required this.municipio, required this.alias, required this.posicion, required this.opciones});

  final String id;
  final String nombre;
  final String municipio;
  final List<String> alias;
  final LatLng? posicion;
  final List<OpcionViaje> opciones;

  factory Destino.fromJson(Map<String, dynamic> j) => Destino(
        id: j['id'],
        nombre: j['nombre'],
        municipio: j['municipio'] ?? '',
        alias: [for (final a in (j['alias'] as List? ?? const [])) a as String],
        posicion: j['lat'] == null ? null : LatLng((j['lat'] as num).toDouble(), (j['lon'] as num).toDouble()),
        opciones: [for (final o in (j['opciones'] as List? ?? const [])) OpcionViaje.fromJson(o)],
      );
}

/// Cómo llegar a una terminal desde el centro de Colima.
class ComoLlegar {
  const ComoLlegar({required this.texto, required this.certeza, required this.fuentes});
  final String texto;
  final Certeza certeza;
  final List<Fuente> fuentes;

  factory ComoLlegar.fromJson(Map<String, dynamic> j) =>
      ComoLlegar(texto: j['texto'], certeza: Certeza.desde(j['certeza']), fuentes: _fuentes(j['fuentes']));
}

/// Catálogo del buscador (assets/data/destinos.json).
class Guia {
  const Guia({required this.destinos, required this.comoLlegar});
  final List<Destino> destinos;
  final Map<String, ComoLlegar> comoLlegar;

  static const vacia = Guia(destinos: [], comoLlegar: {});

  factory Guia.fromJson(Map<String, dynamic> j) => Guia(
        destinos: [for (final d in j['destinos'] as List) Destino.fromJson(d)],
        comoLlegar: {
          for (final e in (j['como_llegar'] as Map<String, dynamic>? ?? const {}).entries) e.key: ComoLlegar.fromJson(e.value),
        },
      );

  Destino? destino(String id) => destinos.where((d) => d.id == id).firstOrNull;

  static String normalizar(String s) => s
      .toLowerCase()
      .replaceAll(RegExp('[áä]'), 'a')
      .replaceAll(RegExp('[éë]'), 'e')
      .replaceAll(RegExp('[íï]'), 'i')
      .replaceAll(RegExp('[óö]'), 'o')
      .replaceAll(RegExp('[úü]'), 'u')
      .replaceAll('ñ', 'n')
      .trim();

  /// Busca por nombre, alias o municipio, sin acentos; primero los que empiezan con el texto.
  List<Destino> buscar(String texto) {
    final q = normalizar(texto);
    if (q.isEmpty) return const [];
    int puntaje(Destino d) {
      final campos = [d.nombre, ...d.alias].map(normalizar);
      if (campos.any((c) => c.startsWith(q))) return 0;
      if (campos.any((c) => c.split(' ').any((p) => p.startsWith(q)))) return 1;
      if (campos.any((c) => c.contains(q)) || normalizar(d.municipio).contains(q)) return 2;
      return 9;
    }

    final r = [for (final d in destinos) (d, puntaje(d))].where((e) => e.$2 < 9).toList()..sort((a, b) => a.$2.compareTo(b.$2));
    return [for (final e in r) e.$1];
  }
}

/// Ruta urbana importada de un GTFS oficial (app/tool/importar_gtfs.py). Solo informativa:
/// trazo y paradas, sin seguimiento en vivo.
class RutaUrbana {
  const RutaUrbana({required this.id, required this.nombre, required this.descripcion, required this.color, required this.cadaMin, required this.trazo, required this.paradas});

  final String id;
  final String nombre;
  final String descripcion;
  final int? color;
  final int? cadaMin;
  final List<LatLng> trazo;
  final List<({String nombre, LatLng punto})> paradas;

  factory RutaUrbana.fromJson(Map<String, dynamic> j) => RutaUrbana(
        id: j['id'],
        nombre: j['nombre'],
        descripcion: j['descripcion'] ?? '',
        color: j['color'] == null ? null : int.parse((j['color'] as String).replaceFirst('#', 'FF'), radix: 16),
        cadaMin: (j['cada_min'] as num?)?.toInt(),
        trazo: [for (final p in j['trazo'] as List) LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble())],
        paradas: [
          for (final p in j['paradas'] as List? ?? const [])
            (nombre: p['nombre'] as String, punto: LatLng((p['lat'] as num).toDouble(), (p['lon'] as num).toDouble())),
        ],
      );
}

/// Lugar importante del catálogo (assets/data/lugares.json, de OpenStreetMap).
class Lugar {
  Lugar({required this.nombre, required this.alias, required this.categoria, required this.municipio, required this.punto})
      : _claves = [nombre, ...alias].map(Guia.normalizar).toList() {
    _palabras = [for (final c in _claves) ...c.split(_separador)];
  }

  static final _separador = RegExp(r'[\s,.;()"-]+');
  late final List<String> _palabras;

  /// Nombre y apodos ya normalizados (sin acentos): se calculan una vez, no en cada búsqueda.
  final List<String> _claves;
  final String nombre;
  final List<String> alias;
  final String categoria;
  final String municipio;
  final LatLng punto;

  factory Lugar.fromJson(Map<String, dynamic> j) => Lugar(
        nombre: j['nombre'],
        alias: [for (final a in (j['alias'] as List? ?? const [])) a as String],
        categoria: j['categoria'] ?? 'lugar',
        municipio: j['municipio'] ?? '',
        punto: LatLng((j['lat'] as num).toDouble(), (j['lon'] as num).toDouble()),
      );

  /// Búsqueda sin acentos por nombre, apodo o municipio; primero lo que empieza con el texto y
  /// los lugares más relevantes (universidades, hospitales, terminales…) antes que las colonias.
  static List<Lugar> buscar(List<Lugar> lugares, String texto, {int maximo = 12}) {
    final q = Guia.normalizar(texto);
    if (q.isEmpty) return const [];
    const peso = {'universidad': 0, 'terminal': 0, 'salud': 1, 'compras': 1, 'gobierno': 1, 'escuela': 2, 'parque': 2, 'cultura': 2, 'localidad': 3, 'colonia': 3};
    int puntaje(Lugar l) {
      final campos = l._claves;
      if (campos.any((c) => c == q)) return 0;
      if (campos.any((c) => c.startsWith(q))) return 1;
      if (l._palabras.any((p) => p.startsWith(q))) return 2;
      if (q.length >= 3 && campos.any((c) => c.contains(q))) return 3;
      return 99;
    }

    final r = [for (final l in lugares) (l, puntaje(l))].where((e) => e.$2 < 99).toList()
      ..sort((a, b) {
        final c = a.$2.compareTo(b.$2);
        if (c != 0) return c;
        final p = (peso[a.$1.categoria] ?? 4).compareTo(peso[b.$1.categoria] ?? 4);
        // Empate: el nombre más corto suele ser el lugar principal ("Universidad de Colima" antes que sus anexos).
        return p != 0 ? p : a.$1.nombre.length.compareTo(b.$1.nombre.length);
      });
    return [for (final e in r.take(maximo)) e.$1];
  }
}
