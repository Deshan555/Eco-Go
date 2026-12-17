import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_card.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_text.dart';
import '../../ui/controls.dart';
import '../home/providers.dart';
import 'report_draft.dart';

/// Step 2: check the details and choose how CMC may reply.
class StepReview extends ConsumerWidget {
  const StepReview({
    super.key,
    required this.draft,
    required this.topic,
    required this.collection,
    required this.onContact,
  });
  final ReportDraft draft;
  final String topic;
  final String? collection;
  final ValueChanged<String> onContact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final options = ref.watch(configProvider).contactOptions;
    final rows = [
      (context.t('report.review.problem'), topic),
      if (collection != null) (context.t('report.review.collection'), collection!),
      (
        context.t('report.review.photo'),
        context.t(draft.photo == PhotoState.done ? 'report.review.photo.one' : 'report.review.photo.none'),
      ),
      (
        context.t('report.review.location'),
        draft.source == LocationSource.address ? ref.watch(addressLineProvider) : (draft.place ?? ''),
      ),
      (context.t('report.review.note'), draft.note.trim().isEmpty ? '—' : draft.note.trim()),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s12, AppSpace.s20, AppSpace.s24),
      children: [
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
                      SizedBox(width: 96, child: AppText(rows[i].$1, color: AppColors.muted)),
                      const SizedBox(width: AppSpace.s12),
                      Expanded(child: AppText(rows[i].$2, style: AppType.rowTitle)),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s20),
        AppText(context.t('report.contact'), style: AppType.rowValue),
        const SizedBox(height: AppSpace.s8),
        SegmentedControl<String>(
          options: {for (final o in options) o.id: context.t(o.labelKey)},
          value: draft.contact,
          onChanged: onContact,
        ),
        const SizedBox(height: AppSpace.s20),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: AppIcon('lock', size: 18, color: AppColors.muted),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: AppText(context.t('report.privacy'), style: AppType.support, color: AppColors.muted),
            ),
          ],
        ),
      ],
    );
  }
}
