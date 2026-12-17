import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../config/categories.dart';
import '../../../i18n/strings.dart';
import '../../../lib_util/format.dart';
import '../../../theme/tokens.dart';
import '../../../widgets/cards.dart';
import '../providers.dart';

/// Council notices. In v1 these are the upcoming holiday changes from the schedule.
class NoticesSection extends ConsumerWidget {
  const NoticesSection({super.key, required this.limit, this.gapAfter = 0});
  final int limit;
  final double gapAfter; // space under the last notice, when there is one

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final changes = (ref.watch(holidayChangesProvider).value ?? const []).take(limit).toList();
    if (changes.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < changes.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.s12),
          NoticeCard(
            icon: 'calendar',
            title: context.t(changes[i].titleKey),
            body: context.t('notice.moved', {
              'category': context.t(categories[changes[i].category]!.labelKey),
              'from': formatDayShort(changes[i].date),
              'to': formatDayShort(changes[i].movedTo),
            }),
          ),
        ],
        if (gapAfter > 0) SizedBox(height: gapAfter),
      ],
    );
  }
}
