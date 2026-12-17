import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/categories.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../home/providers.dart';

/// Seed alerts from assets/config/alerts.json (dated relative to today) plus alerts made on the device.
final alertsProvider = Provider<List<AlertItem>>((ref) {
  final config = ref.watch(configProvider), today = ref.watch(todayProvider);
  final s = Strings.instance;
  final setup = ref.watch(tripSetupProvider).value;
  final plan = ref.watch(todayPlanProvider).value;
  final ward = ref.watch(userWardProvider).value;
  final seedReport = config.demo['seedReport'] as Map<String, dynamic>;
  final reports = ref.watch(reportsProvider);
  final holiday = ref.watch(holidayChangesProvider).value?.firstOrNull;

  final cat = plan?.category ?? CategoryId.org;
  String token(String v) => switch (v) {
    '@prevRoad' =>
      setup == null || !setup.tracked
          ? ''
          : setup.plan.roads[(setup.userIndex - 1).clamp(0, setup.plan.roads.length - 1)].route.name,
    '@ward' => ward?.name ?? '',
    '@category' => s.t(categories[cat]!.labelKey),
    '@window' => plan == null ? '' : formatWindow(plan.window.start, plan.window.end),
    '@windowStart' => plan == null ? '' : formatPlanned(plan.window.start),
    '@operator' => setup?.plan.trip.vehicle.operator ?? '',
    '@seedRef' => seedReport['ref'] as String,
    '@seedPlace' => reports.where((r) => r.ref == seedReport['ref']).firstOrNull?.place ?? '',
    '@holiday' =>
      holiday == null
          ? ''
          : s.t('notice.moved', {
              'from': formatDayShort(holiday.date),
              'to': formatDayShort(holiday.movedTo),
              'category': s.t(categories[holiday.category]!.labelKey),
            }),
    _ => v,
  };

  final seed = [
    for (final a in config.alerts)
      AlertItem(
        id: a['id'] as String,
        at: () {
          final t = (a['time'] as String).split(':');
          final d = today.add(Duration(days: a['dayOffset'] as int));
          return DateTime(d.year, d.month, d.day, int.parse(t[0]), int.parse(t[1]));
        }(),
        titleKey: a['titleKey'] as String,
        bodyKey: a['bodyKey'] as String,
        icon: a['icon'] as String,
        tone: a['tone'] as String,
        target: a['target'] as String,
        params: {
          for (final e in (a['params'] as Map<String, dynamic>? ?? const {}).entries) e.key: token('${e.value}'),
        },
        seedRead: a['read'] as bool? ?? false,
      ),
  ];
  return [...ref.watch(localAlertsProvider), ...seed]..sort((a, b) => b.at.compareTo(a.at));
});

final readAlertIdsProvider = Provider<Set<String>>((ref) {
  final saved = ref.watch(alertReadProvider);
  if (saved != null) return saved;
  return {
    for (final a in ref.watch(alertsProvider))
      if (a.seedRead) a.id,
  };
});

final unreadCountProvider = Provider<int>((ref) {
  final read = ref.watch(readAlertIdsProvider);
  return ref.watch(alertsProvider).where((a) => !read.contains(a.id)).length;
});
