import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'app_icon.dart';
import 'app_text.dart';

/// The status card's live tracker: named steps on one line. A step that has been reached is a green
/// disc with a tick and the line up to it is green; the steps still to come are rings.
class StepTracker extends StatefulWidget {
  const StepTracker({
    super.key,
    required this.labels,
    required this.reached,
    this.vibrateAt = const {},
    this.onSurface = false,
  });
  final List<String> labels;
  final int reached; // how many steps, from the first, have been reached
  final bool onSurface; // drawn on a light sheet instead of the deep green card

  /// Step counts that make the phone vibrate once, at the moment the tracker advances to them.
  final Set<int> vibrateAt;

  @override
  State<StepTracker> createState() => _StepTrackerState();
}

class _StepTrackerState extends State<StepTracker> {
  List<String> get labels => widget.labels;
  int get reached => widget.reached;

  @override
  void didUpdateWidget(StepTracker old) {
    super.didUpdateWidget(old);
    if (reached > old.reached && widget.vibrateAt.contains(reached)) HapticFeedback.vibrate();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: [
      for (final (i, l) in labels.indexed)
        if (i < reached) l,
    ].join(', '),
    child: ExcludeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (i, label) in labels.indexed)
            Expanded(
              child: Column(
                children: [
                  Row(
                    children: [
                      // The line arrives lit when this step is reached, and leaves lit when the next one is.
                      Expanded(
                        child: _Line(show: i > 0, lit: i < reached, onSurface: widget.onSurface),
                      ),
                      _Dot(done: i < reached, onSurface: widget.onSurface),
                      Expanded(
                        child: _Line(show: i < labels.length - 1, lit: i + 1 < reached, onSurface: widget.onSurface),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpace.s6),
                  AppText(
                    label,
                    style: AppType.tag,
                    color: widget.onSurface
                        ? (i < reached ? AppColors.ink : AppColors.muted)
                        : (i < reached ? AppColors.onDeep : AppColors.onDeepMuted),
                    align: TextAlign.center,
                    maxLines: 2,
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}

class _Line extends StatelessWidget {
  const _Line({required this.show, required this.lit, required this.onSurface});
  final bool show, lit, onSurface;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: MediaQuery.disableAnimationsOf(context) ? AppMotion.reduced : AppMotion.base,
    height: 3,
    color: !show
        ? AppColors.transparent
        : lit
        ? AppColors.accent
        : onSurface
        ? AppColors.line
        : AppColors.deepLine,
  );
}

class _Dot extends StatelessWidget {
  const _Dot({required this.done, required this.onSurface});
  final bool done, onSurface;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: MediaQuery.disableAnimationsOf(context) ? AppMotion.reduced : AppMotion.base,
    width: 28,
    height: 28,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: done ? AppColors.accent : (onSurface ? AppColors.surface : AppColors.deep),
      shape: BoxShape.circle,
      border: Border.all(color: done ? AppColors.accent : (onSurface ? AppColors.line : AppColors.deepLine), width: 2),
    ),
    child: done ? const AppIcon('check', size: 16, color: AppColors.onAccent) : null,
  );
}
