enum PlannerCategory {
  workout,
  nutrition,
  water,
  activity,
  sleep,
  wellness,
  habit,
  personal,
}

extension PlannerCategoryInfo on PlannerCategory {
  String get label => switch (this) {
    PlannerCategory.workout => 'Entrenamiento',
    PlannerCategory.nutrition => 'Alimentación',
    PlannerCategory.water => 'Hidratación',
    PlannerCategory.activity => 'Actividad física',
    PlannerCategory.sleep => 'Descanso',
    PlannerCategory.wellness => 'Bienestar',
    PlannerCategory.habit => 'Hábitos',
    PlannerCategory.personal => 'Personal',
  };
}

enum PlannerRepeat { once, daily, weekly }

extension PlannerRepeatInfo on PlannerRepeat {
  String get label => switch (this) {
    PlannerRepeat.once => 'Una sola vez',
    PlannerRepeat.daily => 'Todos los días',
    PlannerRepeat.weekly => 'Cada semana',
  };
}

DateTime plannerDateOnly(DateTime date) {
  return DateTime(date.year, date.month, date.day);
}

DateTime plannerWeekStart(DateTime date) {
  return DateTime(date.year, date.month, date.day - (date.weekday - 1));
}

String plannerDateKey(DateTime date) {
  final year = date.year.toString().padLeft(4, '0');
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');

  return '$year-$month-$day';
}

DateTime plannerParseDate(String value) {
  final parsed = DateTime.parse(value);

  if (plannerDateKey(parsed) != value) {
    throw const FormatException('Fecha incorrecta.');
  }

  return plannerDateOnly(parsed);
}

class PlannerTask {
  final String id;
  final String title;
  final String description;

  final PlannerCategory category;
  final PlannerRepeat repeat;

  final String startDate;

  final int hour;
  final int minute;

  final bool reminder;

  final Set<String> completedDates;

  const PlannerTask({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.repeat,
    required this.startDate,
    required this.hour,
    required this.minute,
    this.reminder = false,
    this.completedDates = const {},
  });

  int get minutesOfDay => hour * 60 + minute;

  String get formattedTime {
    final hh = hour.toString().padLeft(2, '0');
    final mm = minute.toString().padLeft(2, '0');

    return '$hh:$mm';
  }

  DateTime timeOn(DateTime date) {
    return DateTime(date.year, date.month, date.day, hour, minute);
  }

  bool occursOn(DateTime date) {
    final selected = plannerDateOnly(date);
    final start = plannerParseDate(startDate);

    if (selected.isBefore(start)) {
      return false;
    }

    return switch (repeat) {
      PlannerRepeat.once => plannerDateKey(selected) == startDate,

      PlannerRepeat.daily => true,

      PlannerRepeat.weekly => selected.weekday == start.weekday,
    };
  }

  bool isCompleted(DateTime date) {
    return completedDates.contains(plannerDateKey(date));
  }

  PlannerTask toggleCompletion(DateTime date) {
    final key = plannerDateKey(date);

    final dates = {...completedDates};

    if (!dates.remove(key)) {
      dates.add(key);
    }

    // Conservar hasta 365 fechas de cumplimiento.
    final sorted = dates.toList()..sort((a, b) => b.compareTo(a));

    return PlannerTask(
      id: id,
      title: title,
      description: description,
      category: category,
      repeat: repeat,
      startDate: startDate,
      hour: hour,
      minute: minute,
      reminder: reminder,
      completedDates: sorted.take(365).toSet(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'category': category.name,
      'repeat': repeat.name,
      'startDate': startDate,
      'hour': hour,
      'minute': minute,
      'reminder': reminder,
      'completedDates': completedDates.toList(),
    };
  }

  factory PlannerTask.fromJson(Map<String, dynamic> json) {
    final id = json['id'] as String;
    final title = json['title'] as String;

    final startDate = json['startDate'] as String;

    plannerParseDate(startDate);

    final hour = json['hour'] as int;
    final minute = json['minute'] as int;

    if (id.isEmpty ||
        title.trim().isEmpty ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      throw const FormatException('Actividad inválida.');
    }

    final rawDates = json['completedDates'] as List? ?? [];

    final completed = rawDates.cast<String>().toSet();

    for (final date in completed) {
      plannerParseDate(date);
    }

    return PlannerTask(
      id: id,
      title: title,

      description: json['description'] as String? ?? '',

      category: PlannerCategory.values.firstWhere(
        (item) => item.name == json['category'],
      ),

      repeat: PlannerRepeat.values.firstWhere(
        (item) => item.name == json['repeat'],
      ),

      startDate: startDate,
      hour: hour,
      minute: minute,
      reminder: json['reminder'] == true,
      completedDates: completed,
    );
  }
}

class PlannerData {
  final List<PlannerTask> tasks;

  const PlannerData({this.tasks = const []});

  List<PlannerTask> tasksFor(DateTime date) {
    final result = tasks.where((task) => task.occursOn(date)).toList();

    result.sort((a, b) {
      final time = a.minutesOfDay.compareTo(b.minutesOfDay);

      if (time != 0) return time;

      return a.title.compareTo(b.title);
    });

    return result;
  }

  int completedFor(DateTime date) {
    return tasksFor(date).where((task) => task.isCompleted(date)).length;
  }

  Map<String, dynamic> toJson() {
    return {'tasks': tasks.map((task) => task.toJson()).toList()};
  }

  factory PlannerData.fromJson(Map<String, dynamic> json) {
    final raw = json['tasks'];

    if (raw is! List) {
      throw const FormatException('Planificación no reconocida.');
    }

    return PlannerData(
      tasks: raw.map((item) {
        return PlannerTask.fromJson(Map<String, dynamic>.from(item as Map));
      }).toList(),
    );
  }
}
