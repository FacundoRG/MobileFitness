// ==================================================
// MOBILEFITNESS NOTIFICATION CENTER
// MODELOS Y PREFERENCIAS
// ==================================================

enum ReminderCategory {
  water,
  nutrition,
  workout,
  sleep,
  calendar,
}

extension ReminderCategoryInfo on ReminderCategory {
  String get label => switch (this) {
    ReminderCategory.water => 'Hidratación',
    ReminderCategory.nutrition => 'Alimentación',
    ReminderCategory.workout => 'Entrenamiento',
    ReminderCategory.sleep => 'Descanso',
    ReminderCategory.calendar => 'Mi calendario',
  };

  int get notificationId => 42010 + index;

  int get defaultMinute => switch (this) {
    ReminderCategory.water => 540,
    ReminderCategory.nutrition => 720,
    ReminderCategory.workout => 1020,
    ReminderCategory.sleep => 1290,
    ReminderCategory.calendar => 480,
  };
}

String centerDateKey(DateTime date) {
  return '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

String centerTimeLabel(int minute) {
  final hour =
  (minute ~/ 60).toString().padLeft(2, '0');

  final minutes =
  (minute % 60).toString().padLeft(2, '0');

  return '$hour:$minutes';
}

// ==================================================
// RECORDATORIO INDIVIDUAL
// ==================================================

class DailyReminder {
  final ReminderCategory category;
  final bool enabled;
  final int minuteOfDay;

  DailyReminder({
    required this.category,
    required this.enabled,
    required this.minuteOfDay,
  }) {
    if (minuteOfDay < 0 || minuteOfDay >= 1440) {
      throw ArgumentError('Horario incorrecto.');
    }
  }

  factory DailyReminder.initial(
      ReminderCategory category,
      ) {
    return DailyReminder(
      category: category,
      enabled: false,
      minuteOfDay: category.defaultMinute,
    );
  }

  String get timeLabel =>
      centerTimeLabel(minuteOfDay);

  DailyReminder copyWith({
    bool? enabled,
    int? minuteOfDay,
  }) {
    return DailyReminder(
      category: category,
      enabled: enabled ?? this.enabled,
      minuteOfDay:
      minuteOfDay ?? this.minuteOfDay,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'category': category.name,
      'enabled': enabled,
      'minuteOfDay': minuteOfDay,
    };
  }

  factory DailyReminder.fromMap(
      Map<String, dynamic> map,
      ) {
    return DailyReminder(
      category: ReminderCategory.values.byName(
        map['category'] as String,
      ),
      enabled: map['enabled'] as bool,
      minuteOfDay: map['minuteOfDay'] as int,
    );
  }
}

// ==================================================
// TIPOS DE AVISOS INTERNOS
// ==================================================

enum CenterNoticeKind {
  event,
  reward,
  system,
}

class CenterNotice {
  final String id;
  final CenterNoticeKind kind;
  final String title;
  final String description;
  final DateTime detectedAt;
  final bool read;

  const CenterNotice({
    required this.id,
    required this.kind,
    required this.title,
    required this.description,
    required this.detectedAt,
    this.read = false,
  });

  CenterNotice copyWith({
    bool? read,
  }) {
    return CenterNotice(
      id: id,
      kind: kind,
      title: title,
      description: description,
      detectedAt: detectedAt,
      read: read ?? this.read,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'kind': kind.name,
      'title': title,
      'description': description,
      'detectedAt': detectedAt.toIso8601String(),
      'read': read,
    };
  }

  factory CenterNotice.fromMap(
      Map<String, dynamic> map,
      ) {
    return CenterNotice(
      id: map['id'] as String,
      kind: CenterNoticeKind.values.byName(
        map['kind'] as String,
      ),
      title: map['title'] as String,
      description: map['description'] as String,
      detectedAt: DateTime.parse(
        map['detectedAt'] as String,
      ),
      read: map['read'] as bool,
    );
  }
}

// ==================================================
// ESTADO DEL CENTRO DE NOTIFICACIONES
// ==================================================

class NotificationCenterData {
  final List<DailyReminder> reminders;
  final List<CenterNotice> notices;

  final bool eventAlerts;
  final bool rewardNotices;

  NotificationCenterData({
    required List<DailyReminder> reminders,
    List<CenterNotice> notices = const [],
    this.eventAlerts = false,
    this.rewardNotices = true,
  }) : reminders = List.unmodifiable(reminders),
        notices = List.unmodifiable(notices) {
    final categories = reminders
        .map((item) => item.category)
        .toSet();

    if (categories.length !=
        ReminderCategory.values.length ||
        categories.length != reminders.length) {
      throw ArgumentError(
        'Configuración de recordatorios inválida.',
      );
    }
  }

  factory NotificationCenterData.initial() {
    return NotificationCenterData(
      reminders: [
        for (final category
        in ReminderCategory.values)
          DailyReminder.initial(category),
      ],
    );
  }

  int get unreadCount {
    return notices.where(
          (notice) => !notice.read,
    ).length;
  }

  NotificationCenterData copyWith({
    List<DailyReminder>? reminders,
    List<CenterNotice>? notices,
    bool? eventAlerts,
    bool? rewardNotices,
  }) {
    return NotificationCenterData(
      reminders: reminders ?? this.reminders,
      notices: notices ?? this.notices,
      eventAlerts:
      eventAlerts ?? this.eventAlerts,
      rewardNotices:
      rewardNotices ?? this.rewardNotices,
    );
  }

  NotificationCenterData updateReminder(
      DailyReminder reminder,
      ) {
    return copyWith(
      reminders: [
        for (final item in reminders)
          if (item.category == reminder.category)
            reminder
          else
            item,
      ],
    );
  }

  NotificationCenterData markRead(
      String id,
      ) {
    return copyWith(
      notices: [
        for (final notice in notices)
          if (notice.id == id)
            notice.copyWith(read: true)
          else
            notice,
      ],
    );
  }

  NotificationCenterData markAllRead() {
    return copyWith(
      notices: [
        for (final notice in notices)
          notice.copyWith(read: true),
      ],
    );
  }

  NotificationCenterData removeRead() {
    return copyWith(
      notices: notices
          .where((notice) => !notice.read)
          .toList(),
    );
  }

  // Evita duplicar un aviso ya detectado.
  // Conserva su estado de lectura.

  NotificationCenterData mergeNotices(
      Iterable<CenterNotice> incoming,
      ) {
    final merged = <String, CenterNotice>{
      for (final notice in notices)
        notice.id: notice,
    };

    for (final notice in incoming) {
      merged.putIfAbsent(
        notice.id,
            () => notice,
      );
    }

    final result = merged.values.toList();

    result.sort(
          (a, b) => b.detectedAt.compareTo(
        a.detectedAt,
      ),
    );

    return copyWith(
      notices: result.take(150).toList(),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'version': 1,
      'reminders': [
        for (final reminder in reminders)
          reminder.toMap(),
      ],
      'notices': [
        for (final notice in notices)
          notice.toMap(),
      ],
      'eventAlerts': eventAlerts,
      'rewardNotices': rewardNotices,
    };
  }

  factory NotificationCenterData.fromMap(
      Map<String, dynamic> map,
      ) {
    if (map['version'] != 1) {
      throw const FormatException(
        'Versión de notificaciones desconocida.',
      );
    }

    return NotificationCenterData(
      reminders: [
        for (final item
        in map['reminders'] as List)
          DailyReminder.fromMap(
            Map<String, dynamic>.from(
              item as Map,
            ),
          ),
      ],
      notices: [
        for (final item
        in map['notices'] as List)
          CenterNotice.fromMap(
            Map<String, dynamic>.from(
              item as Map,
            ),
          ),
      ],
      eventAlerts: map['eventAlerts'] as bool,
      rewardNotices: map['rewardNotices'] as bool,
    );
  }
}