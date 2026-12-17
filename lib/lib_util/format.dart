import 'package:intl/intl.dart';

/// "8:24 AM": a live estimate or a recorded time, on the citizen's 12-hour clock.
String formatTime(DateTime t) => DateFormat('h:mm a').format(t);

/// "8:24"
String formatTimeBare(DateTime t) => DateFormat('h:mm').format(t);

/// "09:30": a planned time, on the 24-hour clock. Live estimates use [formatTime].
String formatPlanned(DateTime t) => DateFormat('HH:mm').format(t);

/// "09:30–10:15": a planned window, 24-hour clock with an en dash.
String formatWindow(DateTime start, DateTime end) => '${formatPlanned(start)}–${formatPlanned(end)}';

/// "Tue"
String formatWeekday(DateTime d) => DateFormat('EEE').format(d);

/// "Tue 8 Dec"
String formatDayShort(DateTime d) => DateFormat('EEE d MMM').format(d);

/// "Tuesday 8 December"
String formatDayLong(DateTime d) => DateFormat('EEEE d MMMM').format(d);

/// "3 Dec"
String formatDate(DateTime d) => DateFormat('d MMM').format(d);

/// "December 2026"
String formatMonth(DateTime d) => DateFormat('MMMM y').format(d);

/// "7 – 13 Dec" or "28 Dec – 3 Jan"
String formatWeekRange(DateTime monday) {
  final sunday = monday.add(const Duration(days: 6));
  return monday.month == sunday.month
      ? '${monday.day} – ${formatDate(sunday)}'
      : '${formatDate(monday)} – ${formatDate(sunday)}';
}

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

bool sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

/// Monday of the week containing [d].
DateTime mondayOf(DateTime d) => dateOnly(d).subtract(Duration(days: d.weekday - 1));

/// "2026-12-25"
String isoDate(DateTime d) => DateFormat('yyyy-MM-dd').format(d);

/// "NP" from "Nimal Perera"
String initialsOf(String name) =>
    name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).take(2).map((p) => p[0].toUpperCase()).join();

/// "240 m", or "1.4 km" from one kilometre up.
String formatDistance(double metres) =>
    metres < 1000 ? '${metres.round()} m' : '${(metres / 1000).toStringAsFixed(1)} km';

/// "0 MB", "3.4 MB", "128 MB".
String formatMegabytes(int bytes) {
  final mb = bytes / (1000 * 1000);
  return mb == 0 || mb >= 10 ? '${mb.round()} MB' : '${mb.toStringAsFixed(1)} MB';
}
