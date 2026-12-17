import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/providers.dart';
import '../../../data/stores/stores.dart';
import '../../../theme/tokens.dart';
import '../../../widgets/cards.dart';
import '../providers.dart';

/// The user's latest reports. Hidden when there are none.
class MyReportsSection extends ConsumerWidget {
  const MyReportsSection({super.key, required this.limit});
  final int limit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reports = ref.watch(reportsProvider).take(limit).toList();
    if (reports.isEmpty) return const SizedBox.shrink();
    final config = ref.watch(configProvider);
    final today = ref.watch(todayProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < reports.length; i++) ...[
          if (i > 0) const SizedBox(height: AppSpace.s12),
          ReportCard(
            report: reports[i],
            topics: config.topics,
            steps: config.reportSteps,
            today: today,
            onTap: () => context.push('/report/view?ref=${Uri.encodeQueryComponent(reports[i].ref)}'),
          ),
        ],
      ],
    );
  }
}
