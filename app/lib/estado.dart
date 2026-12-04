import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/hora.dart';
import 'data/modelos.dart';
import 'gps/fuente_gps.dart';
import 'gps/gps_traccar.dart';
import 'gps/simulador_gps.dart';

/// Datos del repo y preferencias; se inyectan en main() con overrides ya cargados.
final datosProvider = Provider<DatosBusCol>((ref) => throw UnimplementedError('Se inyecta en main()'));
final preferenciasProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('Se inyecta en main()'));

/// Configuración del piloto con celulares (null = piloto apagado); se inyecta en main().
final configPilotoProvider = Provider<ConfigPiloto?>((ref) => null);

/// Sin piloto: todo simulado. Con piloto: GPS real (Traccar) en sus rutas y simulador en el resto.
final fuenteGpsProvider = Provider<FuenteGps>((ref) {
  final datos = ref.watch(datosProvider);
  final simulador = SimuladorGps(datos.rutas);
  final config = ref.watch(configPilotoProvider);
  if (config == null) return simulador;
  final mixta = FuenteMixta(
    config: config,
    cliente: HttpClienteTraccar(config),
    simulador: simulador,
    rutas: datos.rutas,
    factores: datos.factores,
  )..iniciar();
  ref.onDispose(mixta.detener);
  return mixta;
});

/// Reloj único de la app: mapa, paradas y tablero leen la misma hora (hora de Colima).
/// Permite acelerar el tiempo para demos (×1, ×10, ×60).
class Reloj extends Notifier<DateTime> {
  Timer? _timer;
  DateTime _anclaReal = DateTime.now();
  DateTime _anclaSim = ahoraColima();
  int _velocidad = 1;

  int get velocidad => _velocidad;

  @override
  DateTime build() {
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) => state = _calcular());
    ref.onDispose(() => _timer?.cancel());
    return _anclaSim;
  }

  DateTime _calcular() => _anclaSim.add(DateTime.now().difference(_anclaReal) * _velocidad);

  void cambiarVelocidad(int v) {
    _anclaSim = _calcular();
    _anclaReal = DateTime.now();
    _velocidad = v;
    ref.notifyListeners();
  }

  /// Salta a una hora del día (útil para mostrar la hora pico en una demo).
  void irA(DateTime t) {
    _anclaSim = t;
    _anclaReal = DateTime.now();
    state = t;
  }

  void volverAhora() {
    _velocidad = 1;
    irA(ahoraColima());
  }
}

final relojProvider = NotifierProvider<Reloj, DateTime>(Reloj.new);

/// Paradas favoritas (guardadas en el dispositivo).
class Favoritas extends Notifier<Set<String>> {
  static const _clave = 'paradas_favoritas';

  @override
  Set<String> build() => ref.watch(preferenciasProvider).getStringList(_clave)?.toSet() ?? {};

  void alternar(String paradaId) {
    final nuevo = {...state};
    if (!nuevo.remove(paradaId)) nuevo.add(paradaId);
    state = nuevo;
    ref.read(preferenciasProvider).setStringList(_clave, nuevo.toList());
  }
}

final favoritasProvider = NotifierProvider<Favoritas, Set<String>>(Favoritas.new);

/// Rutas visibles en el mapa (vacío = todas).
final filtroRutasProvider = NotifierProvider<FiltroRutas, Set<String>>(FiltroRutas.new);

class FiltroRutas extends Notifier<Set<String>> {
  @override
  Set<String> build() => {};

  void alternar(String id) {
    final nuevo = {...state};
    if (!nuevo.remove(id)) nuevo.add(id);
    state = nuevo;
  }

  void limpiar() => state = {};

  void fijar(Set<String> ids) => state = ids;
}

/// Tema claro/oscuro/sistema.
final modoTemaProvider = NotifierProvider<ModoTema, ThemeMode>(ModoTema.new);

class ModoTema extends Notifier<ThemeMode> {
  @override
  ThemeMode build() => ThemeMode.values.byName(ref.watch(preferenciasProvider).getString('tema') ?? 'light');

  void cambiar(ThemeMode m) {
    state = m;
    ref.read(preferenciasProvider).setString('tema', m.name);
  }
}
