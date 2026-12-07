import 'package:flutter_local_notifications/flutter_local_notifications.dart';

class ReminderService {
  ReminderService._();

  static final instance = ReminderService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  static const int reminderId = 100;

  Future<void> initialize() async {
    if (_initialized) return;

    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );

    await _plugin.initialize(settings: settings);

    _initialized = true;
  }

  Future<bool> enableDailyReminder() async {
    await initialize();

    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

    final granted = await android?.requestNotificationsPermission();

    if (granted == false) return false;

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'wellness_reminders',
        'Recordatorios de bienestar',
        channelDescription: 'Recordatorios voluntarios de MobileFitness',
        importance: Importance.defaultImportance,
      ),
    );

    await _plugin.cancel(id: reminderId);

    await _plugin.periodicallyShow(
      id: reminderId,
      title: 'MobileFitness',
      body: 'Dedica un momento a cuidar tu bienestar.',
      repeatInterval: RepeatInterval.daily,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
    );

    return true;
  }

  Future<void> disableReminder() async {
    await initialize();

    await _plugin.cancel(id: reminderId);
  }
}
