import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

abstract class ReminderScheduler {
  Future<void> init();
  Future<void> requestPermission();
  Future<void> reschedule(List<DateTime> times);
  Future<void> showNow(String title, String body);
  Future<void> cancel();
}

class SystemReminderScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  var _ready = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'sips',
      'Drink reminders',
      channelDescription: 'A nudge to take a sip during the day.',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
    iOS: DarwinNotificationDetails(),
  );

  @override
  Future<void> init() async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _ready = true;
  }

  @override
  Future<void> requestPermission() async {
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >()
        ?.requestPermissions(alert: true, sound: true);
  }

  @override
  Future<void> reschedule(List<DateTime> times) async {
    if (!_ready) return;
    await _plugin.cancelAllPendingNotifications();
    var id = 1;
    for (final time in times.take(8)) {
      final utc = time.toUtc();
      await _plugin.zonedSchedule(
        id: id++,
        title: 'Time for a sip',
        body: 'A small drink keeps you on track for today.',
        scheduledDate: tz.TZDateTime.utc(
          utc.year,
          utc.month,
          utc.day,
          utc.hour,
          utc.minute,
          utc.second,
        ),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }

  @override
  Future<void> showNow(String title, String body) async {
    if (!_ready) return;
    await _plugin.show(
      id: 0,
      title: title,
      body: body,
      notificationDetails: _details,
    );
  }

  @override
  Future<void> cancel() async {
    if (!_ready) return;
    await _plugin.cancelAllPendingNotifications();
  }
}
