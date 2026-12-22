import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../../config/categories.dart';
import '../../data/providers.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_card.dart';
import '../../ui/app_chip.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_text.dart';
import '../../ui/states.dart';
import '../../widgets/eta_countdown.dart';
import '../../widgets/road_line.dart';
import '../../widgets/status_hero.dart';
import '../home/providers.dart';
import '../home/sections/road_line_section.dart' show roadLineProvider;
import '../home/status.dart';
import '../reminders/reminders_sheet.dart';

/// The draggable trip sheet, opened from the trip card. It rises from where the card was to half
/// the screen; dragged down past [closeBelow] it calls [onClosed], and the card comes back. Sizes
/// are fractions of the screen height.
class TripSheet extends StatefulWidget {
  const TripSheet({super.key, required this.builder, required this.onClosed});
  final Widget Function(ScrollController scroll) builder;
  final VoidCallback onClosed;

  /// Where the map's own area ends: the part of the screen below it is the card's, or the sheet's.
  static const peek = 0.28;
  static const half = 0.56, full = 0.88;
  static const closeBelow = 0.12;
  static const _from = 0.3; // about where the card's top was, so the sheet grows out of it

  @override
  State<TripSheet> createState() => _TripSheetState();
}

class _TripSheetState extends State<TripSheet> {
  final _size = DraggableScrollableController();
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _size.addListener(_onSize);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_size.isAttached) return;
      final reduce = MediaQuery.disableAnimationsOf(context);
      reduce
          ? _size.jumpTo(TripSheet.half)
          : _size.animateTo(TripSheet.half, duration: AppMotion.screen, curve: AppMotion.curve);
    });
  }

  void _onSize() {
    if (_closed || !_size.isAttached || _size.size > TripSheet.closeBelow) return;
    _closed = true;
    widget.onClosed();
  }

  @override
  void dispose() {
    _size.removeListener(_onSize);
    _size.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
    controller: _size,
    initialChildSize: TripSheet._from,
    minChildSize: 0,
    maxChildSize: TripSheet.full,
    snap: true,
    snapSizes: const [TripSheet.half],
    snapAnimationDuration: AppMotion.screen,
    builder: (context, scroll) => DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
        boxShadow: AppShadows.onMap,
      ),
      child: widget.builder(scroll),
    ),
  );
}

class TripSheetContent extends ConsumerWidget {
  const TripSheetContent({super.key, required this.scroll, required this.follow, required this.onFollow});
  final ScrollController scroll;
  final bool follow;
  final VoidCallback onFollow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(collectionStatusProvider).value;
    final setup = ref.watch(tripSetupProvider).value;
    final roads = ref.watch(roadLineProvider);
    final live = status?.live ?? false, stale = status?.stale ?? false;
    final cat = status?.category == null ? null : categories[status!.category]!;
    final seen = status?.lastFixAt;
    final ago = seen == null ? 0 : ref.watch(clockProvider)().difference(seen).inMinutes;

    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s10, AppSpace.page, AppSpace.navClearance),
      children: [
        const Center(child: SheetGrabber()),
        const SizedBox(height: AppSpace.s12),
        Row(
          children: [
            StatusChip(
              label: context.t(live ? 'track.live' : 'track.offline'),
              tone: live ? Tone.positive : Tone.neutral,
              leading: Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: live ? AppColors.leaf : AppColors.faint, shape: BoxShape.circle),
              ),
            ),
            const SizedBox(width: AppSpace.s8),
            Expanded(
              child: AppText(
                stale
                    ? context.t('track.lastSeen', {'time': formatTime(seen!), 'min': ago})
                    : context.t(live ? 'track.updated' : 'track.waiting'),
                style: AppType.caption,
                color: AppColors.muted,
                align: TextAlign.right,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.s12),
        // The answer, as on Home's status card, written straight on the sheet so the map stays the focus.
        if (status == null)
          const Skeleton(height: 220)
        else
          _TripHero(status: status, setup: setup, minutesAgo: ago, follow: follow, onFollow: onFollow),
        const SizedBox(height: AppSpace.cardGap),
        _TruckCard(
          title: cat == null
              ? context.t('track.title.none')
              : context.t('track.title', {'category': context.t(cat.labelKey)}),
          line: setup?.plan.trip.vehicle.line,
        ),
        if (roads.isNotEmpty) ...[
          const SizedBox(height: AppSpace.sectionTop),
          SectionLabel(context.t('track.roads')),
          const SizedBox(height: AppSpace.sectionBottom),
          AppCard(
            padding: const EdgeInsets.all(AppSpace.s8),
            child: RoadLine(
              roads: roads,
              live: live || status?.state == CollectionState.completed,
              etaMin: status?.etaMin,
            ),
          ),
        ],
        const SizedBox(height: AppSpace.s16),
        AppText(context.t('track.disclaimer'), style: AppType.caption, color: AppColors.muted),
      ],
    );
  }
}

/// How many of the trip's steps (on route, near you, here) the truck has reached: on route once it
/// is out, near you one road away, here on the citizen's road. A late truck is still on route. Null
/// before it is out and reporting, when it is cancelled, or once it has passed: the bar is not shown then.
int? tripStepsReached(CollectionStatus s, TripSetup? setup) {
  final tracked = setup?.tracked ?? false;
  final onWay = s.state == CollectionState.approaching && tracked && !s.stale && s.etaAt != null;
  if (tracked && s.state == CollectionState.delayed) return 1;
  if (!onWay) return null;
  final roads = setup!.plan.roads;
  final current = roads.indexWhere((r) => r.route.id == s.currentRoadId);
  final gap = current < 0 ? null : setup.userIndex - current;
  return gap != null && gap <= 0
      ? 3
      : gap == 1
      ? 2
      : 1;
}

/// How much of the trip's bar the delay takes: its share of the time from the first planned start to the
/// end of the new window, on the way that is left. 0 when the truck is not late.
double tripDelayShare(CollectionStatus s) {
  final delay = s.delay;
  if (s.state != CollectionState.delayed || delay == null) return 0;
  final all = delay.end.difference(s.window.start).inSeconds;
  if (all <= 0) return 0;
  return (1 - s.progress) * (delay.start.difference(s.window.start).inSeconds / all).clamp(0.0, 1.0);
}

/// The stretch of the trip's path that the delay takes, for the map: the same one as on the bar
/// ([tripDelayShare]), on the way to the citizen's road. Empty when the truck is not late.
List<LatLng> tripDelayPath(CollectionStatus? s, TripSetup? setup) {
  if (s == null || setup == null || !setup.tracked) return const [];
  final share = tripDelayShare(s);
  if (share <= 0) return const [];
  final target = setup.userStartM!;
  return setup.plan.section(s.progress * target, (s.progress + share) * target);
}

/// What the trip's bar says to screen readers: the step reached, or that the truck is late.
String tripBarLabel(BuildContext context, CollectionStatus s, int? reached) => reached == null
    ? ''
    : s.state == CollectionState.delayed
    ? context.t('home.chip.delayed')
    : tripStepLabels(context)[reached - 1];

/// The names of the trip's steps, in order.
List<String> tripStepLabels(BuildContext context) => [
  context.t('home.step.route'),
  context.t('home.step.near'),
  context.t('home.step.here'),
  context.t('home.step.done'),
];

/// Home's status content, without its card, with Track's words: the countdown while the truck is on its way, otherwise
/// what is known, then the two things to do here: follow the truck, and set a reminder.
class _TripHero extends ConsumerWidget {
  const _TripHero({
    required this.status,
    required this.setup,
    required this.minutesAgo,
    required this.follow,
    required this.onFollow,
  });
  final CollectionStatus status;
  final TripSetup? setup;
  final int minutesAgo;
  final bool follow;
  final VoidCallback onFollow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = status;
    final tracked = setup?.tracked ?? false;
    final window = formatWindow(s.window.start, s.window.end);

    // Where the truck is, relative to the user's road.
    final roads = setup?.plan.roads ?? const [];
    final current = roads.indexWhere((r) => r.route.id == s.currentRoadId);
    final gap = setup == null || !tracked || current < 0 ? null : setup!.userIndex - current;
    final onWay = s.state == CollectionState.approaching && tracked && !s.stale && s.etaAt != null;
    final near = {
      'road': current < 0 ? '' : roads[current].route.name,
      'roads': gap ?? 0,
      'time': s.etaAt == null ? '' : formatTime(s.etaAt!),
    };

    final (String big, String lead, String sub, String icon) = switch (s.state) {
      CollectionState.none => (
        context.t('home.hero.none'),
        context.t('track.none.title'),
        context.t('track.none.body'),
        'calendar',
      ),
      CollectionState.cancelled => (
        context.t('home.chip.cancelled'),
        context.t('home.lead.cancelled'),
        context.t('track.cancelled.body'),
        'ban',
      ),
      _ when !tracked => (
        formatPlanned(s.window.start),
        context.t('track.unavailable.title'),
        context.t('track.unavailable.road'),
        'info',
      ),
      _ when s.stale => (
        context.t('home.hero.stale'),
        context.t('home.lead.stale'),
        context.t('track.stale.body', {'min': minutesAgo}),
        'offline',
      ),
      CollectionState.completed => (
        s.passedAt == null ? '—' : formatTime(s.passedAt!),
        context.t('home.lead.completed'),
        context.t('home.sub.completed'),
        'checkCircle',
      ),
      CollectionState.delayed => (
        formatPlanned(s.delay?.start ?? s.window.end),
        context.t('home.lead.delayed', {
          'window': s.delay == null ? window : formatWindow(s.delay!.start, s.delay!.end),
        }),
        context.t('track.delayed.body'),
        'alert',
      ),
      CollectionState.approaching when onWay => (
        context.t('home.hero.eta', {'min': s.etaMin ?? 0}),
        context.t('home.lead.approaching'),
        context.t(
          gap != null && gap <= 0
              ? 'home.sub.approaching.yours'
              : gap == 1
              ? 'home.sub.approaching.before'
              : gap != null
              ? 'home.sub.approaching.far'
              : 'home.sub.approaching',
          near,
        ),
        gap != null && gap <= 0
            ? 'pin'
            : gap == 1
            ? 'truck'
            : 'route',
      ),
      _ => (
        formatPlanned(s.window.start),
        context.t('track.notStarted.title'),
        context.t('track.notStarted.body', {'window': window}),
        'clock',
      ),
    };

    final reached = tripStepsReached(s, setup);
    Widget hero(String big) => StatusHero(
      flat: true,
      big: big,
      steadyBig: onWay,
      category: s.category == null ? null : context.t(categories[s.category]!.labelKey),
      lead: lead,
      sub: sub,
      infoIcon: icon,
      progress: s.progress,
      delay: tripDelayShare(s),
      stepLabel: tripBarLabel(context, s, reached),
      reached: reached,
      sideLabel: context.t('home.hero.estimated'),
      sideValue: onWay ? formatTime(s.etaAt!) : null,
      primaryLabel: context.t(follow ? 'track.following' : 'track.follow'),
      primaryIcon: 'navigate',
      primaryArrow: false,
      onPrimary: onFollow,
      secondaryLabel: context.t('action.notify'),
      secondaryIcon: 'bell',
      onSecondary: () => showRemindersSheet(context),
    );

    return onWay
        ? EtaCountdown(
            until: s.etaAt!,
            builder: (context, min, sec) =>
                hero(context.t('home.hero.countdown', {'min': min, 'sec': sec.toString().padLeft(2, '0')})),
          )
        : hero(big);
  }
}

/// Which truck this is, as a row on a card: its waste type, then the contractor and vehicle.
class _TruckCard extends StatelessWidget {
  const _TruckCard({required this.title, required this.line});
  final String title;
  final String? line;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(AppSpace.s14),
    child: Row(
      children: [
        Container(
          width: AppSize.iconCircle,
          height: AppSize.iconCircle,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: AppColors.accentSoft, shape: BoxShape.circle),
          child: AppIcon('truck', color: AppColors.ink),
        ),
        const SizedBox(width: AppSpace.s12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: AppText(title, style: AppType.rowTitle, color: AppColors.ink),
              ),
              if (line != null) AppText(line!, style: AppType.support, color: AppColors.muted),
            ],
          ),
        ),
      ],
    ),
  );
}
