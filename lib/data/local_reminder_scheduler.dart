import 'dart:ui' show Color;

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
  static const _green = Color(0xFF2FA84F); // the app's accent: the icon and the accents of the alert

  /// An alert's look: the app's green, the whole text when expanded, and the whole of it on the lock
  /// screen (nothing in it is private: collection times and the truck's road).
  static NotificationDetails _details({
    required String channel,
    required String channelName,
    required String channelDescription,
    required String body,
    required AndroidNotificationCategory category,
  }) => NotificationDetails(
    android: AndroidNotificationDetails(
      channel,
      channelName,
      channelDescription: channelDescription,
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_mark',
      color: _green,
      styleInformation: BigTextStyleInformation(body),
      visibility: NotificationVisibility.public,
      category: category,
      ticker: body,
    ),
    iOS: const DarwinNotificationDetails(),
  );

  void Function(String route)? _go;

  // Initialised lazily so startup stays fast.
  Future<void> _init() => _ready ??= () async {
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Colombo'));
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_mark'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: (r) {
        final route = r.payload;
        if (route != null && route.isNotEmpty) _go?.call(route);
      },
    );
  }();

  @override
  void onOpen(void Function(String route) go) {
    _go = go;
    // A tap that started the app: open its route once the app is up.
    () async {
      try {
        await _init();
        final launch = await _plugin.getNotificationAppLaunchDetails();
        final route = launch?.notificationResponse?.payload;
        if ((launch?.didNotificationLaunchApp ?? false) && route != null && route.isNotEmpty) go(route);
      } on Object catch (e) {
        debugPrint('Reading the launching notification failed: $e');
      }
    }();
  }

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
          notificationDetails: _details(
            channel: 'collection',
            channelName: 'Collection reminders',
            channelDescription: 'Reminders about your household waste collection',
            body: it.body,
            category: AndroidNotificationCategory.reminder,
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: '/schedule',
        );
      }
    } on Object catch (e) {
      debugPrint('Scheduling reminders failed: $e');
    }
  }

  @override
  Future<void> showNow({required String title, required String body, String route = '/track'}) async {
    try {
      await _init();
      await _plugin.show(
        id: _liveId,
        title: title,
        body: body,
        payload: route,
        notificationDetails: _details(
          channel: 'truck_alerts',
          channelName: 'Truck alerts',
          channelDescription: 'When the truck is near, has started its route or has been to your address',
          body: body,
          category: AndroidNotificationCategory.status,
        ),
      );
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
