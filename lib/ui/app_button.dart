import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'app_icon.dart';
import 'app_text.dart';
import 'pressable.dart';

/// primary: ink fill with onInk, the one main action. hero: a glass chip on the hero card.
/// deep / deepQuiet: the main and the second action on the deep green panel. soft: quiet green tint. quiet: a `surface` pill for a secondary action on the page. ghost / danger: text only.
enum ButtonVariant { primary, hero, deep, deepQuiet, soft, quiet, ghost, danger }

/// Always fully rounded. A filled button is full width and 56 px tall.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onTap,
    this.variant = ButtonVariant.primary,
    this.icon,
    this.height = AppSize.buttonHeight,
    this.haptic,
  });

  final String label;
  final VoidCallback? onTap;
  final ButtonVariant variant;
  final String? icon;
  final double height;
  final bool? haptic; // a light tap on press; by default only the primary button gives one

  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (variant) {
      ButtonVariant.primary => (AppColors.ink, AppColors.onInk),
      ButtonVariant.hero => (AppColors.heroGlass, AppColors.onHero),
      ButtonVariant.deep => (AppColors.onDeep, AppColors.deep),
      ButtonVariant.deepQuiet => (AppColors.deepGlass, AppColors.onDeep),
      ButtonVariant.soft => (AppColors.accentSoft, AppColors.ink),
      ButtonVariant.quiet => (AppColors.surface, AppColors.ink),
      ButtonVariant.ghost => (AppColors.transparent, AppColors.ink),
      ButtonVariant.danger => (AppColors.transparent, AppColors.danger),
    };
    return Pressable(
      onTap: onTap,
      haptic: haptic ?? (variant == ButtonVariant.primary || variant == ButtonVariant.deep),
      semanticLabel: label,
      child: Opacity(
        opacity: onTap == null ? 0.5 : 1, // disabled: the whole control at 50%
        child: AnimatedContainer(
          duration: AppMotion.base,
          curve: AppMotion.curve,
          constraints: BoxConstraints(minHeight: height),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s18, vertical: AppSpace.s8),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: variant == ButtonVariant.deepQuiet ? Border.all(color: AppColors.deepLine) : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[AppIcon(icon!, color: fg), const SizedBox(width: AppSpace.s8)],
              Flexible(
                child: AppText(label, style: AppType.button, color: fg, maxLines: 1, align: TextAlign.center),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
