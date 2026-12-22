import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/categories.dart';
import '../../data/models.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_card.dart';
import '../../ui/app_text.dart';
import '../../ui/states.dart';
import '../../widgets/cards.dart';
import '../../widgets/week_strip.dart' show CategoryDot;
import '../home/providers.dart';
import '../home/status.dart';
import '../reminders/reminders_sheet.dart';

/// Schedule in Simple mode: no calendar, only the next collections, one large card each, "Today" and
/// "Tomorrow" in words; then the holiday change and one button for reminders.
class SimpleSchedule extends ConsumerWidget {
  const SimpleSchedule({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final upcoming = ref.watch(upcomingCollectionsProvider);
    final today = ref.watch(todayProvider);
    final status = ref.watch(collectionStatusProvider).value;
    final change = ref.watch(holidayChangesProvider).value?.firstOrNull;
    final days = upcoming.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
          child: SectionLabel(context.t('simple.next')),
        ),
        const SizedBox(height: AppSpace.sectionBottom),
        if (days == null)
          const Skeleton(height: 160)
        else if (days.isEmpty)
          EmptyState(
            illustration: 'no_collection',
            title: context.t('schedule.none.title'),
            body: context.t('schedule.none.body.unknown'),
            compact: true,
          )
        else
          for (final d in days)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpace.cardGap),
              child: _DayCard(day: d, today: today, status: sameDay(d.date, today) ? status : null),
            ),
        if (change != null) ...[
          NoticeCard(
            icon: 'calendar',
            title: context.t('schedule.holiday'),
            body: context.t('schedule.holiday.body', {
              'category': context.t(categories[change.category]!.labelKey),
              'from': formatDayShort(change.date),
              'to': formatDayShort(change.movedTo),
            }),
          ),
          const SizedBox(height: AppSpace.cardGap),
        ],
        const SizedBox(height: AppSpace.s8),
        AppButton(label: context.t('simple.remindAll'), icon: 'bell', onTap: () => showRemindersSheet(context)),
      ],
    );
  }
}

class _DayCard extends StatelessWidget {
  const _DayCard({required this.day, required this.today, this.status});
  final DayPlan day;
  final DateTime today;
  final CollectionStatus? status; // today's, for today's card

  @override
  Widget build(BuildContext context) {
    final cat = categories[day.category]!;
    final tomorrow = sameDay(day.date, today.add(const Duration(days: 1)));
    // "Today · Mon 21 Dec", "Tomorrow · Tue 22 Dec", then "Wednesday 23 December".
    final when = status != null
        ? '${context.t('schedule.today')} · ${formatDayShort(day.date)}'
        : tomorrow
        ? '${context.t('home.hero.tomorrow')} · ${formatDayShort(day.date)}'
        : formatDayLong(day.date);
    // Today's card follows what is happening; the others show the planned time.
    final time = switch (status?.state) {
      CollectionState.cancelled => context.t('home.chip.cancelled'),
      CollectionState.completed => context.t('home.chip.passed'),
      CollectionState.delayed when status!.delay != null => context.t('simple.newTime', {
        'window': formatWindow(status!.delay!.start, status!.delay!.end),
      }),
      _ => formatWindow(day.window.start, day.window.end),
    };
    return AppCard(
      padding: EdgeInsets.zero, // the card clips the picture
      // As on the full Schedule's day card: a soft glow of the collection's colour from the bin's corner,
      // and the bin itself, soft, tucked into that corner behind the text.
      gradient: LinearGradient(
        begin: Alignment.bottomRight,
        end: Alignment.topLeft,
        colors: [Color.alphaBlend(cat.dot.withValues(alpha: 0.16), AppColors.surface), AppColors.surface],
        stops: const [0, 0.7],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -14,
            bottom: -12,
            child: ExcludeSemantics(
              child: Opacity(
                opacity: scheduleDecoOpacity,
                child: Image.asset(binPicture(day.category!), width: 150, height: 150, fit: BoxFit.contain),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpace.s18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(when, style: AppType.rowValue, color: AppColors.muted),
                const SizedBox(height: AppSpace.s4),
                Row(
                  children: [
                    CategoryDot(color: cat.dot, size: 12),
                    const SizedBox(width: AppSpace.s8),
                    Flexible(child: AppText(context.t(cat.labelKey), style: AppType.sheetTitle)),
                  ],
                ),
                const SizedBox(height: AppSpace.s4),
                AppText(time, style: AppType.leadTitle, tabular: true),
                const SizedBox(height: AppSpace.s8),
                AppText(context.t(cat.whatKey), style: AppType.body, color: AppColors.ink), // it runs over the bin
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// How strongly the picture in the corner of a Schedule card shows: only just, so the text comes first.
const scheduleDecoOpacity = 0.1;

/// The bin of each waste type.
String binPicture(CategoryId c) => switch (c) {
  CategoryId.org => 'assets/illustrations/bin_organic.webp',
  CategoryId.rec => 'assets/illustrations/bin_recyclable.webp',
  CategoryId.res => 'assets/illustrations/bin_residual.webp',
};
