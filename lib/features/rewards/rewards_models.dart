enum RewardCategory { water, workout, nutrition, sleep, habit, steps }

extension RewardCategoryInfo on RewardCategory {
  String get label => switch (this) {
    RewardCategory.water => 'Hidratación',
    RewardCategory.workout => 'Entrenamiento',
    RewardCategory.nutrition => 'Alimentación',
    RewardCategory.sleep => 'Descanso',
    RewardCategory.habit => 'Hábitos',
    RewardCategory.steps => 'Pasos',
  };
}

enum RewardMetric { days, categoryDays, variety, balancedDays, experience }

// ==================================================
// FECHAS
// ==================================================

String rewardDateKey(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');

  return '$year-$month-$day';
}

DateTime? rewardParseDate(String value) {
  final parsed = DateTime.tryParse(value);

  if (parsed == null || rewardDateKey(parsed) != value) {
    return null;
  }

  return DateTime(parsed.year, parsed.month, parsed.day);
}

// ==================================================
// REGISTRO ELEGIBLE
// ==================================================

class RewardRecord {
  final String day;
  final String kind;
  final String label;
  final num value;

  const RewardRecord({
    required this.day,
    required this.kind,
    required this.label,
    required this.value,
  });

  RewardCategory? get category {
    for (final category in RewardCategory.values) {
      if (category.name == kind) {
        return category;
      }
    }

    return null;
  }

  bool get isEligible {
    final selected = category;

    if (selected == null || !value.isFinite || value < 0) {
      return false;
    }

    if (selected == RewardCategory.nutrition ||
        selected == RewardCategory.habit) {
      return label.trim().isNotEmpty;
    }

    return value > 0;
  }
}

// ==================================================
// ACTIVIDAD POR DÍA
// ==================================================

class RewardDay {
  final String date;
  final Set<RewardCategory> categories;

  RewardDay({required this.date, required Set<RewardCategory> categories})
    : categories = Set.unmodifiable(categories);

  int get experience {
    if (categories.isEmpty) return 0;

    return 10 + categories.length * 5;
  }
}

// ==================================================
// DEFINICIÓN DE INSIGNIAS
// ==================================================

class RewardBadgeDefinition {
  final String id;
  final String title;
  final String description;

  final RewardMetric metric;

  final int target;

  final RewardCategory? category;

  const RewardBadgeDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.metric,
    required this.target,
    this.category,
  });
}

class RewardAchievement {
  final RewardBadgeDefinition definition;
  final int current;

  final String? unlockedDate;

  const RewardAchievement({
    required this.definition,
    required this.current,
    required this.unlockedDate,
  });

  bool get unlocked => current >= definition.target;

  double get progress =>
      (current / definition.target).clamp(0.0, 1.0).toDouble();
}

// ==================================================
// CATÁLOGO DE INSIGNIAS
// ==================================================

class RewardCatalog {
  RewardCatalog._();

  static const badges = <RewardBadgeDefinition>[
    RewardBadgeDefinition(
      id: 'first_step',
      title: 'Primer paso',
      description: 'Registra tu primera actividad.',
      metric: RewardMetric.days,
      target: 1,
    ),

    RewardBadgeDefinition(
      id: 'three_days',
      title: 'Pequeños avances',
      description: 'Registra actividades en 3 días distintos.',
      metric: RewardMetric.days,
      target: 3,
    ),

    RewardBadgeDefinition(
      id: 'seven_days',
      title: 'Constancia',
      description: 'Registra actividades en 7 días distintos.',
      metric: RewardMetric.days,
      target: 7,
    ),

    RewardBadgeDefinition(
      id: 'fourteen_days',
      title: 'A tu ritmo',
      description: 'Registra actividades en 14 días distintos.',
      metric: RewardMetric.days,
      target: 14,
    ),

    RewardBadgeDefinition(
      id: 'water',
      title: 'Hidratación',
      description: 'Registra hidratación en 3 días distintos.',
      metric: RewardMetric.categoryDays,
      category: RewardCategory.water,
      target: 3,
    ),

    RewardBadgeDefinition(
      id: 'workout',
      title: 'En movimiento',
      description: 'Registra entrenamientos en 3 días distintos.',
      metric: RewardMetric.categoryDays,
      category: RewardCategory.workout,
      target: 3,
    ),

    RewardBadgeDefinition(
      id: 'nutrition',
      title: 'Buen alimento',
      description: 'Registra comidas en 3 días distintos.',
      metric: RewardMetric.categoryDays,
      category: RewardCategory.nutrition,
      target: 3,
    ),

    RewardBadgeDefinition(
      id: 'sleep',
      title: 'Tiempo de descanso',
      description: 'Registra tu descanso en 3 días distintos.',
      metric: RewardMetric.categoryDays,
      category: RewardCategory.sleep,
      target: 3,
    ),

    RewardBadgeDefinition(
      id: 'habit',
      title: 'Mis hábitos',
      description: 'Registra hábitos en 3 días distintos.',
      metric: RewardMetric.categoryDays,
      category: RewardCategory.habit,
      target: 3,
    ),

    RewardBadgeDefinition(
      id: 'explorer',
      title: 'Explorador',
      description: 'Registra actividades de 4 categorías diferentes.',
      metric: RewardMetric.variety,
      target: 4,
    ),

    RewardBadgeDefinition(
      id: 'balance',
      title: 'Equilibrio',
      description: 'Registra 3 categorías diferentes en 3 días.',
      metric: RewardMetric.balancedDays,
      target: 3,
    ),

    RewardBadgeDefinition(
      id: 'experience',
      title: 'Superación',
      description: 'Consigue 300 XP durante el período.',
      metric: RewardMetric.experience,
      target: 300,
    ),
  ];

  static const challenges = <RewardBadgeDefinition>[
    RewardBadgeDefinition(
      id: 'challenge_days',
      title: 'Una jornada a la vez',
      description: 'Registra actividades en 5 días diferentes.',
      metric: RewardMetric.days,
      target: 5,
    ),

    RewardBadgeDefinition(
      id: 'challenge_variety',
      title: 'Descubre nuevas actividades',
      description: 'Explora 4 categorías de bienestar.',
      metric: RewardMetric.variety,
      target: 4,
    ),

    RewardBadgeDefinition(
      id: 'challenge_rest',
      title: 'Un momento para descansar',
      description: 'Registra tu descanso en 5 días diferentes.',
      metric: RewardMetric.categoryDays,
      category: RewardCategory.sleep,
      target: 5,
    ),

    RewardBadgeDefinition(
      id: 'challenge_experience',
      title: 'Construye tu experiencia',
      description: 'Acumula 500 XP.',
      metric: RewardMetric.experience,
      target: 500,
    ),
  ];
}

// ==================================================
// ESTILOS DEL JARDÍN
// ==================================================

enum GardenStyle { natural, sunset, night }

extension GardenStyleInfo on GardenStyle {
  String get label => switch (this) {
    GardenStyle.natural => 'Bosque natural',
    GardenStyle.sunset => 'Atardecer',
    GardenStyle.night => 'Noche estrellada',
  };

  int get requiredDays => switch (this) {
    GardenStyle.natural => 0,
    GardenStyle.sunset => 3,
    GardenStyle.night => 7,
  };
}

// ==================================================
// PROGRESO GENERAL
// ==================================================

class RewardsProgress {
  final List<RewardDay> days;

  final String startDate;
  final String endDate;

  RewardsProgress._({
    required List<RewardDay> days,
    required this.startDate,
    required this.endDate,
  }) : days = List.unmodifiable(days);

  factory RewardsProgress.calculate(
    Iterable<RewardRecord> records, {
    required DateTime now,
  }) {
    final today = DateTime(now.year, now.month, now.day);

    final start = DateTime(today.year, today.month, today.day - 29);

    final grouped = <String, Set<RewardCategory>>{};

    for (final record in records) {
      if (!record.isEligible) continue;

      final date = rewardParseDate(record.day);

      if (date == null || date.isBefore(start) || date.isAfter(today)) {
        continue;
      }

      final category = record.category!;

      grouped.putIfAbsent(record.day, () => <RewardCategory>{}).add(category);
    }

    final dates = grouped.keys.toList()..sort();

    return RewardsProgress._(
      days: [
        for (final date in dates)
          RewardDay(date: date, categories: grouped[date]!),
      ],
      startDate: rewardDateKey(start),
      endDate: rewardDateKey(today),
    );
  }

  int get activeDays => days.length;

  int get experience =>
      days.fold<int>(0, (total, day) => total + day.experience);

  int get level => 1 + experience ~/ 100;

  int get experienceInLevel => experience % 100;

  int get experienceToNextLevel => 100 - experienceInLevel;

  double get levelProgress => experienceInLevel / 100;

  String get levelTitle {
    if (level >= 12) return 'Guardián del bienestar';
    if (level >= 9) return 'Constructor de hábitos';
    if (level >= 5) return 'En movimiento';
    if (level >= 3) return 'Explorador';

    return 'Primer paso';
  }

  int get todayExperience {
    for (final day in days) {
      if (day.date == endDate) {
        return day.experience;
      }
    }

    return 0;
  }

  Set<RewardCategory> get categories => {
    for (final day in days) ...day.categories,
  };

  int categoryDays(RewardCategory category) {
    return days.where((day) => day.categories.contains(category)).length;
  }

  // ================================================
  // CRECIMIENTO DEL JARDÍN
  // ================================================

  int get gardenStage {
    if (activeDays >= 14) return 4;
    if (activeDays >= 7) return 3;
    if (activeDays >= 3) return 2;
    if (activeDays >= 1) return 1;

    return 0;
  }

  String get gardenTitle => switch (gardenStage) {
    0 => 'Una nueva semilla',
    1 => 'Primer brote',
    2 => 'En crecimiento',
    3 => 'Árbol joven',
    _ => 'Jardín floreciente',
  };

  int? get nextGardenTarget => switch (gardenStage) {
    0 => 1,
    1 => 3,
    2 => 7,
    3 => 14,
    _ => null,
  };

  bool canUseStyle(GardenStyle style) {
    return activeDays >= style.requiredDays;
  }

  // ================================================
  // MEDICIÓN DE LOGROS
  // ================================================

  static int _measure(
    RewardBadgeDefinition definition,
    List<RewardDay> source,
  ) {
    return switch (definition.metric) {
      RewardMetric.days => source.length,

      RewardMetric.categoryDays =>
        source
            .where((day) => day.categories.contains(definition.category))
            .length,

      RewardMetric.variety => {
        for (final day in source) ...day.categories,
      }.length,

      RewardMetric.balancedDays =>
        source.where((day) => day.categories.length >= 3).length,

      RewardMetric.experience => source.fold<int>(
        0,
        (total, day) => total + day.experience,
      ),
    };
  }

  RewardAchievement evaluate(RewardBadgeDefinition definition) {
    final current = _measure(definition, days);

    String? unlockedDate;

    if (current >= definition.target) {
      for (var index = 0; index < days.length; index++) {
        final partial = days.sublist(0, index + 1);

        if (_measure(definition, partial) >= definition.target) {
          unlockedDate = days[index].date;
          break;
        }
      }
    }

    return RewardAchievement(
      definition: definition,
      current: current,
      unlockedDate: unlockedDate,
    );
  }

  List<RewardAchievement> get achievements =>
      RewardCatalog.badges.map(evaluate).toList();

  List<RewardAchievement> get challenges =>
      RewardCatalog.challenges.map(evaluate).toList();

  List<RewardAchievement> get history {
    final unlocked = achievements
        .where((achievement) => achievement.unlocked)
        .toList();

    unlocked.sort(
      (a, b) => (b.unlockedDate ?? '').compareTo(a.unlockedDate ?? ''),
    );

    return unlocked;
  }
}
