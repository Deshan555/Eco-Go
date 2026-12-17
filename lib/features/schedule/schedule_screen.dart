import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/categories.dart';
import '../../data/providers.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_chip.dart';
import '../../ui/app_text.dart';
import '../../ui/states.dart';
import '../../widgets/cards.dart';
import '../../widgets/skyline_backdrop.dart';
import '../../widgets/week_strip.dart';
import '../home/providers.dart';
import 'day_card.dart';
import 'providers.dart';
import 'schedule_tips.dart';
import '../../ui/motion.dart';

class ScheduleScreen extends ConsumerWidget {
  const ScheduleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final selected = ref.watch(selectedDayProvider) ?? today;
    final week = ref.watch(weekPlanProvider(mondayOf(selected)));
    final ward = ref.watch(userWardProvider).value;
    final address = ref.watch(addressLineProvider);
    final change = ref.watch(holidayChangesProvider).value?.firstOrNull;
    void pick(DateTime d) => ref.read(selectedDayProvider.notifier).select(d);

    // The same header as Home, and like Home it stays put while the rest scrolls under it.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          // The bottom gap holds the skyline, which hangs 12 px below the header's text.
          padding: EdgeInsets.fromLTRB(
            AppSpace.page,
            MediaQuery.paddingOf(context).top + AppSpace.pageTop,
            AppSpace.page,
            AppSpace.s12,
          ),
          child: Reveal(
            child: SkylineHeader(
              title: context.t('schedule.title'),
              subtitle: [ward?.name ?? '', address].where((s) => s.isNotEmpty).join(' · '),
            ),
          ),
        ),
        Expanded(
          child: CustomScrollView(
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpace.page,
                  AppSpace.headerGap,
                  AppSpace.page,
                  AppSpace.navClearance,
                ),
                sliver: SliverList.list(
                  children: staggered(start: 1, [
                    // Tips from the user's own schedule: the next collection, this week, what goes
                    // in the bag. They scroll with the page.
                    const ScheduleTips(),
                    const SizedBox(height: AppSpace.s20),
                    // Then the dates: the month, the week, and a strip of its days to pick one.
                    Row(
                      children: [
                        Expanded(child: AppText(formatMonth(selected), style: AppType.sectionTitle)),
                        StatusChip(label: formatWeekRange(mondayOf(selected))),
                      ],
                    ),
                    const SizedBox(height: AppSpace.s12),
                    if (week.hasError)
                      ErrorState(
                        title: context.t('state.error.title'),
                        body: context.t('state.error.body'),
                        retryLabel: context.t('state.retry'),
                        onRetry: () => ref.invalidate(weekPlanProvider),
                      )
                    else if (!week.hasValue) ...[
                      const Skeleton(height: 84),
                      const SizedBox(height: AppSpace.cardGap),
                      const Skeleton(height: 200),
                    ] else ...[
                      WeekStrip(days: week.value!, today: today, selected: selected, onSelect: pick),
                      const SizedBox(height: AppSpace.cardGap),
                      // The selected day's card, then the holiday notice.
                      FluidSwitcher(
                        child: DayCard(
                          key: ValueKey(selected),
                          day: week.value!.firstWhere((d) => sameDay(d.date, selected)),
                          today: today,
                        ),
                      ),
                      if (change != null) ...[
                        const SizedBox(height: AppSpace.cardGap),
                        NoticeCard(
                          icon: 'calendar',
                          title: context.t('schedule.holiday'),
                          body: context.t('schedule.holiday.body', {
                            'category': context.t(categories[change.category]!.labelKey),
                            'from': formatDayShort(change.date),
                            'to': formatDayShort(change.movedTo),
                          }),
                        ),
                      ],
                    ],
                  ]),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
