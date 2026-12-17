import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

/// Soft round washes of colour behind a page, like light through leaves: the app's light greens and
/// a hint of the route blue. Used behind the first-launch tour and the splash screen. In dark mode
/// the tour has none; with [inDark], deep greens glow faintly on the dark surface instead.
class SoftBackdrop extends StatelessWidget {
  const SoftBackdrop({super.key, this.inDark = false});
  final bool inDark;

  static Widget _wash(Alignment at, double size, Color color) => Align(
    alignment: at,
    child: FractionallySizedBox(
      widthFactor: size,
      heightFactor: size * 0.62,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)])),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.palette.dark;
    if (dark && !inDark) return const SizedBox.shrink();
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: dark
            ? [
                _wash(const Alignment(-1.1, -0.85), 1.5, AppColors.truckPath.withValues(alpha: 0.10)),
                _wash(const Alignment(1.0, -0.2), 1.4, AppColors.goodBg.withValues(alpha: 0.55)),
                _wash(const Alignment(-0.9, 0.75), 1.6, AppColors.accentSoft.withValues(alpha: 0.9)),
                _wash(const Alignment(1.0, 1.05), 1.2, AppColors.good.withValues(alpha: 0.08)),
              ]
            : [
                _wash(const Alignment(-1.1, -0.85), 1.5, AppColors.truckPath.withValues(alpha: 0.16)),
                _wash(const Alignment(1.0, -0.2), 1.4, AppColors.hero.withValues(alpha: 0.38)),
                _wash(const Alignment(-0.9, 0.75), 1.6, AppColors.heroStart.withValues(alpha: 0.75)),
                _wash(const Alignment(1.0, 1.05), 1.2, AppColors.leaf.withValues(alpha: 0.14)),
              ],
      ),
    );
  }
}
