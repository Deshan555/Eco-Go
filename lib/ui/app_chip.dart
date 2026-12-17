import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'app_text.dart';
import 'pressable.dart';

/// neutral: a chip disc tint. positive: strong green tint. accent: quiet green tint.
/// notice: a change the citizen should know about. onHero: glass, for the hero card.
enum Tone { neutral, positive, accent, notice, info, onHero }

/// Text on every tone is ink (onHero on the hero card), so a status never relies on colour alone.
(Color bg, Color fg) toneColors(Tone tone) => switch (tone) {
  Tone.neutral => (AppColors.chip, AppColors.ink),
  Tone.positive => (AppColors.goodBg, AppColors.ink),
  Tone.accent => (AppColors.accentSoft, AppColors.ink),
  Tone.notice => (AppColors.pastelButter, AppColors.ink),
  Tone.info => (AppColors.pastelSky, AppColors.ink),
  Tone.onHero => (AppColors.heroGlass, AppColors.onHero),
};

/// A short status tag. Not interactive.
class StatusChip extends StatelessWidget {
  const StatusChip({super.key, required this.label, this.tone = Tone.neutral, this.leading});
  final String label;
  final Tone tone;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = toneColors(tone);
    return AnimatedContainer(
      duration: AppMotion.base,
      curve: AppMotion.curve,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s10, vertical: AppSpace.s4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: AppSpace.s6)],
          Flexible(
            child: AppText(label, style: AppType.tag, color: fg, maxLines: 1),
          ),
        ],
      ),
    );
  }
}

/// A selectable pill. Selected: ink fill with onInk. Idle: accentSoft (glass on a tinted card).
class AppChip extends StatelessWidget {
  const AppChip({super.key, required this.label, required this.selected, required this.onTap, this.large = false});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool large;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: label,
    selected: selected,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kHit),
      child: Center(
        widthFactor: 1,
        child: AnimatedContainer(
          duration: AppMotion.base,
          curve: AppMotion.curve,
          padding: EdgeInsets.symmetric(horizontal: large ? AppSpace.s16 : AppSpace.s14, vertical: AppSpace.s8),
          decoration: BoxDecoration(
            color: selected ? AppColors.ink : AppColors.accentSoft,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          // Fill and text colour animate together.
          child: AnimatedDefaultTextStyle(
            duration: AppMotion.base,
            curve: AppMotion.curve,
            style: AppType.rowValue.copyWith(color: selected ? AppColors.onInk : AppColors.ink),
            child: Text(label),
          ),
        ),
      ),
    ),
  );
}
