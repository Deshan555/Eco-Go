import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'notifications.dart';

/// Local notifications through flutter_local_notifications. Times are Asia/Colombo.
class LocalReminderScheduler implements ReminderScheduler {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _ready;

  static const _eveningBase = 100, _liveId = 1;
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'collection',
      'Collection reminders',
      channelDescription: 'Reminders about your household waste collection',
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_truck',
    ),
    iOS: DarwinNotificationDetails(),
  );

  // Initialised lazily so startup stays fast.
  Future<void> _init() => _ready ??= () async {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Colombo'));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_truck'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }();

  @override
  Future<bool> ensurePermission() async {
    try {
      await _init();
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      if (android != null) return await android.requestNotificationsPermission() ?? true;
      final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
      return await ios?.requestPermissions(alert: true, badge: true, sound: true) ?? true;
    } on Object catch (e) {
      debugPrint('Notification permission failed: $e');
      return false;
    }
  }

  @override
  Future<void> scheduleEvening(List<({DateTime at, String title, String body})> items) async {
    try {
      await _init();
      for (var i = 0; i < 14; i++) {
        await _plugin.cancel(id: _eveningBase + i);
      }
      for (var i = 0; i < items.length && i < 14; i++) {
        final it = items[i], d = it.at;
        await _plugin.zonedSchedule(
          id: _eveningBase + i,
          title: it.title,
          body: it.body,
          scheduledDate: tz.TZDateTime(tz.local, d.year, d.month, d.day, d.hour, d.minute),
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
    } on Object catch (e) {
      debugPrint('Scheduling reminders failed: $e');
    }
  }

  @override
  Future<void> showNow({required String title, required String body}) async {
    try {
      await _init();
      await _plugin.show(id: _liveId, title: title, body: body, notificationDetails: _details);
    } on Object catch (e) {
      debugPrint('Showing notification failed: $e');
    }
  }

  @override
  Future<void> cancelAll() async {
    try {
      await _init();
      await _plugin.cancelAll();
    } on Object catch (e) {
      debugPrint('Cancelling notifications failed: $e');
    }
  }
}
