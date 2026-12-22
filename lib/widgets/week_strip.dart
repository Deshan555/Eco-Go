import 'package:flutter/widgets.dart';

import '../config/categories.dart';
import '../data/models.dart';
import '../i18n/strings.dart';
import '../lib_util/format.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import '../ui/app_text.dart';
import '../ui/pressable.dart';

/// Seven days with a category dot each.
class WeekStrip extends StatelessWidget {
  const WeekStrip({super.key, required this.days, required this.today, required this.onSelect, this.selected});
  final List<DayPlan> days;
  final DateTime today;
  final DateTime? selected; // null (Home): today is filled. Set (Schedule): the selection is filled.
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 0; i < days.length; i++) ...[
        if (i > 0) const SizedBox(width: 6),
        Expanded(
          child: _DayCell(
            day: days[i],
            isToday: sameDay(days[i].date, today),
            past: days[i].date.isBefore(today),
            filled: selected == null ? sameDay(days[i].date, today) : sameDay(days[i].date, selected!),
            onTap: () => onSelect(days[i].date),
          ),
        ),
      ],
    ],
  );
}

/// A whole month in the same capsules, a week to a row under the names of the days. The days of the
/// months beside it are left empty.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.month,
    required this.weeks,
    required this.today,
    required this.selected,
    required this.onSelect,
  });
  final DateTime month; // any day in it
  final List<List<DayPlan>> weeks; // full weeks, Monday to Sunday
  final DateTime today, selected;
  final ValueChanged<DateTime> onSelect;

  Widget _row(List<Widget> cells) => Row(
    children: [
      for (final (i, c) in cells.indexed) ...[if (i > 0) const SizedBox(width: 6), Expanded(child: c)],
    ],
  );

  @override
  Widget build(BuildContext context) => Column(
    children: [
      // Each day says its own name to screen readers.
      ExcludeSemantics(
        child: _row([
          for (final d in weeks.first)
            AppText(
              formatWeekday(d.date),
              style: AppType.caption,
              color: AppColors.muted,
              maxLines: 1,
              align: TextAlign.center,
            ),
        ]),
      ),
      for (final week in weeks) ...[
        const SizedBox(height: 6),
        _row([
          for (final d in week)
            d.date.month != month.month
                ? const SizedBox()
                : _DayCell(
                    day: d,
                    isToday: sameDay(d.date, today),
                    past: d.date.isBefore(today),
                    filled: sameDay(d.date, selected),
                    showWeekday: false,
                    onTap: () => onSelect(d.date),
                  ),
        ]),
      ],
    ],
  );
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.isToday,
    required this.past,
    required this.filled,
    required this.onTap,
    this.showWeekday = true,
  });
  final DayPlan day;
  final bool isToday, past, filled;
  final bool showWeekday; // false in a month, which names the days once at the top
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cat = day.category == null ? null : categories[day.category]!;
    final fg = filled ? AppColors.onInk : (past ? AppColors.muted : AppColors.ink);
    final label = [
      if (isToday) context.t('schedule.today'),
      formatDayLong(day.date),
      context.t(cat?.labelKey ?? 'schedule.none.title'),
    ].join(', ');
    return Pressable(
      onTap: onTap,
      semanticLabel: label,
      selected: filled,
      child: AnimatedContainer(
        duration: AppMotion.base,
        curve: AppMotion.curve,
        padding: EdgeInsets.symmetric(vertical: showWeekday ? AppSpace.s12 : AppSpace.s8),
        decoration: BoxDecoration(
          color: filled
              ? AppColors.ink
              : isToday
              ? AppColors.accentSoft
              : AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Column(
          children: [
            if (showWeekday) ...[
              AppText(
                formatWeekday(day.date),
                style: AppType.caption,
                color: filled ? AppColors.onInk : AppColors.muted,
                maxLines: 1,
              ),
              const SizedBox(height: AppSpace.s4),
            ],
            AppText('${day.date.day}', style: AppType.button, color: fg, maxLines: 1),
            SizedBox(height: showWeekday ? 6 : 2),
            AnimatedContainer(
              duration: AppMotion.base,
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: cat == null
                    ? AppColors.transparent
                    : (filled ? Color.lerp(cat.dot, AppColors.onInk, 0.45) : cat.dot),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The dot + name legend under the strip.
class CategoryLegend extends StatelessWidget {
  const CategoryLegend({super.key});
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 14,
    runSpacing: AppSpace.s4,
    children: [
      for (final c in categories.values)
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CategoryDot(color: c.dot),
            const SizedBox(width: 5),
            Flexible(
              child: AppText(context.t(c.labelKey), style: AppType.caption, color: AppColors.muted),
            ),
          ],
        ),
    ],
  );
}

class CategoryDot extends StatelessWidget {
  const CategoryDot({super.key, required this.color, this.size = 8});
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}
