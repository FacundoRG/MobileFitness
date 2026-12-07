import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../organization/organization_models.dart';

import 'notification_models.dart';

// ==================================================
// ALMACENAMIENTO PRIVADO
// ==================================================

class NotificationCenterStorage {
  final String uid;

  final _storage =
  const FlutterSecureStorage();

  NotificationCenterStorage({
    required this.uid,
  });

  static String keyFor(String uid) {
    return 'mf_notification_center_v1_$uid';
  }

  void _checkSession() {
    final user =
        FirebaseAuth.instance.currentUser;

    if (user == null ||
        user.uid != uid ||
        !user.emailVerified) {
      throw StateError('Sesión no disponible.');
    }
  }

  Future<NotificationCenterData> load() async {
    _checkSession();

    final raw = await _storage.read(
      key: keyFor(uid),
    );

    _checkSession();

    if (raw == null) {
      return NotificationCenterData.initial();
    }

    return NotificationCenterData.fromMap(
      Map<String, dynamic>.from(
        jsonDecode(raw) as Map,
      ),
    );
  }

  Future<void> save(
      NotificationCenterData data,
      ) async {
    _checkSession();

    await _storage.write(
      key: keyFor(uid),
      value: jsonEncode(data.toMap()),
    );

    _checkSession();
  }

  Future<void> delete() async {
    _checkSession();

    await _storage.delete(
      key: keyFor(uid),
    );
  }
}

// ==================================================
// EVENTOS PROGRAMABLES
// ==================================================

class _ScheduledEvent {
  final tz.TZDateTime date;

  const _ScheduledEvent(this.date);
}

// ==================================================
// PROGRAMADOR DE NOTIFICACIONES
// ==================================================

class NotificationCenterService {
  NotificationCenterService._();

  static final instance =
  NotificationCenterService._();

  final _plugin =
  FlutterLocalNotificationsPlugin();

  final _preferences =
  SharedPreferencesAsync();

  static const _ownerKey =
      'mf_notification_schedule_owner_v1';

  static const _testId = 42019;

  static const _eventStartId = 42100;
  static const maxEventAlerts = 30;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'mf_wellness_center_v1',
      'MobileFitness bienestar',
      channelDescription:
      'Recordatorios personales de bienestar.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
      visibility: NotificationVisibility.private,
    ),
  );

  bool _initialized = false;

  // Serializa los cambios para no programar y
  // cancelar simultáneamente.

  Future<void> _tail = Future<void>.value();

  Future<T> _queue<T>(
      Future<T> Function() action,
      ) {
    final result = _tail.then(
          (_) => action(),
    );

    _tail = result.then<void>(
          (_) {},
      onError: (Object error, StackTrace stack) {},
    );

    return result;
  }

  String? get _activeUid {
    final user =
        FirebaseAuth.instance.currentUser;

    return user?.emailVerified == true
        ? user?.uid
        : null;
  }

  void _requireUser(String uid) {
    if (_activeUid != uid) {
      throw StateError(
        'La sesión del usuario ha cambiado.',
      );
    }
  }

  // ================================================
  // INICIALIZACION ANDROID
  // ================================================

  Future<void> _initialize() async {
    if (_initialized) return;

    final result = await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(
          'mf_notification_icon',
        ),
      ),
    );

    if (result == false) {
      throw StateError(
        'No se pudieron inicializar los avisos.',
      );
    }

    _initialized = true;
  }

  Future<tz.Location> _location() async {
    tzdata.initializeTimeZones();

    final info =
    await FlutterTimezone.getLocalTimezone();

    return tz.getLocation(info.identifier);
  }

  Future<void> _requirePermission() async {
    final android =
    _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
    >();

    if (android == null) {
      throw UnsupportedError(
        'Los recordatorios requieren Android.',
      );
    }

    final granted =
    await android.requestNotificationsPermission();

    if (granted != true) {
      throw StateError(
        'Android no ha concedido el permiso.',
      );
    }
  }

  // ================================================
  // IDENTIFICADORES RESERVADOS
  // ================================================

  Iterable<int> get _reservedIds sync* {
    for (final category
    in ReminderCategory.values) {
      yield category.notificationId;
    }

    yield _testId;

    for (var i = 0; i < maxEventAlerts; i++) {
      yield _eventStartId + i;
    }
  }

  Future<void> _cancelReserved() async {
    for (final id in _reservedIds) {
      await _plugin.cancel(id: id);
    }
  }

  // ================================================
  // CAMBIO DE SESION
  // ================================================

  Future<void> _reconcileInternal() async {
    final previous =
    await _preferences.getString(_ownerKey);

    if (previous == null ||
        previous == _activeUid) {
      return;
    }

    await _cancelReserved();

    await _preferences.remove(_ownerKey);
  }

  Future<void> reconcileSession() {
    return _queue(
      _reconcileInternal,
    );
  }

  Future<void> cancelForUser(
      String uid,
      ) {
    return _queue(() async {
      final owner =
      await _preferences.getString(
        _ownerKey,
      );

      if (owner != uid) return;

      await _cancelReserved();

      await _preferences.remove(_ownerKey);
    });
  }

  // ================================================
  // PROXIMO HORARIO DIARIO
  // ================================================

  tz.TZDateTime _nextDaily(
      tz.Location location,
      int minuteOfDay,
      ) {
    final now = tz.TZDateTime.now(location);

    var next = tz.TZDateTime(
      location,
      now.year,
      now.month,
      now.day,
      minuteOfDay ~/ 60,
      minuteOfDay % 60,
    );

    if (!next.isAfter(now)) {
      next = tz.TZDateTime(
        location,
        now.year,
        now.month,
        now.day + 1,
        minuteOfDay ~/ 60,
        minuteOfDay % 60,
      );
    }

    return next;
  }

  // ================================================
  // EVENTOS DE LOS PROXIMOS SIETE DIAS
  // ================================================

  List<_ScheduledEvent> _upcomingEvents(
      List<PersonalEvent> events,
      tz.Location location,
      ) {
    final now = tz.TZDateTime.now(location);

    final result = <_ScheduledEvent>[];

    for (var i = 0; i < 7; i++) {
      final day = DateTime(
        now.year,
        now.month,
        now.day + i,
      );

      for (final event
      in eventsForDate(events, day)) {
        final date = tz.TZDateTime(
          location,
          day.year,
          day.month,
          day.day,
          event.minuteOfDay ~/ 60,
          event.minuteOfDay % 60,
        );

        if (date.isAfter(now)) {
          result.add(
            _ScheduledEvent(date),
          );
        }
      }
    }

    result.sort(
          (a, b) => a.date.compareTo(b.date),
    );

    return result
        .take(maxEventAlerts)
        .toList();
  }

  // ================================================
  // APLICAR CONFIGURACION
  // ================================================

  Future<int> apply({
    required String uid,
    required NotificationCenterData data,
    required List<PersonalEvent> events,
  }) {
    return _queue(() async {
      _requireUser(uid);

      await _reconcileInternal();

      await _initialize();

      final daily = data.reminders
          .where((item) => item.enabled)
          .toList();

      if (daily.isEmpty &&
          !data.eventAlerts) {
        await _cancelReserved();

        await _preferences.remove(_ownerKey);

        return 0;
      }

      final location = await _location();

      await _requirePermission();

      _requireUser(uid);

      // Registrar propietario antes de programar,
      // para permitir limpieza si hay un error.

      await _preferences.setString(
        _ownerKey,
        uid,
      );

      try {
        await _cancelReserved();

        var count = 0;

        for (final reminder in daily) {
          _requireUser(uid);

          await _plugin.zonedSchedule(
            id: reminder.category.notificationId,
            title: 'MobileFitness',
            body: 'Tienes un recordatorio personal. '
                'Abre la aplicación para consultarlo.',
            scheduledDate: _nextDaily(
              location,
              reminder.minuteOfDay,
            ),
            notificationDetails: _details,
            androidScheduleMode:
            AndroidScheduleMode.inexactAllowWhileIdle,
            matchDateTimeComponents:
            DateTimeComponents.time,
          );

          count++;
        }

        if (data.eventAlerts) {
          final upcoming = _upcomingEvents(
            events,
            location,
          );

          for (var i = 0;
          i < upcoming.length;
          i++) {
            _requireUser(uid);

            await _plugin.zonedSchedule(
              id: _eventStartId + i,
              title: 'MobileFitness',
              body: 'Tienes una actividad programada. '
                  'Consulta tu calendario.',
              scheduledDate: upcoming[i].date,
              notificationDetails: _details,
              androidScheduleMode:
              AndroidScheduleMode.inexactAllowWhileIdle,
            );

            count++;
          }
        }

        _requireUser(uid);

        return count;
      } catch (_) {
        // Si falla la programación, intentar
        // retirar los avisos parciales.

        await _cancelReserved();

        await _preferences.remove(_ownerKey);

        rethrow;
      }
    });
  }

  // ================================================
  // NOTIFICACION DE PRUEBA
  // ================================================

  Future<void> sendTest(String uid) {
    return _queue(() async {
      _requireUser(uid);

      await _reconcileInternal();
      await _initialize();
      await _requirePermission();

      _requireUser(uid);

      await _preferences.setString(
        _ownerKey,
        uid,
      );

      await _plugin.show(
        id: _testId,
        title: 'MobileFitness',
        body: 'Notificación de prueba.',
        notificationDetails: _details,
      );
    });
  }

  // ================================================
  // CONSULTAR PROGRAMACION REAL
  // ================================================

  Future<int> pendingCount(
      String uid,
      ) {
    return _queue(() async {
      _requireUser(uid);

      await _reconcileInternal();

      final owner =
      await _preferences.getString(
        _ownerKey,
      );

      if (owner != uid) return 0;

      final requests =
      await _plugin.pendingNotificationRequests();

      final reserved =
      _reservedIds.toSet();

      _requireUser(uid);

      return requests.where(
            (item) => reserved.contains(item.id),
      ).length;
    });
  }
}