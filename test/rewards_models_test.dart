import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_fitness/features/rewards/rewards_models.dart';

RewardRecord record({
  String day = '2026-12-06',
  String kind = 'water',
  String label = 'Actividad de prueba',
  num value = 1,
}) {
  return RewardRecord(day: day, kind: kind, label: label, value: value);
}

RewardsProgress calculate(List<RewardRecord> records) {
  return RewardsProgress.calculate(records, now: DateTime(2026, 12, 6));
}

void main() {
  test('Sin registros no se concede experiencia', () {
    final progress = calculate([]);

    expect(progress.experience, 0);
    expect(progress.activeDays, 0);
    expect(progress.level, 1);
    expect(progress.gardenStage, 0);
    expect(progress.history, isEmpty);
  });

  test('Los registros repetidos no duplican XP', () {
    final progress = calculate([
      record(value: 250),
      record(value: 500),
      record(value: 750),
      record(value: 1000),
    ]);

    expect(progress.activeDays, 1);
    expect(progress.experience, 15);
    expect(progress.todayExperience, 15);
  });

  test('Varias categorías cuentan una vez por día', () {
    final progress = calculate([
      record(kind: 'water', value: 250),
      record(kind: 'water', value: 500),
      record(kind: 'sleep', value: 7),
      record(kind: 'workout', value: 20),
      record(kind: 'habit'),
      record(kind: 'nutrition'),
      record(kind: 'steps', value: 2000),
    ]);

    expect(progress.categories.length, 6);
    expect(progress.experience, 40);
    expect(progress.activeDays, 1);
  });

  test('No se concede XP por registros médicos o emocionales', () {
    final progress = calculate([
      record(kind: 'health', value: 8),
      record(kind: 'mood', value: 5),
    ]);

    expect(progress.experience, 0);
    expect(progress.activeDays, 0);
  });

  test('Se excluyen fechas inválidas, futuras y antiguas', () {
    final progress = calculate([
      record(day: '2026-11-06'),
      record(day: '2026-11-07'),
      record(day: '2026-12-06'),
      record(day: '2026-12-07'),
      record(day: '2026-11-31'),
      record(day: 'fecha incorrecta'),
    ]);

    expect(progress.startDate, '2026-11-07');
    expect(progress.endDate, '2026-12-06');
    expect(progress.activeDays, 2);
    expect(progress.experience, 30);
  });

  test('Las cantidades inválidas no conceden experiencia', () {
    final progress = calculate([
      record(kind: 'water', value: -100),
      record(kind: 'workout', value: 0),
      record(kind: 'sleep', value: double.nan),
      record(kind: 'habit', label: ''),
      record(kind: 'unknown', value: 50),
    ]);

    expect(progress.experience, 0);
  });

  test('El nivel aumenta cada 100 XP', () {
    final records = <RewardRecord>[];

    for (var day = 1; day <= 5; day++) {
      final date = rewardDateKey(DateTime(2026, 12, day));

      records.add(record(day: date, kind: 'water', value: 250));

      records.add(record(day: date, kind: 'habit'));
    }

    final progress = calculate(records);

    expect(progress.experience, 100);
    expect(progress.level, 2);
    expect(progress.experienceInLevel, 0);
    expect(progress.experienceToNextLevel, 100);
  });

  test('Los logros utilizan la primera fecha de cumplimiento', () {
    final progress = calculate([
      record(day: '2026-12-05'),
      record(day: '2026-12-01'),
      record(day: '2026-12-03'),
      record(day: '2026-12-06'),
    ]);

    final achievement = progress.achievements.firstWhere(
      (item) => item.definition.id == 'three_days',
    );

    expect(achievement.unlocked, isTrue);
    expect(achievement.current, 4);
    expect(achievement.unlockedDate, '2026-12-05');
  });

  test('El jardín desbloquea etapas y estilos', () {
    final records = <RewardRecord>[
      for (var day = 1; day <= 7; day++)
        record(day: rewardDateKey(DateTime(2026, 11, day + 10))),
    ];

    final progress = calculate(records);

    expect(progress.gardenStage, 3);
    expect(progress.gardenTitle, 'Árbol joven');
    expect(progress.nextGardenTarget, 14);

    expect(progress.canUseStyle(GardenStyle.natural), isTrue);

    expect(progress.canUseStyle(GardenStyle.sunset), isTrue);

    expect(progress.canUseStyle(GardenStyle.night), isTrue);
  });

  test('El jardín no exige días consecutivos', () {
    final progress = calculate([
      record(day: '2026-11-10'),
      record(day: '2026-11-20'),
      record(day: '2026-12-06'),
    ]);

    expect(progress.activeDays, 3);
    expect(progress.gardenStage, 2);

    expect(progress.canUseStyle(GardenStyle.sunset), isTrue);

    expect(progress.canUseStyle(GardenStyle.night), isFalse);
  });
}
