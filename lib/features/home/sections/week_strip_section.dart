import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../i18n/strings.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../ui/app_text.dart';
import '../../../ui/pressable.dart';
import '../../../ui/states.dart';
import '../../../widgets/week_strip.dart';
import '../../schedule/providers.dart';
import '../providers.dart';

/// "This week": tap a day to open Schedule on that day.
class WeekStripSection extends ConsumerWidget {
  const WeekStripSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final week = ref.watch(weekPlanProvider(today)).value;
    void open(DateTime? day) {
      ref.read(selectedDayProvider.notifier).select(day);
      context.go('/schedule');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: AppText(context.t('home.week'), style: AppType.sectionTitle, color: AppColors.ink),
                ),
              ),
              Pressable(
                onTap: () => open(null),
                child: SizedBox(
                  height: kHit,
                  child: Center(
                    child: AppText(context.t('home.fullSchedule'), style: AppType.rowValue, color: AppColors.ink),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s4),
        if (week == null)
          const Skeleton(height: 84, radius: AppRadius.row)
        else
          WeekStrip(days: week, today: today, onSelect: open),
        const SizedBox(height: AppSpace.s12),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: AppSpace.s4),
          child: CategoryLegend(),
        ),
      ],
    );
  }
}
