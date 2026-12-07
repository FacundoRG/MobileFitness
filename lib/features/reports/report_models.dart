import '../outdoor/outdoor_models.dart';

// ==================================================
// MOBILEFITNESS INSIGHTS
// MODELOS Y CALCULOS DE INFORMES
// ==================================================

DateTime reportDate(DateTime date) {
  return DateTime(date.year, date.month, date.day);
}

DateTime reportAddDays(DateTime date, int days) {
  return DateTime(
    date.year,
    date.month,
    date.day + days,
  );
}

String reportDateKey(DateTime date) {
  return '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

String reportDateLabel(DateTime date) {
  return '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/'
      '${date.year}';
}

// ==================================================
// PERIODOS DE INFORMES
// ==================================================

class ReportPeriod {
  final DateTime start;
  final DateTime end;

  ReportPeriod({
    required DateTime start,
    required DateTime end,
  }) : start = reportDate(start),
        end = reportDate(end) {
    if (length < 1 || length > 31) {
      throw ArgumentError(
        'Selecciona un periodo de 1 a 31 dias.',
      );
    }
  }

  factory ReportPeriod.lastDays(
      int days, {
        DateTime? today,
      }) {
    final end = reportDate(
      today ?? DateTime.now(),
    );

    return ReportPeriod(
      start: reportAddDays(end, 1 - days),
      end: end,
    );
  }

  int get length {
    final first = DateTime.utc(
      start.year,
      start.month,
      start.day,
    );

    final last = DateTime.utc(
      end.year,
      end.month,
      end.day,
    );

    return last.difference(first).inDays + 1;
  }

  String get label =>
      '${reportDateLabel(start)} - '
          '${reportDateLabel(end)}';

  String get firstKey => reportDateKey(start);

  String get lastKey => reportDateKey(end);

  List<DateTime> get dates => [
    for (var i = 0; i < length; i++)
      reportAddDays(start, i),
  ];

  ReportPeriod get previous {
    return ReportPeriod(
      start: reportAddDays(start, -length),
      end: reportAddDays(start, -1),
    );
  }

  bool containsKey(String day) {
    return day.compareTo(firstKey) >= 0 &&
        day.compareTo(lastKey) <= 0;
  }

  bool containsDate(DateTime date) {
    return containsKey(
      reportDateKey(date),
    );
  }
}

// ==================================================
// TIPOS DE REGISTROS
// ==================================================

enum ReportKind {
  water,
  steps,
  workout,
  sleep,
  nutrition,
  habit,
}

extension ReportKindInfo on ReportKind {
  String get label => switch (this) {
    ReportKind.water => 'Hidratación',
    ReportKind.steps => 'Pasos',
    ReportKind.workout => 'Entrenamiento',
    ReportKind.sleep => 'Descanso',
    ReportKind.nutrition => 'Alimentación',
    ReportKind.habit => 'Hábitos',
  };
}

// ==================================================
// REGISTRO INDIVIDUAL
// ==================================================

class ReportEntry {
  final ReportKind kind;
  final String day;
  final double value;

  ReportEntry({
    required this.kind,
    required this.day,
    required this.value,
  }) {
    final date = DateTime.tryParse(day);

    if (date == null ||
        reportDateKey(date) != day ||
        !value.isFinite ||
        value < 0) {
      throw ArgumentError(
        'Registro de informe incorrecto.',
      );
    }
  }

  factory ReportEntry.fromMap(
      Map<String, dynamic> map,
      ) {
    return ReportEntry(
      kind: ReportKind.values.byName(
        map['kind'] as String,
      ),
      day: map['day'] as String,
      value: (map['value'] as num).toDouble(),
    );
  }
}

// ==================================================
// INFORMACION DE UN DIA
// ==================================================

class ReportDay {
  final DateTime date;

  final List<ReportEntry> entries;

  ReportDay({
    required this.date,
    required Iterable<ReportEntry> entries,
  }) : entries = List.unmodifiable(entries);

  int count(ReportKind kind) {
    return entries.where(
          (entry) => entry.kind == kind,
    ).length;
  }

  double total(ReportKind kind) {
    return entries
        .where((entry) => entry.kind == kind)
        .fold<double>(
      0,
          (sum, entry) => sum + entry.value,
    );
  }

  bool has(ReportKind kind) =>
      count(kind) > 0;
}

// ==================================================
// RESUMEN DE UN PERIODO
// ==================================================

class ReportSummary {
  final ReportPeriod period;

  final List<ReportEntry> entries;

  ReportSummary({
    required this.period,
    required Iterable<ReportEntry> entries,
  }) : entries = List.unmodifiable(
    entries.where(
          (entry) =>
          period.containsKey(entry.day),
    ),
  );

  List<ReportDay> get days {
    final grouped = <String, List<ReportEntry>>{};

    for (final entry in entries) {
      grouped
          .putIfAbsent(entry.day, () => [])
          .add(entry);
    }

    return [
      for (final date in period.dates)
        ReportDay(
          date: date,
          entries:
          grouped[reportDateKey(date)] ??
              const <ReportEntry>[],
        ),
    ];
  }

  int count(ReportKind kind) {
    return entries.where(
          (entry) => entry.kind == kind,
    ).length;
  }

  double total(ReportKind kind) {
    return entries
        .where((entry) => entry.kind == kind)
        .fold<double>(
      0,
          (sum, entry) => sum + entry.value,
    );
  }

  int daysWith(ReportKind kind) {
    return entries
        .where((entry) => entry.kind == kind)
        .map((entry) => entry.day)
        .toSet()
        .length;
  }

  int get recordedDays =>
      entries.map((entry) => entry.day).toSet().length;

  double get waterLiters =>
      total(ReportKind.water) / 1000;

  double get steps =>
      total(ReportKind.steps);

  double get workoutMinutes =>
      total(ReportKind.workout);

  int get nutritionRecords =>
      count(ReportKind.nutrition);

  int get habitRecords =>
      count(ReportKind.habit);

  double? get sleepAverage {
    final registeredDays =
    daysWith(ReportKind.sleep);

    if (registeredDays == 0) {
      return null;
    }

    return total(ReportKind.sleep) /
        registeredDays;
  }
}

// ==================================================
// RESUMEN DE ACTIVIDADES OUTDOOR
// ==================================================

class ReportOutdoorSummary {
  final int sessions;
  final double kilometers;
  final int activeSeconds;

  const ReportOutdoorSummary({
    required this.sessions,
    required this.kilometers,
    required this.activeSeconds,
  });

  factory ReportOutdoorSummary.forPeriod(
      ReportPeriod period,
      Iterable<OutdoorSession> sessions,
      ) {
    final selected = sessions.where(
          (session) => period.containsDate(
        session.startedAt.toLocal(),
      ),
    ).toList();

    return ReportOutdoorSummary(
      sessions: selected.length,

      kilometers: selected.fold<double>(
        0,
            (sum, session) =>
        sum + session.distanceKm,
      ),

      activeSeconds: selected.fold<int>(
        0,
            (sum, session) =>
        sum + session.activeSeconds,
      ),
    );
  }
}

// ==================================================
// RESULTADO COMPLETO
// ==================================================

class ReportResult {
  final ReportPeriod period;

  final List<ReportEntry> entries;

  final bool fromCache;
  final bool pendingWrites;

  final int invalidRecords;

  ReportResult({
    required this.period,
    required Iterable<ReportEntry> entries,
    required this.fromCache,
    required this.pendingWrites,
    this.invalidRecords = 0,
  }) : entries = List.unmodifiable(entries);

  ReportSummary get current => ReportSummary(
    period: period,
    entries: entries,
  );

  ReportSummary get previous => ReportSummary(
    period: period.previous,
    entries: entries,
  );

  String get sourceLabel {
    if (fromCache && pendingWrites) {
      return 'Caché local y cambios pendientes';
    }

    if (pendingWrites) {
      return 'Cambios pendientes de confirmación';
    }

    if (fromCache) {
      return 'Datos disponibles en caché';
    }

    return 'Datos confirmados por Firestore';
  }

  bool get mayBeIncomplete =>
      fromCache ||
          pendingWrites ||
          invalidRecords > 0;
}

// ==================================================
// COMPARACION ENTRE PERIODOS
// ==================================================

double? reportPercentChange(
    double? current,
    double? previous,
    ) {
  if (current == null ||
      previous == null ||
      !current.isFinite ||
      !previous.isFinite ||
      previous <= 0) {
    return null;
  }

  return (current - previous) /
      previous * 100;
}

String reportNumber(
    double? value, {
      int decimals = 1,
    }) {
  if (value == null) {
    return 'Sin datos';
  }

  return value
      .toStringAsFixed(decimals)
      .replaceAll('.', ',');
}