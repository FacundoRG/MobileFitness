import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_fitness/features/notifications/notification_models.dart';

void main() {
  final date = DateTime(
    2026, 12, 7, 9,
  );

  CenterNotice createNotice(String id) {
    return CenterNotice(
      id: id,
      kind: CenterNoticeKind.event,
      title: 'Evento personal',
      description: 'Aviso de prueba',
      detectedAt: date,
    );
  }

  // PRUEBA 01

  test('Los recordatorios comienzan desactivados', () {
    final data =
    NotificationCenterData.initial();

    expect(data.reminders.length, 5);

    expect(
      data.reminders.every(
            (item) => !item.enabled,
      ),
      isTrue,
    );

    expect(data.eventAlerts, isFalse);
  });

  // PRUEBA 02

  test('Cada categoría tiene un identificador diferente', () {
    final ids = ReminderCategory.values
        .map(
          (item) => item.notificationId,
    )
        .toSet();

    expect(ids.length, 5);
  });

  // PRUEBA 03

  test('Los horarios deben ser válidos', () {
    expect(
          () => DailyReminder(
        category: ReminderCategory.water,
        enabled: true,
        minuteOfDay: 1440,
      ),
      throwsArgumentError,
    );

    expect(
          () => DailyReminder(
        category: ReminderCategory.water,
        enabled: true,
        minuteOfDay: -1,
      ),
      throwsArgumentError,
    );

    expect(
      centerTimeLabel(570),
      '09:30',
    );
  });

  // PRUEBA 04

  test('Cambiar un recordatorio conserva los demás', () {
    final data =
    NotificationCenterData.initial()
        .updateReminder(
      DailyReminder(
        category: ReminderCategory.water,
        enabled: true,
        minuteOfDay: 600,
      ),
    );

    final enabled = data.reminders
        .where((item) => item.enabled)
        .toList();

    expect(enabled.length, 1);

    expect(
      enabled.single.category,
      ReminderCategory.water,
    );

    expect(
      enabled.single.timeLabel,
      '10:00',
    );
  });

  // PRUEBA 05

  test('Los avisos duplicados no se añaden nuevamente', () {
    final notice = createNotice('event_1');

    final data =
    NotificationCenterData.initial()
        .mergeNotices([notice])
        .mergeNotices([notice]);

    expect(data.notices.length, 1);
    expect(data.unreadCount, 1);
  });

  // PRUEBA 06

  test('Un aviso leído conserva su estado al actualizar', () {
    final notice = createNotice('event_1');

    final data =
    NotificationCenterData.initial()
        .mergeNotices([notice])
        .markRead(notice.id)
        .mergeNotices([notice]);

    expect(data.notices.length, 1);
    expect(data.unreadCount, 0);
    expect(data.notices.single.read, isTrue);
  });

  // PRUEBA 07

  test('Marcar todos los avisos como leídos', () {
    final data =
    NotificationCenterData.initial()
        .mergeNotices([
      createNotice('event_1'),
      createNotice('event_2'),
      createNotice('event_3'),
    ])
        .markAllRead();

    expect(data.notices.length, 3);
    expect(data.unreadCount, 0);
  });

  // PRUEBA 08

  test('Guardar y recuperar las preferencias completas', () {
    final original =
    NotificationCenterData.initial()
        .updateReminder(
      DailyReminder(
        category: ReminderCategory.sleep,
        enabled: true,
        minuteOfDay: 1290,
      ),
    )
        .copyWith(
      eventAlerts: true,
      rewardNotices: false,
    )
        .mergeNotices([
      createNotice('event_1'),
    ])
        .markAllRead();

    final encoded = jsonEncode(
      original.toMap(),
    );

    final restored =
    NotificationCenterData.fromMap(
      Map<String, dynamic>.from(
        jsonDecode(encoded) as Map,
      ),
    );

    expect(restored.eventAlerts, isTrue);
    expect(restored.rewardNotices, isFalse);
    expect(restored.notices.length, 1);
    expect(restored.unreadCount, 0);

    final sleep = restored.reminders.firstWhere(
          (item) =>
      item.category == ReminderCategory.sleep,
    );

    expect(sleep.enabled, isTrue);
    expect(sleep.timeLabel, '21:30');
  });
}