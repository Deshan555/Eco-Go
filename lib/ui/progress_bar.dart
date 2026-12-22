import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

/// How far the truck is on its way to the citizen's road: one bar that fills up. When it is late, the
/// delay is a stretch in its own colour after the part already done.
class TripBar extends StatefulWidget {
  const TripBar({
    super.key,
    required this.value,
    required this.step,
    required this.label,
    this.onSurface = false,
    this.color = AppColors.accent,
    this.height = 6,
    this.delay = 0,
  });

  static final delayColor = StatusLook.delayed.accent;

  final double value; // 0 at the start of the trip, 1 on the citizen's road

  /// Where the trip is: 1 on route, 2 near, 3 here, 4 done. The phone vibrates once as it becomes 2, and 3.
  final int step;
  final String label; // that step's name, for screen readers
  final Color color; // of the filled part
  final double height;
  final double delay; // how much of the bar the delay takes, 0 to 1; 0 = on time
  final bool onSurface; // drawn on a light sheet instead of the deep green card

  @override
  State<TripBar> createState() => _TripBarState();
}

class _TripBarState extends State<TripBar> {
  @override
  void didUpdateWidget(TripBar old) {
    super.didUpdateWidget(old);
    if (widget.step > old.step && (widget.step == 2 || widget.step == 3)) HapticFeedback.vibrate();
  }

  /// A part of the bar from its left end to [to].
  Widget _part(double to, Color color) => AnimatedFractionallySizedBox(
    duration: MediaQuery.disableAnimationsOf(context) ? AppMotion.reduced : AppMotion.progress,
    curve: AppMotion.curve,
    alignment: Alignment.centerLeft,
    widthFactor: to.clamp(0.0, 1.0),
    heightFactor: 1,
    child: DecoratedBox(
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(AppRadius.pill)),
    ),
  );

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    child: Container(
      height: widget.height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: widget.onSurface ? AppColors.line : AppColors.deepLine,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The delay lies under the part done, and shows past its end.
          if (widget.delay > 0) _part(widget.value + widget.delay, TripBar.delayColor),
          _part(widget.step >= 3 ? 1 : widget.value, widget.color),
        ],
      ),
    ),
  );
}
