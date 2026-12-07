import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_fitness/features/reports/report_models.dart';
import 'package:mobile_fitness/features/outdoor/outdoor_models.dart';

void main() {
  final today = DateTime(2026, 12, 7);

  final period = ReportPeriod.lastDays(
    7,
    today: today,
  );

  ReportEntry entry(
      ReportKind kind,
      String day,
      double value,
      ) {
    return ReportEntry(
      kind: kind,
      day: day,
      value: value,
    );
  }

  // PRUEBA 01

  test('Calcular los últimos siete días', () {
    expect(period.length, 7);

    expect(
      period.firstKey,
      '2026-12-01',
    );

    expect(
      period.lastKey,
      '2026-12-07',
    );
  });

  // PRUEBA 02

  test('Calcular el período anterior equivalente', () {
    final previous = period.previous;

    expect(previous.length, 7);

    expect(
      previous.firstKey,
      '2026-11-24',
    );

    expect(
      previous.lastKey,
      '2026-11-30',
    );
  });

  // PRUEBA 03

  test('Rechazar períodos superiores a 31 días', () {
    expect(
          () => ReportPeriod.lastDays(
        32,
        today: today,
      ),
      throwsArgumentError,
    );

    expect(
          () => ReportPeriod(
        start: today,
        end: DateTime(2026, 12, 1),
      ),
      throwsArgumentError,
    );
  });

  // PRUEBA 04

  test('Agrupar registros por día', () {
    final summary = ReportSummary(
      period: period,
      entries: [
        entry(
          ReportKind.water,
          '2026-12-01',
          500,
        ),

        entry(
          ReportKind.water,
          '2026-12-01',
          250,
        ),

        entry(
          ReportKind.water,
          '2026-12-02',
          1000,
        ),
      ],
    );

    expect(summary.days.length, 7);

    expect(
      summary.days.first.total(
        ReportKind.water,
      ),
      750,
    );

    expect(summary.recordedDays, 2);
  });

  // PRUEBA 05

  test('Convertir mililitros registrados a litros', () {
    final summary = ReportSummary(
      period: period,
      entries: [
        entry(
          ReportKind.water,
          '2026-12-01',
          1250,
        ),

        entry(
          ReportKind.water,
          '2026-12-02',
          1500,
        ),
      ],
    );

    expect(
      summary.waterLiters,
      closeTo(2.75, 0.0001),
    );
  });

  // PRUEBA 06

  test('Promedio de sueño solo en días registrados', () {
    final summary = ReportSummary(
      period: period,
      entries: [
        entry(
          ReportKind.sleep,
          '2026-12-01',
          7,
        ),

        entry(
          ReportKind.sleep,
          '2026-12-03',
          8,
        ),

        entry(
          ReportKind.sleep,
          '2026-12-05',
          6,
        ),
      ],
    );

    expect(
      summary.sleepAverage,
      7,
    );

    expect(
      summary.daysWith(
        ReportKind.sleep,
      ),
      3,
    );
  });

  // PRUEBA 07

  test('Sin registros de sueño no existe promedio', () {
    final summary = ReportSummary(
      period: period,
      entries: [],
    );

    expect(
      summary.sleepAverage,
      isNull,
    );
  });

  // PRUEBA 08

  test('Separar correctamente ambos períodos', () {
    final result = ReportResult(
      period: period,
      entries: [
        entry(
          ReportKind.steps,
          '2026-12-05',
          6000,
        ),

        entry(
          ReportKind.steps,
          '2026-11-29',
          4000,
        ),
      ],

      fromCache: false,
      pendingWrites: false,
    );

    expect(
      result.current.steps,
      6000,
    );

    expect(
      result.previous.steps,
      4000,
    );

    expect(
      reportPercentChange(
        result.current.steps,
        result.previous.steps,
      ),
      closeTo(50, 0.001),
    );
  });

  // PRUEBA 09

  test('No calcular porcentajes sin base válida', () {
    expect(
      reportPercentChange(
        100,
        0,
      ),
      isNull,
    );

    expect(
      reportPercentChange(
        null,
        100,
      ),
      isNull,
    );

    expect(
      reportPercentChange(
        80,
        100,
      ),
      closeTo(-20, 0.001),
    );
  });

  // PRUEBA 10

  test('Identificar información posiblemente incompleta', () {
    final cached = ReportResult(
      period: period,
      entries: [],
      fromCache: true,
      pendingWrites: false,
    );

    final pending = ReportResult(
      period: period,
      entries: [],
      fromCache: false,
      pendingWrites: true,
    );

    final confirmed = ReportResult(
      period: period,
      entries: [],
      fromCache: false,
      pendingWrites: false,
    );

    expect(cached.mayBeIncomplete, isTrue);
    expect(pending.mayBeIncomplete, isTrue);
    expect(confirmed.mayBeIncomplete, isFalse);
  });

  // PRUEBA 11

  test('Rechazar registros con fechas o valores inválidos', () {
    expect(
          () => entry(
        ReportKind.water,
        '2026-02-30',
        100,
      ),
      throwsArgumentError,
    );

    expect(
          () => entry(
        ReportKind.steps,
        '2026-12-01',
        -100,
      ),
      throwsArgumentError,
    );

    expect(
          () => entry(
        ReportKind.sleep,
        '2026-12-01',
        double.nan,
      ),
      throwsArgumentError,
    );
  });

  // PRUEBA 12

  test('Outdoor se calcula de forma independiente', () {
    final start = DateTime(
      2026, 12, 3, 12,
    );

    final session = OutdoorSession(
      id: 'outdoor_report_test',

      sport: OutdoorSport.walking,

      startedAt: start,

      activeSeconds: 600,

      points: [
        OutdoorPoint(
          latitude: 0,
          longitude: 0,
          accuracy: 5,
          time: start,
        ),

        OutdoorPoint(
          latitude: 0,
          longitude: 0.001,
          accuracy: 5,
          time: start.add(
            const Duration(seconds: 600),
          ),
        ),
      ],
    );

    final summary =
    ReportOutdoorSummary.forPeriod(
      period,
      [session],
    );

    expect(summary.sessions, 1);
    expect(summary.activeSeconds, 600);

    expect(
      summary.kilometers,
      closeTo(0.1112, 0.001),
    );

    final previous =
    ReportOutdoorSummary.forPeriod(
      period.previous,
      [session],
    );

    expect(previous.sessions, 0);
    expect(previous.kilometers, 0);
  });
}