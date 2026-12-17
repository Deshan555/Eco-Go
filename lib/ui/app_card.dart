import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'app_text.dart';
import 'pressable.dart';

/// A surface card on the page. No border, no shadow: layers are told apart by fill.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.color,
    this.gradient,
    this.padding = const EdgeInsets.all(AppSpace.s16),
    this.onTap,
    this.semanticLabel,
  });

  /// The one light green card a screen may have. What sits on it is `onHero`, with `heroGlass` chips.
  const AppCard.hero({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppSpace.s18),
    this.onTap,
    this.semanticLabel,
  }) : color = AppColors.hero,
       gradient = AppColors.heroGradient;

  final Widget child;
  final Color? color; // surface when not given
  final Gradient? gradient;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final card = AnimatedContainer(
      duration: AppMotion.base,
      curve: AppMotion.curve,
      padding: padding,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? AppColors.surface) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: child,
    );
    return onTap == null ? card : Pressable(onTap: onTap, semanticLabel: semanticLabel, child: card);
  }
}

/// A section title, sentence case. Give it 26 px above and 12 px below.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Semantics(header: true, child: AppText(text, style: AppType.sectionTitle));
}

/// A thin divider between rows inside a card.
class RowDivider extends StatelessWidget {
  const RowDivider({super.key});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16),
    child: SizedBox(height: 1, child: ColoredBox(color: AppColors.line)),
  );
}
