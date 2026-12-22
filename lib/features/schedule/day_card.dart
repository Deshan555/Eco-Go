import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config/categories.dart';
import '../../config/home_states.dart';
import '../../data/models.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_chip.dart';
import '../../ui/app_text.dart';
import '../../ui/controls.dart';
import '../home/providers.dart';
import '../home/sections/tips_section.dart' show TipArt;
import '../home/status.dart';
import 'simple_schedule.dart' show binPicture, scheduleDecoOpacity;
import '../reminders/reminders_sheet.dart';

/// The selected day, on a card like the tips card above it: what is collected as the title with its
/// status beside it, the day and planned window, what belongs in that collection, then the actions.
/// The collection's bin sits soft in the bottom-right corner behind the text, and the card glows
/// softly in the collection's colour from there. A rest day has a soft calendar there instead.
class DayCard extends ConsumerWidget {
  const DayCard({super.key, required this.day, required this.today});
  final DayPlan day;
  final DateTime today;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isToday = sameDay(day.date, today), past = day.date.isBefore(today);
    final status = isToday ? ref.watch(collectionStatusProvider).value : null;
    final cat = day.category == null ? null : categories[day.category]!;
    final next = ref.watch(nextCollectionProvider).value;

    // The corner label: today's mirrors the Home state; past days only say they are over.
    final corner = switch (status?.state) {
      _ when cat == null => isToday ? context.t('schedule.today') : null,
      _ when past => context.t('schedule.status.past'),
      CollectionState.completed => context.t('schedule.status.passed', {
        'time': status!.passedAt == null ? '' : formatTime(status.passedAt!),
      }),
      CollectionState.approaching => context.t('schedule.status.approaching'),
      CollectionState.delayed => context.t(homeStates[CollectionState.delayed]!.chipKey),
      CollectionState.cancelled => context.t(homeStates[CollectionState.cancelled]!.chipKey),
      CollectionState.scheduled => context.t(homeStates[CollectionState.scheduled]!.chipKey),
      _ => isToday ? context.t('schedule.today') : null,
    };
    final delayed = status?.delay;
    final window = delayed != null
        ? context.t('schedule.window.moved', {'window': formatWindow(delayed.start, delayed.end)})
        : formatWindow(day.window.start, day.window.end);
    final dayLine = formatDayLong(day.date);

    // The actions: none on a past day; the reminders bell from today on; Track only on today's
    // collection, while there is a truck to follow.
    final showBell = !past;
    final showTrack = isToday && cat != null && (status?.state.truckOut ?? true);

    final sub = cat == null
        ? (next == null
              ? context.t('schedule.none.body.unknown')
              : context.t('schedule.none.body', {
                  'day': formatDayLong(next.date).split(' ').first,
                  'category': context.t(categories[next.category]!.labelKey),
                }))
        : [context.t(cat.whatKey), if (day.movedHere) context.t('schedule.movedHere')].join(' ');

    final bin = day.category == null ? null : binPicture(day.category!);
    final title = Semantics(
      header: true,
      child: AppText(context.t(cat?.labelKey ?? 'schedule.none.title'), style: AppType.sectionTitle, maxLines: 1),
    );
    // If the line wraps, the window moves down whole, never split at its dash.
    final when = AppText(
      cat == null ? dayLine : '$dayLine · ${window.replaceAll('–', '\u2060–\u2060')}',
      style: AppType.rowValue,
    );

    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: cat == null ? AppColors.surface : null,
        borderRadius: BorderRadius.circular(AppRadius.row),
        // A soft glow of the collection's colour from the bin's corner.
        gradient: cat == null
            ? null
            : LinearGradient(
                begin: Alignment.bottomRight,
                end: Alignment.topLeft,
                colors: [Color.alphaBlend(cat.dot.withValues(alpha: 0.16), AppColors.surface), AppColors.surface],
                stops: const [0, 0.7],
              ),
      ),
      child: Stack(
        children: [
          // The collection's bin, soft, tucked into the bottom-right corner behind the text.
          if (bin != null)
            Positioned(
              right: -14,
              bottom: -12,
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: scheduleDecoOpacity,
                  child: Image.asset(bin, width: _binSize, height: _binSize, fit: BoxFit.contain),
                ),
              ),
            ),
          // A rest day's calendar, soft, tucked into the bottom-right corner behind the text.
          if (bin == null)
            Positioned(
              right: -10,
              bottom: -12,
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: scheduleDecoOpacity,
                  child: Image.asset(TipArt.calendar, width: 132, height: 108, fit: BoxFit.contain),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s18, AppSpace.s16, AppSpace.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: title),
                    if (corner != null) ...[
                      const SizedBox(width: AppSpace.s8),
                      // A long status in large text is cut short; it never runs off the card.
                      ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.6),
                        child: StatusChip(label: corner),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpace.s4),
                when,
                const SizedBox(height: AppSpace.s8),
                AppText(sub, style: AppType.body, color: AppColors.muted),
                if (showBell || showTrack) ...[
                  const SizedBox(height: AppSpace.s16),
                  // Round icon buttons on the left, so the bin in the corner stays in view. Screen
                  // readers speak their labels.
                  Row(
                    children: [
                      if (showBell)
                        CircleButton(
                          label: context.t('action.remind'),
                          onTap: () => showRemindersSheet(context),
                          color: AppColors.ink,
                          size: _action,
                          child: AppIcon('bell', size: _actionIcon, color: AppColors.onInk),
                        ),
                      if (showBell && showTrack)
                        const SizedBox(width: AppSpace.s4), // the touch areas add 8 px around each circle
                      if (showTrack)
                        CircleButton(
                          label: context.t('action.track'),
                          onTap: () => context.go('/track'),
                          color: AppColors.accent,
                          size: _action,
                          child: const AppIcon('truck', size: _actionIcon, color: AppColors.onAccent),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  static const _binSize = 128.0;
  static const _action = 36.0; // the round buttons; each keeps a 44 px touch area
  static const _actionIcon = 18.0;

  /// The bin for a day's collection; a rest day has none.
}
