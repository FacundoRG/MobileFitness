import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_fitness/features/hydration_widget/hydration_widget_models.dart';

void main() {
  final now = DateTime(
    2026, 12, 7, 10,
  );

  HydrationWidgetData createData({
    int total = 1250,
    int? goal = 2000,
  }) {
    return HydrationWidgetData(
      day: '2026-12-07',
      totalMl: total,
      goalMl: goal,
      updatedAt: now,
    );
  }

  // PRUEBA 01

  test('Formatear correctamente la fecha', () {
    expect(
      hydrationWidgetDay(now),
      '2026-12-07',
    );
  });

  // PRUEBA 02

  test('Validar una meta personalizada', () {
    expect(
      hydrationWidgetGoal(2000),
      2000,
    );

    expect(
      hydrationWidgetGoal(2500.0),
      2500,
    );

    expect(
      hydrationWidgetGoal(0),
      isNull,
    );

    expect(
      hydrationWidgetGoal(-100),
      isNull,
    );

    expect(
      hydrationWidgetGoal(double.nan),
      isNull,
    );

    expect(
      hydrationWidgetGoal('2000'),
      isNull,
    );
  });

  // PRUEBA 03

  test('Sumar únicamente registros de agua del día', () {
    final records = <Map<String, dynamic>>[
      {
        'kind': 'water',
        'day': '2026-12-07',
        'value': 250,
      },
      {
        'kind': 'water',
        'day': '2026-12-07',
        'value': 500,
      },
      {
        'kind': 'water',
        'day': '2026-12-06',
        'value': 1000,
      },
      {
        'kind': 'steps',
        'day': '2026-12-07',
        'value': 6000,
      },
    ];

    expect(
      hydrationWidgetTotal(
        records,
        '2026-12-07',
      ),
      750,
    );
  });

  // PRUEBA 04

  test('Ignorar registros incorrectos', () {
    final records = <Map<String, dynamic>>[
      {
        'kind': 'water',
        'day': '2026-12-07',
        'value': -500,
      },
      {
        'kind': 'water',
        'day': '2026-12-07',
        'value': double.nan,
      },
      {
        'kind': 'water',
        'day': '2026-12-07',
        'value': 6000,
      },
      {
        'kind': 'water',
        'day': '2026-12-07',
        'value': 300,
      },
    ];

    expect(
      hydrationWidgetTotal(
        records,
        '2026-12-07',
      ),
      300,
    );
  });

  // PRUEBA 05

  test('Calcular el progreso de hidratación', () {
    final data = createData();

    expect(
      data.percentage,
      63,
    );

    expect(
      data.progress,
      closeTo(0.625, 0.0001),
    );
  });

  // PRUEBA 06

  test('Limitar el indicador visual al 100 por ciento', () {
    final data = createData(
      total: 2500,
      goal: 2000,
    );

    expect(
      data.percentage,
      125,
    );

    expect(
      data.progress,
      1,
    );
  });

  // PRUEBA 07

  test('No inventar una meta inexistente', () {
    final data = createData(
      goal: null,
    );

    expect(data.goalMl, isNull);

    expect(data.percentage, isNull);

    expect(data.progress, 0);
  });

  // PRUEBA 08

  test('Un resumen reciente permanece vigente', () {
    final data = createData();

    expect(
      data.isFresh(
        now.add(
          const Duration(minutes: 30),
        ),
      ),
      isTrue,
    );
  });

  // PRUEBA 09

  test('Ocultar datos antiguos o de otro día', () {
    final data = createData();

    expect(
      data.isFresh(
        now.add(
          const Duration(hours: 3),
        ),
      ),
      isFalse,
    );

    expect(
      data.isFresh(
        DateTime(2026, 12, 8),
      ),
      isFalse,
    );

    expect(
      data.isFresh(
        now.subtract(
          const Duration(minutes: 1),
        ),
      ),
      isFalse,
    );
  });

  // PRUEBA 10

  test('Guardar el resumen sin información de identidad', () {
    final original = createData();

    final decoded = Map<String, dynamic>.from(
      jsonDecode(original.encode()) as Map,
    );

    final restored =
    HydrationWidgetData.fromMap(decoded);

    expect(
      restored.totalMl,
      original.totalMl,
    );

    expect(
      restored.goalMl,
      original.goalMl,
    );

    expect(
      restored.day,
      original.day,
    );

    expect(
      decoded.containsKey('uid'),
      isFalse,
    );

    expect(
      decoded.containsKey('email'),
      isFalse,
    );

    expect(
      decoded.containsKey('name'),
      isFalse,
    );
  });
}