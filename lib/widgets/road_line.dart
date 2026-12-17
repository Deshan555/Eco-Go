import 'package:flutter/widgets.dart';

import '../features/home/road_line_model.dart';
import '../i18n/strings.dart';
import '../lib_util/format.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import '../ui/app_text.dart';

/// The trip as a vertical line of roads: passed, the truck's road, yours, and those ahead.
class RoadLine extends StatelessWidget {
  const RoadLine({super.key, required this.roads, required this.live, this.etaMin});
  final List<RoadLineItem> roads;
  final bool live; // false = GPS stale: times are hidden and the line turns grey
  final int? etaMin;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var i = 0; i < roads.length; i++)
        _RoadRow(
          road: roads[i],
          live: live,
          etaMin: etaMin,
          first: i == 0,
          last: i == roads.length - 1,
          prevPassed: i > 0 && roads[i - 1].phase == RoadPhase.passed,
        ),
    ],
  );
}

class _RoadRow extends StatelessWidget {
  const _RoadRow({
    required this.road,
    required this.live,
    required this.etaMin,
    required this.first,
    required this.last,
    required this.prevPassed,
  });
  final RoadLineItem road;
  final bool live, first, last, prevPassed;
  final int? etaMin;

  @override
  Widget build(BuildContext context) {
    final r = road, at = r.at;
    final passed = r.phase == RoadPhase.passed, now = r.phase == RoadPhase.now;
    final aheadC = live ? AppColors.ink : AppColors.done;
    final time = passed
        ? (at == null ? '—' : formatTimeBare(at))
        : now
        ? (live ? context.t('road.now') : (at == null ? '—' : formatTimeBare(at)))
        : (live && at != null ? formatTimeBare(at) : '—');
    final note = switch ((r.phase, r.yours)) {
      (RoadPhase.passed, true) => context.t('road.yours.passed'),
      (RoadPhase.passed, false) => context.t('road.passed'),
      (RoadPhase.now, true) => context.t(live ? 'road.yours.here' : 'road.yours.lastSeen'),
      (RoadPhase.now, false) => context.t(live ? 'road.here' : 'road.lastSeen'),
      (RoadPhase.ahead, true) =>
        live && etaMin != null ? context.t('road.yours.eta', {'min': etaMin}) : context.t('road.yours.paused'),
      (RoadPhase.ahead, false) => context.t(live ? 'road.estimated' : 'road.planned'),
    };
    return Semantics(
      container: true,
      label: '${r.name}. $note. $time',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        decoration: BoxDecoration(
          color: r.yours ? AppColors.accentSoft : AppColors.transparent,
          borderRadius: BorderRadius.circular(AppRadius.row),
        ),
        child: IntrinsicHeight(
          child: Row(
            children: [
              SizedBox(
                width: 54,
                // "Now" in Tamil is wider than a time: it shrinks to stay on one line.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: AppText(
                    time,
                    style: AppType.support,
                    align: TextAlign.right,
                    tabular: true,
                    maxLines: 1,
                    color: passed ? AppColors.muted : AppColors.ink,
                  ),
                ),
              ),
              SizedBox(
                width: 44,
                child: _Rail(
                  top: first ? null : (passed || now || prevPassed ? AppColors.done : aheadC),
                  bottom: last ? null : (passed ? AppColors.done : aheadC),
                  dot: _Dot(road: r, live: live, aheadC: aheadC),
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(AppSpace.s4, 6, AppSpace.s8, 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AppText(
                        r.name,
                        style: now
                            ? AppType.rowTitleLive
                            : (r.yours ? AppType.rowTitle : AppType.body), // 600 only where the truck is
                        color: passed ? AppColors.muted : AppColors.ink,
                      ),
                      AppText(note, style: AppType.support, color: r.yours ? AppColors.ink : AppColors.muted),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.top, required this.bottom, required this.dot});
  final Color? top, bottom;
  final Widget dot;

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      Column(
        children: [
          Expanded(
            child: SizedBox(width: 3, child: ColoredBox(color: top ?? AppColors.transparent)),
          ),
          Expanded(
            child: SizedBox(width: 3, child: ColoredBox(color: bottom ?? AppColors.transparent)),
          ),
        ],
      ),
      dot,
    ],
  );
}

class _Dot extends StatelessWidget {
  const _Dot({required this.road, required this.live, required this.aheadC});
  final RoadLineItem road;
  final bool live;
  final Color aheadC;

  @override
  Widget build(BuildContext context) {
    final now = road.phase == RoadPhase.now, passed = road.phase == RoadPhase.passed;
    final size = now ? 18.0 : (road.yours ? 16.0 : 12.0);
    // The truck's road is a red dot that blinks while the truck is reporting; the citizen's place is
    // good, a passed road is done. Each has a white ring.
    final fill = now
        ? (live ? AppColors.danger : AppColors.done)
        : passed
        ? AppColors.done
        : road.yours
        ? AppColors.good
        : aheadC;
    final dot = AnimatedContainer(
      duration: AppMotion.base,
      curve: AppMotion.curve,
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: fill,
        border: Border.all(color: now ? AppColors.onLeaf : AppColors.raised, width: now ? 3 : 2),
        boxShadow: now ? AppShadows.marker : null,
      ),
    );
    if (!(now && live)) return dot;
    // Only the red blinks: the white ring stays solid, so the line never shows through it.
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.onLeaf, boxShadow: AppShadows.marker),
      child: _Blink(
        child: Container(
          width: size - 6,
          height: size - 6,
          decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.danger),
        ),
      ),
    );
  }
}

/// Fades its child out and in, over and over. With Reduce motion on, the child just stays.
class _Blink extends StatefulWidget {
  const _Blink({required this.child});
  final Widget child;
  @override
  State<_Blink> createState() => _BlinkState();
}

class _BlinkState extends State<_Blink> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _c
        ..stop()
        ..value = 0;
    } else if (!_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: Tween(begin: 1.0, end: 0.25).animate(_c), child: widget.child);
}
