import 'package:buscol/core/tema.dart';
import 'package:buscol/data/modelos.dart';
import 'package:buscol/data/repositorio.dart';
import 'package:buscol/estado.dart';
import 'package:buscol/features/tablero/metricas.dart';
import 'package:buscol/features/tablero/tablero_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

FactorOro factor(double retraso, int viajes) => FactorOro(
  rutaId: 'comala',
  tipo: TipoRuta.metropolitana,
  esPico: true,
  esFinSemana: false,
  totalViajes: viajes,
  retrasoMedio: retraso,
  retrasoStd: 0,
  retrasoMax: retraso,
  duracionMedia: 30,
  idOro: 'oro-1',
  hash: 'abc',
  periodos: '2026-11',
);

Viaje viaje({
  required DateTime salida,
  required double retraso,
  bool incidente = false,
}) => Viaje(
  rutaId: 'comala',
  unidad: 'SIM-COM-03',
  salidaProgramada: salida,
  salidaReal: salida,
  llegadaReal: salida.add(Duration(seconds: ((30 + retraso) * 60).round())),
  minutosBase: 30,
  incidente: incidente,
);

void main() {
  for (final ancho in [320.0, 390.0, 1440.0]) {
    testWidgets('tablero y filtro sin desbordamientos a $ancho px', (
      tester,
    ) async {
      tester.view.physicalSize = Size(ancho, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final datos = await tester.runAsync(cargarDatos);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [datosProvider.overrideWithValue(datos!)],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: TextScaler.linear(ancho == 320 ? 1.5 : 1)),
              child: child!,
            ),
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
            home: const TableroPage(),
          ),
        ),
      );
      expect(find.text('Panel de operación'), findsOneWidget);
      await tester.ensureVisible(find.text('Fin de semana'));
      await tester.tap(find.text('Fin de semana'));
      await tester.pumpAndSettle();
      final error = tester.takeException();
      if (error is FlutterError) debugPrint(error.toStringDeep());
      expect(error, isNull);
      await tester.ensureVisible(find.text('Ver tabla de retrasos'));
      await tester.tap(find.text('Ver tabla de retrasos'));
      await tester.pumpAndSettle();
      expect(find.byType(DataTable), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }
  group('Puntualidad', () {
    test('incluye cinco minutos y adelantados; excluye mayores a cinco', () {
      expect(puntualidad([-2, 0, 5, 5.01]), 75);
      expect(puntualidad([0, 5], limiteMin: 0), 50);
    });
    test('sin muestra no inventa un porcentaje', () {
      expect(puntualidad([]), isNull);
    });
  });

  group('Mediana y percentiles', () {
    test('ordena una copia y calcula muestras pares e impares', () {
      final valores = [8.0, 2.0, 6.0, 4.0];
      expect(mediana(valores), 5);
      expect(valores, [8, 2, 6, 4]);
      expect(mediana([9, -1, 3]), 3);
    });
    test('p90 interpola y acepta extremos y muestra unitaria', () {
      expect(p90([0, 10, 20, 30]), closeTo(27, 1e-10));
      expect(p90([7]), 7);
      expect(percentil([8, 2], 0), 2);
      expect(percentil([8, 2], 1), 8);
    });
    test('vacíos y percentiles fuera del dominio', () {
      expect(mediana([]), isNull);
      expect(p90([]), isNull);
      for (final p in [-.1, 1.1, double.nan]) {
        expect(() => percentil([1], p), throwsArgumentError);
      }
    });
  });

  group('Promedios ponderados de Oro', () {
    test('usa totalViajes en vez de promediar promedios', () {
      expect(retrasoPonderado([factor(2, 90), factor(12, 10)]), 3);
    });
    test('omite pesos cero y negativos; sin peso devuelve null', () {
      expect(
        retrasoPonderado([factor(100, 0), factor(100, -1), factor(4, 2)]),
        4,
      );
      expect(retrasoPonderado([factor(9, 0)]), isNull);
      expect(retrasoPonderado([]), isNull);
    });
  });

  group('Corte de hoy', () {
    final ahora = DateTime.utc(2026, 11, 26, 12);
    test('incluye llegada exacta y excluye futuros y otra fecha', () {
      final metricas = calcularMetricasHoy([
        viaje(
          salida: DateTime.utc(2026, 11, 26, 11, 25),
          retraso: 5,
          incidente: true,
        ),
        viaje(salida: DateTime.utc(2026, 11, 26, 10), retraso: -2),
        viaje(
          salida: DateTime.utc(2026, 11, 26, 11, 30),
          retraso: 1,
          incidente: true,
        ),
        viaje(salida: DateTime.utc(2026, 11, 27, 10), retraso: 0),
        viaje(
          salida: DateTime.utc(2026, 11, 25, 10),
          retraso: 0,
          incidente: true,
        ),
      ], ahora);
      expect(metricas.completados, 2);
      expect(metricas.incidentes, 1);
      expect(metricas.adelantados, 1);
      expect(metricas.puntualidadPorcentaje, 100);
      expect(metricas.retrasoMediano, 1.5);
      expect(metricas.retrasoP90, closeTo(4.3, 1e-10));
    });
    test('ningún viaje terminado mantiene porcentajes sin datos', () {
      final metricas = calcularMetricasHoy([
        viaje(salida: ahora, retraso: 0, incidente: true),
      ], ahora);
      expect(metricas.completados, 0);
      expect(metricas.incidentes, 0);
      expect(metricas.puntualidadPorcentaje, isNull);
      expect(metricas.retrasoMediano, isNull);
      expect(metricas.retrasoP90, isNull);
    });
    test('no arrastra viajes del día anterior al cambiar de día', () {
      final metricas = calcularMetricasHoy([
        viaje(salida: DateTime.utc(2026, 11, 25, 23, 30), retraso: 0),
      ], DateTime.utc(2026, 11, 26));
      expect(metricas.completados, 0);
    });
  });
}
