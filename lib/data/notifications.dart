/// Schedules the reminders that the device itself can fire.
abstract interface class ReminderScheduler {
  /// Asks for permission if needed. Returns false when the user has refused.
  Future<bool> ensurePermission();

  /// Replaces the evening-before reminders with one per entry.
  Future<void> scheduleEvening(List<({DateTime at, String title, String body})> items);

  /// Shows a notification now (used by the simulator for live events).
  Future<void> showNow({required String title, required String body});

  Future<void> cancelAll();
}

/// Used in tests and wherever notifications are unavailable.
class NoopReminderScheduler implements ReminderScheduler {
  const NoopReminderScheduler();
  @override
  Future<bool> ensurePermission() async => true;
  @override
  Future<void> scheduleEvening(List<({DateTime at, String title, String body})> items) async {}
  @override
  Future<void> showNow({required String title, required String body}) async {}
  @override
  Future<void> cancelAll() async {}
}
