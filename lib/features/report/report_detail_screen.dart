import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_card.dart';
import '../../ui/app_text.dart';
import '../../ui/controls.dart';
import '../../ui/motion.dart';
import '../../ui/states.dart';
import '../../widgets/cards.dart';

/// One report in full, from My reports: its status, what was sent, and how far CMC has got with it.
class ReportDetailScreen extends ConsumerWidget {
  const ReportDetailScreen({super.key, required this.reportRef});
  final String reportRef;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(configProvider);
    final report = ref.watch(reportsProvider).where((r) => r.ref == reportRef).firstOrNull;
    final top = MediaQuery.paddingOf(context).top + AppSpace.pageTop;

    if (report == null) {
      return Padding(
        padding: EdgeInsets.fromLTRB(AppSpace.page, top, AppSpace.page, 0),
        child: EmptyState(
          illustration: 'no_reports',
          title: context.t('report.detail.missing.title'),
          body: context.t('report.detail.missing.body'),
        ),
      );
    }

    final topic = config.topics.where((t) => t.id == report.topicId).firstOrNull;
    final steps = config.reportSteps;
    final step = report.status >= 0 && report.status < steps.length ? steps[report.status] : null;
    final contact = config.contactOptions.where((o) => o.id == report.contact).firstOrNull;
    final sent = '${formatDayShort(report.createdAt)} · ${formatTime(report.createdAt)}';
    final note = report.note.trim();
    final photo = report.photoPath;

    final rows = [
      (context.t('report.ref'), report.ref),
      (context.t('report.detail.sent'), sent),
      (context.t('report.review.location'), report.place.isEmpty ? '—' : report.place),
      if (report.collectionLabel != null) (context.t('report.review.collection'), report.collectionLabel!),
      (context.t('report.review.note'), note.isEmpty ? '—' : note),
      if (contact != null) (context.t('report.detail.contact'), context.t(contact.labelKey)),
    ];

    return ListView(
      padding: EdgeInsets.fromLTRB(AppSpace.page, top, AppSpace.page, AppSpace.s24),
      children: staggered([
        PageHeader(
          title: topic == null ? context.t('report.status.unknown') : context.t(topic.labelKey),
          subtitle: report.place,
        ),
        const SizedBox(height: AppSpace.s12),
        Align(
          alignment: Alignment.centerLeft,
          child: ReportStatusChip(step: step),
        ),
        const SizedBox(height: AppSpace.s20),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: 2),
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) const RowDivider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 110, child: AppText(rows[i].$1, color: AppColors.muted)),
                      const SizedBox(width: AppSpace.s12),
                      Expanded(child: AppText(rows[i].$2, style: AppType.rowTitle)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        if (photo != null && File(photo).existsSync()) ...[
          const SizedBox(height: AppSpace.sectionTop),
          SectionLabel(context.t('report.detail.photo')),
          const SizedBox(height: AppSpace.sectionBottom),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: Image.file(
                File(photo),
                fit: BoxFit.cover,
                cacheWidth: 1080,
                semanticLabel: context.t('report.photo.attached'),
                errorBuilder: (_, _, _) => const SizedBox(),
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpace.sectionTop),
        SectionLabel(context.t('report.detail.progress')),
        const SizedBox(height: AppSpace.sectionBottom),
        StatusTimeline(steps: steps, doneCount: report.status + 1, firstSub: sent),
      ]),
    );
  }
}
