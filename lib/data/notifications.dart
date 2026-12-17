/// Schedules the reminders that the device itself can fire.
abstract interface class ReminderScheduler {
  /// Asks for permission if needed. Returns false when the user has refused.
  Future<bool> ensurePermission();

  /// Replaces the evening-before reminders with one per entry. Tapping one opens the schedule.
  Future<void> scheduleEvening(List<({DateTime at, String title, String body})> items);

  /// Shows an alert now (used by the simulator for live events). Tapping it opens [route].
  Future<void> showNow({required String title, required String body, String route = '/track'});

  Future<void> cancelAll();

  /// [go] opens the route of a tapped notification, also when the tap started the app.
  void onOpen(void Function(String route) go);
}

/// Used in tests and wherever notifications are unavailable.
class NoopReminderScheduler implements ReminderScheduler {
  const NoopReminderScheduler();
  @override
  Future<bool> ensurePermission() async => true;
  @override
  Future<void> scheduleEvening(List<({DateTime at, String title, String body})> items) async {}
  @override
  Future<void> showNow({required String title, required String body, String route = '/track'}) async {}
  @override
  Future<void> cancelAll() async {}
  @override
  void onOpen(void Function(String route) go) {}
}
