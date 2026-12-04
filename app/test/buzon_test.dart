import 'dart:convert';

import 'package:buscol/core/tema.dart';
import 'package:buscol/data/repositorio.dart';
import 'package:buscol/estado.dart';
import 'package:buscol/features/buzon/buzon_page.dart';
import 'package:buscol/features/buzon/reporte.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Reporte reporte(
  String id, {
  CategoriaReporte categoria = CategoriaReporte.retraso,
}) => Reporte(
  id: id,
  fechaHora: DateTime.utc(2026, 11, 26, 13, 45, 12, 123),
  categoria: categoria,
  rutaId: 'comala',
  unidad: 'SIM-COM-03',
  paradaId: 'p-1',
  descripcion: 'La unidad se detuvo junto a la estación. ¿Qué pasó?',
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('formulario precargado, validación y guardado en móvil', (
    tester,
  ) async {
    tester.view.reset();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final datos = await tester.runAsync(cargarDatos);
    SharedPreferences.setMockInitialValues({});
    final preferencias = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          datosProvider.overrideWithValue(datos!),
          preferenciasProvider.overrideWithValue(preferencias),
        ],
        child: MaterialApp(
          theme: ThemeData(
            extensions: const [
              ColoresEstado(
                exito: Colors.green,
                advertencia: Colors.orange,
                sobreExito: Colors.white,
                sobreAdvertencia: Colors.black,
              ),
            ],
          ),
          home: const BuzonPage(rutaId: 'comala', unidad: 'SIM-COM-03'),
        ),
      ),
    );
    expect(find.text('SIM-COM-03'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Otro'));
    await tester.ensureVisible(find.text('Enviar reporte'));
    await tester.tap(find.text('Enviar reporte'));
    await tester.pumpAndSettle();
    expect(
      find.text('Describe lo que pasó para esta categoría.'),
      findsOneWidget,
    );
    final descripcion = find.byWidgetPredicate(
      (w) => w is TextField && w.maxLength == 500,
    );
    await tester.enterText(descripcion, 'La unidad no se detuvo.');
    await tester.ensureVisible(find.text('Enviar reporte'));
    await tester.tap(find.text('Enviar reporte'));
    await tester.pumpAndSettle();
    expect(
      find.text('Reporte de prueba guardado. No se envió a la concesionaria'),
      findsOneWidget,
    );
    final filas = jsonDecode(preferencias.getString('reportes_buzon')!) as List;
    expect(filas, hasLength(1));
    expect(filas.single['categoria'], 'otro');
    expect(filas.single['rutaId'], 'comala');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  group('Reporte JSON', () {
    for (final categoria in CategoriaReporte.values) {
      test('conserva todos los campos de ${categoria.name}', () {
        final original = reporte('r-1', categoria: categoria);
        final copia = Reporte.fromJson(
          jsonDecode(jsonEncode(original.toJson())) as Map<String, dynamic>,
        );
        expect(copia.toJson(), original.toJson());
        expect(copia.fechaHora, original.fechaHora);
        expect(copia.fechaHora.isUtc, isTrue);
        expect(copia.categoria, categoria);
        expect(categoria.etiqueta, isNotEmpty);
      });
    }
    test('admite contexto opcional ausente y descripción vacía', () {
      final original = Reporte(
        id: 'r-2',
        fechaHora: DateTime.utc(2026, 11, 26),
        categoria: CategoriaReporte.unidadLlena,
        descripcion: '',
      );
      final json = original.toJson()
        ..remove('rutaId')
        ..remove('unidad')
        ..remove('paradaId');
      final copia = Reporte.fromJson(json);
      expect(copia.rutaId, isNull);
      expect(copia.unidad, isNull);
      expect(copia.paradaId, isNull);
      expect(copia.descripcion, '');
    });
    test('rechaza categoría desconocida y fecha inválida', () {
      expect(
        () => Reporte.fromJson(
          reporte('r').toJson()..['categoria'] = 'desconocida',
        ),
        throwsArgumentError,
      );
      expect(
        () => Reporte.fromJson(reporte('r').toJson()..['fechaHora'] = 'ayer'),
        throwsFormatException,
      );
    });
  });

  group('Persistencia de reportes', () {
    late SharedPreferences preferencias;
    late ProviderContainer container;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      preferencias = await SharedPreferences.getInstance();
      container = ProviderContainer(
        overrides: [preferenciasProvider.overrideWithValue(preferencias)],
      );
    });
    tearDown(() => container.dispose());

    test('guarda, recupera en otro contenedor y borra', () async {
      final notifier = container.read(reportesProvider.notifier);
      await notifier.agregar(reporte('r-1'));
      expect(container.read(reportesProvider).single.id, 'r-1');
      expect(preferencias.getString('reportes_buzon'), isNotNull);
      final otro = ProviderContainer(
        overrides: [preferenciasProvider.overrideWithValue(preferencias)],
      );
      addTearDown(otro.dispose);
      expect(
        otro.read(reportesProvider).single.toJson(),
        reporte('r-1').toJson(),
      );
      await notifier.borrar('r-1');
      expect(container.read(reportesProvider), isEmpty);
      expect(jsonDecode(preferencias.getString('reportes_buzon')!), isEmpty);
    });
    test('serializa operaciones concurrentes y evita duplicar un id', () async {
      final notifier = container.read(reportesProvider.notifier);
      await Future.wait([
        notifier.agregar(reporte('a')),
        notifier.agregar(reporte('b')),
        notifier.agregar(reporte('b')),
        notifier.borrar('a'),
      ]);
      expect(container.read(reportesProvider).map((r) => r.id), ['b']);
      final filas =
          jsonDecode(preferencias.getString('reportes_buzon')!) as List;
      expect(filas, hasLength(1));
      expect(filas.single['id'], 'b');
    });
    test('rescata filas válidas si hay un registro dañado', () async {
      await preferencias.setString(
        'reportes_buzon',
        jsonEncode([
          {'id': 'roto'},
          reporte('valido').toJson(),
        ]),
      );
      expect(container.read(reportesProvider).single.id, 'valido');
    });
    test('tolera JSON dañado sin fallar al abrir', () async {
      await preferencias.setString('reportes_buzon', '{incompleto');
      expect(container.read(reportesProvider), isEmpty);
    });
  });
}
