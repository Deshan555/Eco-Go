import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_config.dart';
import '../../config/categories.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../home/providers.dart';
import 'report_draft.dart';

/// "Which collection?": today's (if any) and the one before it.
Future<List<({String label, String review})>> recentCollections(WidgetRef ref) async {
  final repo = ref.read(scheduleRepositoryProvider), today = ref.read(todayProvider);
  final ward = ref.read(profileProvider).wardCode, t = Strings.instance;
  final out = <({String label, String review})>[];
  for (var i = 0; i < 8 && out.length < 2; i++) {
    final d = await repo.day(ward, today.subtract(Duration(days: i)));
    if (d.category == null) continue;
    final p = {'category': t.t(categories[d.category]!.labelKey), 'day': formatDayShort(d.date)};
    out.add(
      i == 0
          ? (label: t.t('report.which.today', p), review: t.t('report.which.today.review', p))
          : (label: t.t('report.which.day', p), review: t.t('report.which.day', p)),
    );
  }
  return out;
}

/// Files [draft] about [topic] as a report, now, with the alert that says so. [collection] is the missed
/// collection it is about.
Report sendReport(WidgetRef ref, {required TopicSpec topic, required ReportDraft draft, String? collection}) {
  final now = ref.read(clockProvider)();
  final report = Report(
    ref: ref.read(reportsProvider.notifier).nextRef(),
    topicId: topic.id,
    place: draft.source == LocationSource.address
        ? (ref.read(userRoadProvider).value?.name ?? '')
        : (draft.place ?? ''),
    createdAt: now,
    status: 0,
    collectionLabel: collection,
    photoPath: draft.photo == PhotoState.done ? draft.photoPath : null,
    note: draft.note.trim(),
    contact: draft.contact,
    lat: draft.lat,
    lng: draft.lng,
  );
  ref.read(reportsProvider.notifier).add(report);
  ref
      .read(localAlertsProvider.notifier)
      .add(
        AlertItem(
          id: 'report-${report.ref}',
          at: now,
          titleKey: 'alert.submitted.title',
          bodyKey: 'alert.submitted.body',
          params: {'ref': report.ref, 'topic': Strings.instance.t(topic.shortKey), 'place': report.place},
          icon: 'flag',
          tone: 'accent',
          target: '/report',
        ),
      );
  return report;
}
