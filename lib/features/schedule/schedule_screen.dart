import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/categories.dart';
import '../../data/providers.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_chip.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_text.dart';
import '../../ui/controls.dart';
import '../../ui/states.dart';
import '../../widgets/cards.dart';
import '../../widgets/skyline_backdrop.dart';
import '../../widgets/week_strip.dart';
import '../home/providers.dart';
import 'day_card.dart';
import 'providers.dart';
import 'schedule_tips.dart';
import 'simple_schedule.dart';
import '../../data/stores/stores.dart';
import '../../ui/motion.dart';

class ScheduleScreen extends ConsumerWidget {
  const ScheduleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final selected = ref.watch(selectedDayProvider) ?? today;
    final month = DateTime(selected.year, selected.month);
    // The week, or the whole month when the citizen chose that in Profile.
    final monthly = ref.watch(settingsProvider.select((s) => s.monthSchedule));
    final weeks = monthly
        ? ref.watch(monthPlanProvider(month))
        : ref.watch(weekPlanProvider(mondayOf(selected))).whenData((w) => [w]);
    final ward = ref.watch(userWardProvider).value;
    final address = ref.watch(addressLineProvider);
    final change = ref.watch(holidayChangesProvider).value?.firstOrNull;
    final simple = ref.watch(settingsProvider.select((s) => s.simpleMode));
    void pick(DateTime? d) => ref.read(selectedDayProvider.notifier).select(d);
    // Another month opens on its first day, this one on today.
    void turn(int by) {
      final to = DateTime(month.year, month.month + by);
      pick(to.year == today.year && to.month == today.month ? null : to);
    }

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
                padding: EdgeInsets.fromLTRB(
                  AppSpace.page,
                  AppSpace.headerGap,
                  AppSpace.page,
                  AppSpace.navClearance + (simple ? AppSpace.s18 : 0), // the bar is taller with its names
                ),
                sliver: SliverList.list(
                  children: staggered(start: 1, [
                    if (simple)
                      const SimpleSchedule()
                    else ...[
                      // Tips from the user's own schedule: the next collection, this week, what goes
                      // in the bag. They scroll with the page.
                      const ScheduleTips(),
                      const SizedBox(height: AppSpace.s20),
                      // Then the dates: the month, the week and a strip of its days to pick one; or, by choice,
                      // all the month's days, with arrows to the months beside it.
                      Row(
                        children: [
                          Expanded(child: AppText(formatMonth(selected), style: AppType.sectionTitle)),
                          if (!monthly) StatusChip(label: formatWeekRange(mondayOf(selected))),
                          if (monthly)
                            for (final (icon, key, by) in const [
                              ('back', 'schedule.month.prev', -1),
                              ('forward', 'schedule.month.next', 1),
                            ])
                              CircleButton(
                                label: context.t(key),
                                onTap: () => turn(by),
                                color: AppColors.surface,
                                size: 36,
                                child: AppIcon(icon, size: 18),
                              ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.s12),
                      if (weeks.hasError)
                        ErrorState(
                          title: context.t('state.error.title'),
                          body: context.t('state.error.body'),
                          retryLabel: context.t('state.retry'),
                          onRetry: () => ref
                            ..invalidate(weekPlanProvider)
                            ..invalidate(monthPlanProvider),
                        )
                      else if (!weeks.hasValue) ...[
                        Skeleton(height: monthly ? 300 : 84),
                        const SizedBox(height: AppSpace.cardGap),
                        const Skeleton(height: 200),
                      ] else ...[
                        if (!monthly) ...[
                          WeekStrip(days: weeks.value!.first, today: today, selected: selected, onSelect: pick),
                          const SizedBox(height: AppSpace.cardGap),
                        ] else ...[
                          FluidSwitcher(
                            child: MonthGrid(
                              key: ValueKey(month),
                              month: month,
                              weeks: weeks.value!,
                              today: today,
                              selected: selected,
                              onSelect: pick,
                            ),
                          ),
                          const SizedBox(height: AppSpace.s12),
                          const CategoryLegend(),
                          const SizedBox(height: AppSpace.s14),
                        ],
                        // The selected day's card, then the holiday notice.
                        FluidSwitcher(
                          child: DayCard(
                            key: ValueKey(selected),
                            day: weeks.value!.expand((w) => w).firstWhere((d) => sameDay(d.date, selected)),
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
