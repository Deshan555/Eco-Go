import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'app_text.dart';
import 'pressable.dart';

/// 50 x 30 with a 24 px thumb. On: ink track, onInk thumb. Off: faint track, white thumb.
class AppSwitch extends StatelessWidget {
  const AppSwitch({super.key, required this.value});
  final bool value;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: AppMotion.base,
    curve: AppMotion.curve,
    width: 50,
    height: 30,
    padding: const EdgeInsets.all(3),
    decoration: BoxDecoration(
      color: value ? AppColors.ink : AppColors.faint,
      borderRadius: BorderRadius.circular(AppRadius.pill),
    ),
    child: AnimatedAlign(
      duration: AppMotion.base,
      curve: AppMotion.curve,
      alignment: value ? Alignment.centerRight : Alignment.centerLeft,
      child: AnimatedContainer(
        duration: AppMotion.base,
        width: 24,
        height: 24,
        decoration: BoxDecoration(color: value ? AppColors.onInk : AppColors.raised, shape: BoxShape.circle),
      ),
    ),
  );
}

/// "Seg": one ink thumb sliding under equally sized options, 46 px tall, fully rounded.
class SegmentedControl<T> extends StatelessWidget {
  const SegmentedControl({super.key, required this.options, required this.value, required this.onChanged});

  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final keys = options.keys.toList();
    final index = keys.indexOf(value).clamp(0, keys.length - 1);
    final x = keys.length == 1 ? 0.0 : -1 + 2 * index / (keys.length - 1);
    final motion = MediaQuery.disableAnimationsOf(context) ? AppMotion.reduced : AppMotion.base;
    return Container(
      height: AppSize.segHeight,
      padding: const EdgeInsets.all(AppSpace.s4),
      decoration: BoxDecoration(color: AppColors.chip, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: motion,
            curve: AppMotion.curve,
            alignment: Alignment(x, 0),
            child: FractionallySizedBox(
              widthFactor: 1 / keys.length,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: AppColors.ink,
                  borderRadius: const BorderRadius.all(Radius.circular(AppRadius.pill)),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final k in keys)
                Expanded(
                  child: Pressable(
                    onTap: () => onChanged(k),
                    semanticLabel: options[k],
                    selected: k == value,
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: motion,
                        curve: AppMotion.curve,
                        style: AppType.rowValue.copyWith(color: k == value ? AppColors.onInk : AppColors.ink),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        child: Text(options[k]!),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Step segments that fill as the flow advances.
class SegmentProgress extends StatelessWidget {
  const SegmentProgress({super.key, required this.count, required this.current});
  final int count, current;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (var i = 1; i <= count; i++) ...[
        if (i > 1) const SizedBox(width: AppSpace.s6),
        Expanded(
          child: AnimatedContainer(
            duration: AppMotion.base,
            curve: AppMotion.curve,
            height: 4,
            decoration: BoxDecoration(
              color: i <= current ? AppColors.ink : AppColors.done,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
        ),
      ],
    ],
  );
}

/// "RoundButton": the 42 px round action button. `surface` in a header, `glass` with a shadow over the map.
class CircleButton extends StatelessWidget {
  const CircleButton({
    super.key,
    required this.child,
    required this.onTap,
    required this.label,
    this.color,
    this.size = AppSize.roundButton,
    this.shadow,
  });
  final Widget child;
  final VoidCallback? onTap;
  final String label; // spoken label and tooltip
  final Color? color; // surface when not given
  final double size;
  final List<BoxShadow>? shadow;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: label,
    child: SizedBox(
      width: size < kHit ? kHit : size,
      height: size < kHit ? kHit : size,
      child: Center(
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(color: color ?? AppColors.surface, shape: BoxShape.circle, boxShadow: shadow),
          child: child,
        ),
      ),
    ),
  );
}

/// A screen header: the page title, an optional second line, and at most one round action on the right.
/// There is no back arrow or close button; the phone's own Back leaves the screen.
class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.action});
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(header: true, child: AppText(title, style: AppType.pageTitle, maxLines: 2)),
            if (subtitle != null && subtitle!.isNotEmpty)
              AppText(subtitle!, style: AppType.support, color: AppColors.muted, maxLines: 2),
          ],
        ),
      ),
      if (action != null) ...[const SizedBox(width: AppSpace.s12), action!],
    ],
  );
}
