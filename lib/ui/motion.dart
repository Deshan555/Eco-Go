import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

/// Entrance: the child fades in and rises into place, once, the first time it is built.
/// Give neighbours increasing [index] values to stagger them.
class Reveal extends StatefulWidget {
  const Reveal({super.key, this.index = 0, this.offset = AppMotion.enterRise, required this.child});
  final int index;
  final double offset; // starting distance below the resting position
  final Widget child;

  @override
  State<Reveal> createState() => _RevealState();
}

class _RevealState extends State<Reveal> with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  late final Duration _delay = AppMotion.stagger * widget.index.clamp(0, AppMotion.staggerMax);
  late final _c = AnimationController(vsync: this, duration: _delay + AppMotion.enter);
  late final _t = CurvedAnimation(
    parent: _c,
    curve: Interval(_delay.inMilliseconds / (_delay + AppMotion.enter).inMilliseconds, 1, curve: AppMotion.curve),
  );

  // Kept alive in lists, so scrolling away and back does not replay the entrance.
  @override
  bool get wantKeepAlive => true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c.status != AnimationStatus.dismissed) return;
    MediaQuery.disableAnimationsOf(context) ? _c.value = 1 : _c.forward();
  }

  @override
  void dispose() {
    _t.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return AnimatedBuilder(
      animation: _t,
      child: widget.child,
      builder: (context, child) => _t.isCompleted
          ? child!
          : Opacity(
              opacity: _t.value.clamp(0, 1),
              child: Transform.translate(offset: Offset(0, widget.offset * (1 - _t.value)), child: child),
            ),
    );
  }
}

/// Wraps every child except spacers in a [Reveal], top to bottom.
List<Widget> staggered(List<Widget> children, {int start = 0}) {
  var i = start;
  return [for (final c in children) c is SizedBox && c.child == null ? c : Reveal(index: i++, child: c)];
}

/// Grows into place with a fade. Replays whenever [trigger] changes (a badge count, a state).
class PopIn extends StatelessWidget {
  const PopIn({super.key, this.trigger, this.delay = Duration.zero, required this.child});
  final Object? trigger;
  final Duration delay;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final total = delay + AppMotion.base;
    return TweenAnimationBuilder<double>(
      key: ValueKey(trigger),
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(delay.inMilliseconds / total.inMilliseconds, 1, curve: AppMotion.curve),
      child: child,
      builder: (context, v, child) => Opacity(
        opacity: v.clamp(0, 1),
        child: Transform.scale(scale: 0.7 + 0.3 * v, child: child),
      ),
    );
  }
}

/// Cross-fades to a new child while it rises slightly; the size change is animated too.
/// The child needs a key that changes with its content.
class FluidSwitcher extends StatelessWidget {
  const FluidSwitcher({super.key, required this.child, this.alignment = Alignment.topCenter});
  final Widget child;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return AnimatedSize(
      duration: reduce ? Duration.zero : AppMotion.base,
      curve: AppMotion.curve,
      alignment: alignment,
      child: AnimatedSwitcher(
        duration: reduce ? AppMotion.reduced : AppMotion.base,
        switchInCurve: AppMotion.curve,
        switchOutCurve: AppMotion.curve,
        layoutBuilder: (current, previous) => Stack(alignment: alignment, children: [...previous, ?current]),
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: reduce
              ? child
              : SlideTransition(
                  position: Tween(begin: const Offset(0, 0.05), end: Offset.zero).animate(animation),
                  child: child,
                ),
        ),
        child: child,
      ),
    );
  }
}

/// Colour that eases to its new value: tab icons and labels.
class FluidColor extends StatelessWidget {
  const FluidColor({super.key, required this.color, required this.builder});
  final Color color;
  final Widget Function(Color color) builder;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Color?>(
    tween: ColorTween(end: color),
    duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.base,
    builder: (context, c, _) => builder(c ?? color),
  );
}
