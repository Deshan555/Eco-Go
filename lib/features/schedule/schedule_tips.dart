import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/categories.dart';
import '../../data/models.dart';
import '../../data/providers.dart' show clockProvider;
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../ui/states.dart';
import '../home/providers.dart';
import '../home/sections/tips_section.dart';
import 'simple_schedule.dart' show scheduleDecoOpacity;

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

/// The waste tips that go with each collection.
const _topicOf = {CategoryId.org: 'compost', CategoryId.rec: 'recycle', CategoryId.res: 'sort'};

/// Tips from the user's own schedule, sliding at the top of Schedule: the next collection, this
/// week's collections, what goes in the next bag, and a waste tip for it.
class ScheduleTips extends ConsumerWidget {
  const ScheduleTips({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final now = ref.watch(clockProvider)();
    final todayPlan = ref.watch(todayPlanProvider);
    final next = ref.watch(nextCollectionProvider);
    final week = ref.watch(weekPlanProvider(mondayOf(today)));
    final tips = ref.watch(tipsProvider).value ?? const <Tip>[];
    if (!todayPlan.hasValue || !next.hasValue || !week.hasValue) {
      if (todayPlan.hasError || next.hasError || week.hasError) return const SizedBox.shrink();
      return const Skeleton(height: 150); // as tall as the large card
    }
    // The schedule's own cards, then the day's waste tips, as on Home.
    final title = context.t('home.tips.tip');
    final own = scheduleTipCards(
      context,
      now: now,
      today: todayPlan.value!,
      next: next.value,
      week: week.value!,
      tips: tips,
    );
    final shown = {for (final c in own) c.text};
    return TipSlider(
      large: true,
      artOpacity: scheduleDecoOpacity,
      cards: [
        ...own,
        for (final i in tipsForDay(now, tips.length, dailyTips))
          if (!shown.contains(tips[i].text)) tipCard(tips[i], title),
      ],
    );
  }
}

/// The cards of [ScheduleTips], from the schedule: [today], the [next] collection after today and
/// this [week].
List<TipCardData> scheduleTipCards(
  BuildContext context, {
  required DateTime now,
  required DayPlan today,
  required DayPlan? next,
  required List<DayPlan> week,
  required List<Tip> tips,
}) {
  String label(CategoryId c) => context.t(categories[c]!.labelKey);
  final cards = <TipCardData>[];

  // The next collection: today's while its window is still open, else the next day with one.
  final upcoming = today.category != null && now.isBefore(today.window.end) ? today : next;
  if (upcoming != null) {
    final c = upcoming.category!;
    final days = _day(upcoming.date).difference(_day(now)).inDays;
    final vars = {
      'category': label(c),
      'window': formatWindow(upcoming.window.start, upcoming.window.end),
      'day': formatDayShort(upcoming.date),
    };
    cards.add((
      icon: 'calendar',
      title: context.t('schedule.tips.next'),
      text: context.t(switch (days) {
        <= 0 => 'schedule.tips.next.today',
        1 => 'schedule.tips.next.tomorrow',
        _ => 'schedule.tips.next.later',
      }, vars),
      art: TipArt.calendar,
    ));
  } else {
    cards.add((
      icon: 'calendar',
      title: context.t('schedule.tips.next'),
      text: context.t('schedule.none.body.unknown'),
      art: TipArt.calendar,
    ));
  }

  // This week: how many of each collection, and the days without one.
  final counts = <CategoryId, int>{};
  for (final d in week) {
    if (d.category != null) counts[d.category!] = (counts[d.category!] ?? 0) + 1;
  }
  final rest = week.where((d) => d.category == null).length;
  if (counts.isNotEmpty) {
    final total = counts.values.fold(0, (a, b) => a + b);
    cards.add((
      icon: 'calendar',
      title: context.t('schedule.tips.week'),
      text: [
        context.t(total == 1 ? 'schedule.tips.week.one' : 'schedule.tips.week.body', {
          'count': total,
          'list': [
            for (final c in CategoryId.values)
              if (counts[c] != null) '${counts[c]} ${label(c)}',
          ].join(', '),
        }),
        if (rest > 0) context.t(rest == 1 ? 'schedule.tips.rest.one' : 'schedule.tips.rest', {'count': rest}),
      ].join(' '),
      art: TipArt.breakdown,
    ));
  }

  // What goes in the next bag, and a waste tip for it: the same all day.
  if (upcoming != null) {
    final c = upcoming.category!;
    cards.add((
      icon: 'trash',
      title: context.t('schedule.tips.what', {'category': label(c)}),
      text: context.t(categories[c]!.whatKey),
      art: TipArt.recycling,
    ));
    final matching = tips.where((t) => t.topic == _topicOf[c]).toList();
    if (matching.isNotEmpty) {
      final seed = now.year * 10000 + now.month * 100 + now.day;
      final tip = matching[Random(seed).nextInt(matching.length)];
      cards.add(tipCard(tip, context.t('schedule.tips.tip', {'category': label(c)})));
    }
  }
  return cards;
}
