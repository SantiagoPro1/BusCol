import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'data/repositorio.dart';
import 'estado.dart';
import 'gps/gps_traccar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final (datos, preferencias, piloto) = await (
    cargarDatos(),
    SharedPreferences.getInstance(),
    rootBundle.loadString('assets/data/piloto.json').then((s) => jsonDecode(s) as Map<String, dynamic>),
  ).wait;
  runApp(ProviderScope(
    overrides: [
      datosProvider.overrideWithValue(datos),
      preferenciasProvider.overrideWithValue(preferencias),
      configPilotoProvider.overrideWithValue(ConfigPiloto.desde(piloto)),
    ],
    child: const BusColApp(),
  ));
}
