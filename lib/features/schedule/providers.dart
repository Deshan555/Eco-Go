import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The day selected on Schedule. Null means today. Home sets it when a day is tapped.
class SelectedDay extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;
  void select(DateTime? day) => state = day;
}

final selectedDayProvider = NotifierProvider<SelectedDay, DateTime?>(SelectedDay.new);
