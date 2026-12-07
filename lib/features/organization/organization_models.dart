// ==================================================
// MOBILEFITNESS 2.0
// MODELOS DE ORGANIZACION Y RUTINAS
// ==================================================

String organizationDateKey(DateTime date) {
  return '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

DateTime organizationDate(DateTime date) {
  return DateTime(
    date.year,
    date.month,
    date.day,
  );
}

DateTime organizationAddDays(
    DateTime date,
    int days,
    ) {
  return DateTime(
    date.year,
    date.month,
    date.day + days,
  );
}

DateTime organizationWeekStart(DateTime date) {
  return organizationAddDays(
    date,
    1 - date.weekday,
  );
}

DateTime organizationParseDate(String value) {
  final date = DateTime.tryParse(value);

  if (date == null ||
      organizationDateKey(date) != value) {
    throw const FormatException(
      'Fecha no válida.',
    );
  }

  return organizationDate(date);
}

String organizationTimeLabel(int minute) {
  final hours = (minute ~/ 60)
      .toString()
      .padLeft(2, '0');

  final minutes = (minute % 60)
      .toString()
      .padLeft(2, '0');

  return '$hours:$minutes';
}

String organizationNewId(
    String prefix,
    Iterable<String> existing,
    ) {
  var number =
      DateTime.now().microsecondsSinceEpoch;

  while (existing.contains('${prefix}_$number')) {
    number++;
  }

  return '${prefix}_$number';
}

// ==================================================
// CATEGORIAS DEL CALENDARIO
// ==================================================

enum EventCategory {
  personal,
  workout,
  nutrition,
  rest,
  study,
  other,
}

extension EventCategoryInfo on EventCategory {
  String get label => switch (this) {
    EventCategory.personal => 'Personal',
    EventCategory.workout => 'Actividad física',
    EventCategory.nutrition => 'Alimentación',
    EventCategory.rest => 'Descanso',
    EventCategory.study => 'Estudios y trabajo',
    EventCategory.other => 'Otros',
  };
}

// ==================================================
// EVENTOS PERSONALES
// ==================================================

class PersonalEvent {
  final String id;
  final String title;
  final DateTime date;
  final int minuteOfDay;
  final EventCategory category;
  final String notes;
  final bool weekly;

  PersonalEvent({
    required this.id,
    required String title,
    required DateTime date,
    required this.minuteOfDay,
    this.category = EventCategory.personal,
    String notes = '',
    this.weekly = false,
  }) : title = title.trim(),
        date = organizationDate(date),
        notes = notes.trim() {
    if (id.trim().isEmpty ||
        this.title.isEmpty ||
        this.title.length > 80 ||
        this.notes.length > 500 ||
        minuteOfDay < 0 ||
        minuteOfDay >= 1440) {
      throw ArgumentError(
        'Los datos del evento no son válidos.',
      );
    }
  }

  String get timeLabel =>
      organizationTimeLabel(minuteOfDay);

  bool occursOn(DateTime target) {
    final first = DateTime.utc(
      date.year,
      date.month,
      date.day,
    );

    final selected = DateTime.utc(
      target.year,
      target.month,
      target.day,
    );

    final difference =
        selected.difference(first).inDays;

    if (difference < 0) {
      return false;
    }

    if (weekly) {
      return difference % 7 == 0;
    }

    return difference == 0;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'date': organizationDateKey(date),
      'minuteOfDay': minuteOfDay,
      'category': category.name,
      'notes': notes,
      'weekly': weekly,
    };
  }

  factory PersonalEvent.fromMap(
      Map<String, dynamic> map,
      ) {
    return PersonalEvent(
      id: map['id'] as String,
      title: map['title'] as String,
      date: organizationParseDate(
        map['date'] as String,
      ),
      minuteOfDay: map['minuteOfDay'] as int,
      category: EventCategory.values.byName(
        map['category'] as String,
      ),
      notes: map['notes'] as String,
      weekly: map['weekly'] as bool,
    );
  }
}

List<PersonalEvent> eventsForDate(
    Iterable<PersonalEvent> events,
    DateTime date,
    ) {
  final result = events
      .where((event) => event.occursOn(date))
      .toList();

  result.sort((a, b) {
    final time = a.minuteOfDay.compareTo(
      b.minuteOfDay,
    );

    if (time != 0) {
      return time;
    }

    return a.title.compareTo(b.title);
  });

  return result;
}

// ==================================================
// EJERCICIOS PERSONALIZADOS
// ==================================================

class RoutineExercise {
  final String name;
  final int sets;
  final int repetitions;
  final int restSeconds;

  RoutineExercise({
    required String name,
    required this.sets,
    required this.repetitions,
    required this.restSeconds,
  }) : name = name.trim() {
    if (this.name.isEmpty ||
        this.name.length > 80 ||
        sets < 1 ||
        sets > 100 ||
        repetitions < 1 ||
        repetitions > 1000 ||
        restSeconds < 0 ||
        restSeconds > 3600) {
      throw ArgumentError(
        'Los datos del ejercicio no son válidos.',
      );
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'sets': sets,
      'repetitions': repetitions,
      'restSeconds': restSeconds,
    };
  }

  factory RoutineExercise.fromMap(
      Map<String, dynamic> map,
      ) {
    return RoutineExercise(
      name: map['name'] as String,
      sets: map['sets'] as int,
      repetitions: map['repetitions'] as int,
      restSeconds: map['restSeconds'] as int,
    );
  }
}

// ==================================================
// RUTINAS PERSONALIZADAS
// ==================================================

class PersonalRoutine {
  final String id;
  final String name;
  final String notes;
  final List<RoutineExercise> exercises;

  PersonalRoutine({
    required this.id,
    required String name,
    String notes = '',
    required List<RoutineExercise> exercises,
  }) : name = name.trim(),
        notes = notes.trim(),
        exercises = List.unmodifiable(exercises) {
    if (id.trim().isEmpty ||
        this.name.isEmpty ||
        this.name.length > 80 ||
        this.notes.length > 500 ||
        this.exercises.isEmpty ||
        this.exercises.length > 50) {
      throw ArgumentError(
        'Los datos de la rutina no son válidos.',
      );
    }
  }

  int get totalSets {
    return exercises.fold<int>(
      0,
          (total, exercise) =>
      total + exercise.sets,
    );
  }

  int get totalRepetitions {
    return exercises.fold<int>(
      0,
          (total, exercise) =>
      total +
          exercise.sets *
              exercise.repetitions,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'notes': notes,
      'exercises': [
        for (final exercise in exercises)
          exercise.toMap(),
      ],
    };
  }

  factory PersonalRoutine.fromMap(
      Map<String, dynamic> map,
      ) {
    return PersonalRoutine(
      id: map['id'] as String,
      name: map['name'] as String,
      notes: map['notes'] as String,
      exercises: [
        for (final exercise
        in map['exercises'] as List)
          RoutineExercise.fromMap(
            Map<String, dynamic>.from(
              exercise as Map,
            ),
          ),
      ],
    );
  }
}