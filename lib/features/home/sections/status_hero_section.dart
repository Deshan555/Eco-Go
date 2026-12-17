import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../config/categories.dart';
import '../../../config/home_states.dart';
import '../../../data/providers.dart';
import '../../../data/stores/stores.dart';
import '../../../i18n/strings.dart';
import '../../../lib_util/format.dart';
import '../../../theme/tokens.dart';
import '../../../ui/app_chip.dart' show Tone;
import '../../../ui/states.dart';
import '../../../widgets/cards.dart';
import '../../../widgets/eta_countdown.dart';
import '../../../widgets/status_hero.dart';
import '../../actions.dart';
import '../handover_sheet.dart';
import '../providers.dart';
import '../status.dart';

class StatusHeroSection extends ConsumerWidget {
  const StatusHeroSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(collectionStatusProvider);
    if (async.hasError) {
      return ErrorState(
        title: context.t('state.error.title'),
        body: context.t('state.error.body'),
        retryLabel: context.t('state.retry'),
        onRetry: () => ref
          ..invalidate(todayPlanProvider)
          ..invalidate(tripSetupProvider),
      );
    }
    final s = async.value;
    if (s == null) return const Skeleton(height: 290);

    final cfg = homeStates[s.state]!;
    final setup = ref.watch(tripSetupProvider).value;
    final next = ref.watch(nextCollectionProvider).value;
    String cat(CategoryId? c) => c == null ? '' : context.t(categories[c]!.labelKey);
    final window = formatWindow(s.window.start, s.window.end);
    final staleLive = s.stale && s.state == CollectionState.approaching;

    // Where the truck is, relative to the user's road.
    final roads = setup?.plan.roads ?? const [];
    final current = roads.indexWhere((r) => r.route.id == s.currentRoadId);
    final roadName = current < 0 ? '' : roads[current].route.name;
    final gap = setup == null || current < 0 ? null : setup.userIndex - current;

    final big = staleLive
        ? context.t('home.hero.stale')
        : switch (cfg.hero) {
            HeroValue.windowStart => formatPlanned(s.window.start),
            HeroValue.eta => s.etaMin == null ? '—' : context.t('home.hero.eta', {'min': s.etaMin}),
            HeroValue.passedAt => s.passedAt == null ? '—' : formatTime(s.passedAt!),
            HeroValue.delayStart => formatPlanned(s.delay?.start ?? s.window.end),
            HeroValue.noCollection => context.t('home.hero.none'),
          };
    final params = {
      'category': cat(s.category),
      'window': s.delay == null ? window : formatWindow(s.delay!.start, s.delay!.end),
      'start': formatPlanned(s.window.start),
      'road': roadName,
      'roads': gap ?? 0,
      'time': s.etaAt == null ? '' : formatTime(s.etaAt!),
      'seen': s.lastFixAt == null ? '' : formatTime(s.lastFixAt!),
      'reason': s.delayReasonKey == null ? '' : context.t(s.delayReasonKey!),
      'day': next == null ? '' : formatWeekday(next.date),
      'nextCategory': cat(next?.category),
    };
    final subKey = switch (s.state) {
      CollectionState.approaching when staleLive => 'home.sub.stale',
      CollectionState.approaching when !s.tracked => 'home.sub.untracked',
      CollectionState.approaching when gap == 1 => 'home.sub.approaching.before',
      CollectionState.approaching when gap != null && gap >= 2 && s.etaAt != null => 'home.sub.approaching.far',
      CollectionState.approaching when gap != null && gap <= 0 => 'home.sub.approaching.yours',
      CollectionState.scheduled when !s.tracked => 'home.sub.scheduled.untracked',
      CollectionState.none when next == null => 'home.sub.none.unknown',
      _ => cfg.subKey,
    };

    // While the truck is on its way and reporting, the headline counts down in minutes and seconds.
    final approaching = s.state == CollectionState.approaching;
    final countTo = approaching && !staleLive && s.tracked ? s.etaAt : null;
    final here = approaching && !staleLive && s.tracked && gap != null && gap <= 0;
    final handedOver = ref.watch(
      handoverProvider.select((h) => h?.done == true && h?.date == isoDate(ref.watch(todayProvider))),
    );
    Widget hero(String big) => StatusHero(
      big: big,
      steadyBig: countTo != null,
      category: s.category == null ? null : cat(s.category),
      // The live card: the skyline in place of the road, and no buttons (the card itself opens Track).
      art: approaching ? 'assets/illustrations/colombo_skyline.webp' : 'assets/illustrations/hero_road.webp',
      artTint: approaching ? AppColors.accentLight : null,
      showActions: !approaching,
      lead: context.t(staleLive ? 'home.lead.stale' : cfg.leadKey, params),
      sub: context.t(subKey, params),
      steps: [
        context.t('home.step.route'),
        context.t('home.step.near'),
        context.t('home.step.here'),
        context.t('home.step.done'),
      ],
      // On route once the truck is out, near you one road away, here on your road.
      reached: !(cfg.showProgress && s.tracked)
          ? null
          : gap != null && gap <= 0
          ? 3
          : gap == 1
          ? 2
          : 1,
      primaryLabel: context.t(cfg.primaryKey),
      primaryIcon: cfg.primaryIcon,
      // With the truck at the address and nothing marked yet, the card reopens the hand-over sheet.
      onPrimary: () => here && !handedOver
          ? showHandoverSheet(context, category: cat(s.category))
          : runAction(context, cfg.primaryAction),
      secondaryLabel: context.t(cfg.secondaryKey, params),
      onSecondary: () => runAction(context, cfg.secondaryAction),
      secondaryIcon: switch (cfg.secondaryAction) {
        AppAction.openReminders => 'bell',
        AppAction.goSchedule => 'calendar',
        AppAction.goTrack => 'truck',
        AppAction.goReport || AppAction.startMissedReport => 'flag',
      },
      // The icon follows the truck with the sentence: on its way, one road away, on your road.
      infoIcon: !approaching
          ? 'info'
          : staleLive
          ? 'offline'
          : gap != null && gap <= 0
          ? 'pin'
          : gap == 1
          ? 'truck'
          : 'route',
      // The expected time gets its own slot while the truck is on its way and still reporting.
      sideLabel: context.t('home.hero.estimated'),
      sideValue: countTo == null ? null : formatTime(countTo),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The first time the truck is at the address, the hand-over sheet opens by itself.
        HandoverPrompt(
          here: here,
          category: cat(s.category),
          child: countTo == null
              ? hero(big)
              : EtaCountdown(
                  until: countTo,
                  builder: (context, min, sec) =>
                      hero(context.t('home.hero.countdown', {'min': min, 'sec': sec.toString().padLeft(2, '0')})),
                ),
        ),
        if (!s.tracked) ...[
          const SizedBox(height: AppSpace.s12),
          InfoBanner(icon: 'info', body: context.t('track.unavailable.road'), tone: Tone.neutral),
        ],
      ],
    );
  }
}
