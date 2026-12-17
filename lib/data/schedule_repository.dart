import '../config/categories.dart';
import '../lib_util/format.dart';
import 'models.dart';

abstract interface class ScheduleRepository {
  Future<DayPlan> day(String wardCode, DateTime date);

  /// Monday to Sunday of the week containing [anyDay].
  Future<List<DayPlan>> week(String wardCode, DateTime anyDay);

  /// Holiday changes whose original or new date is on or after [from].
  Future<List<ScheduleException>> exceptions({required DateTime from});
}

/// Backed by assets/config/schedule.json. Placeholder until the council calendar has a real source.
class ConfigScheduleRepository implements ScheduleRepository {
  ConfigScheduleRepository(this._json);
  final Map<String, dynamic> _json;

  late final List<ScheduleException> _exceptions = [
    for (final e in (_json['exceptions'] as List? ?? const []).cast<Map<String, dynamic>>())
      ScheduleException(
        date: DateTime.parse(e['date'] as String),
        movedTo: DateTime.parse(e['movedTo'] as String),
        category: categoryFromJson(e['category'])!,
        titleKey: e['titleKey'] as String,
      ),
  ];

  DateTime _at(DateTime date, String hhmm) {
    final p = hhmm.split(':');
    return DateTime(date.year, date.month, date.day, int.parse(p[0]), int.parse(p[1]));
  }

  DayPlan _day(String wardCode, DateTime date) {
    final d = dateOnly(date);
    final w = _json['window'] as Map<String, dynamic>;
    final window = (start: _at(d, w['start'] as String), end: _at(d, w['end'] as String));
    final week = ((_json['wards'] as Map<String, dynamic>)[wardCode] ?? _json['default']) as Map<String, dynamic>;
    var category = categoryFromJson(week['${d.weekday}']);
    var moved = false;
    for (final e in _exceptions) {
      if (sameDay(e.date, d)) category = null;
      if (sameDay(e.movedTo, d)) {
        category = e.category;
        moved = true;
      }
    }
    return DayPlan(date: d, category: category, window: window, movedHere: moved);
  }

  @override
  Future<DayPlan> day(String wardCode, DateTime date) async => _day(wardCode, date);

  @override
  Future<List<DayPlan>> week(String wardCode, DateTime anyDay) async {
    final monday = mondayOf(anyDay);
    return [for (var i = 0; i < 7; i++) _day(wardCode, monday.add(Duration(days: i)))];
  }

  @override
  Future<List<ScheduleException>> exceptions({required DateTime from}) async {
    final f = dateOnly(from);
    return _exceptions.where((e) => !e.movedTo.isBefore(f)).toList()..sort((a, b) => a.date.compareTo(b.date));
  }
}
