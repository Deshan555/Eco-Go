import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import '../ui/app_icon.dart';
import '../ui/app_text.dart';
import '../ui/motion.dart';
import '../ui/pressable.dart';
import '../ui/progress_bar.dart';

/// Home's status card: deep green in both themes, with a road drawn into its top-right corner.
/// The headline and a line under it, the live step tracker when the truck is out, one sentence
/// in a glass row (with the expected time beside it when there is one), then the two actions.
class StatusHero extends StatelessWidget {
  const StatusHero({
    super.key,
    required this.big,
    required this.lead,
    required this.sub,
    required this.primaryLabel,
    required this.primaryIcon,
    required this.onPrimary,
    required this.secondaryLabel,
    required this.onSecondary,
    required this.secondaryIcon,
    this.art = 'assets/illustrations/hero_road.webp',
    this.artTint,
    this.showActions = true,
    this.primaryArrow = true,
    this.steadyBig = false,
    this.category,
    this.infoIcon = 'info',
    this.sideLabel = '',
    this.sideValue,
    this.steps = const [],
    this.reached,
    this.flat = false,
  });

  final String big, lead, sub, primaryLabel, primaryIcon, secondaryLabel;
  final String secondaryIcon, infoIcon, sideLabel;
  final String art; // the drawing in the top-right corner
  final Color? artTint; // redraws a dark line drawing in one light colour
  final bool showActions; // false: no buttons, and the whole card does [onPrimary]
  final bool primaryArrow; // false when the main action is a switch, not a way to another screen
  final bool steadyBig; // the headline changes every second: no cross-fade, no announcements
  final String? category; // today's waste type, in the top-right corner
  final String? sideValue; // null hides the slot beside the sentence
  final VoidCallback onPrimary, onSecondary;
  final List<String> steps; // the live tracker's step names
  final int? reached; // how many of them have been reached; null hides the tracker
  final bool flat; // no card: the same content straight on a light sheet, in the page's own colours

  /// The colours of the text and lines: white on the deep card, or the page's ink when [flat].
  _Ink get _ink => flat
      ? (text: AppColors.ink, muted: AppColors.muted, line: AppColors.line, glass: AppColors.transparent)
      : (text: AppColors.onDeep, muted: AppColors.onDeepMuted, line: AppColors.deepLine, glass: AppColors.deepGlass);

  @override
  Widget build(BuildContext context) {
    final card = _card(context);
    return showActions ? card : Pressable(onTap: onPrimary, semanticLabel: primaryLabel, child: card);
  }

  Widget _card(BuildContext context) {
    final ink = _ink;
    return Container(
      clipBehavior: flat ? Clip.none : Clip.antiAlias,
      decoration: flat
          ? null
          : BoxDecoration(gradient: AppColors.deepGradient, borderRadius: BorderRadius.circular(AppRadius.card)),
      child: Stack(
        children: [
          if (!flat) ...[
            // The drawing. The road comes from the top-right corner and fades out towards the text;
            // a tinted line drawing runs the full width along the bottom edge, very faint, under the content.
            if (artTint == null)
              Positioned(
                top: AppSpace.s12,
                right: 0,
                left: 56,
                child: ExcludeSemantics(
                  child: Opacity(
                    opacity: 0.3,
                    child: Image.asset(art, fit: BoxFit.fitWidth, alignment: Alignment.topRight),
                  ),
                ),
              )
            else
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ExcludeSemantics(
                  child: Opacity(
                    opacity: 0.12,
                    child: Image.asset(art, fit: BoxFit.fitWidth, alignment: Alignment.bottomCenter, color: artTint),
                  ),
                ),
              ),
          ],
          Padding(
            padding: flat ? const EdgeInsets.symmetric(vertical: AppSpace.s4) : const EdgeInsets.all(AppSpace.s18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Semantics(
                        liveRegion: !steadyBig,
                        child: _BigValue(big, steady: steadyBig, color: ink.text),
                      ),
                    ),
                    if ((category ?? '').isNotEmpty) ...[
                      const SizedBox(width: AppSpace.s10),
                      _CategoryChip(category!, color: ink.text),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpace.s2),
                // Kept to the left, clear of the drawing.
                FractionallySizedBox(
                  widthFactor: flat ? 1 : 0.66,
                  alignment: Alignment.centerLeft,
                  child: AppText(lead, style: AppType.body, color: ink.muted),
                ),
                AnimatedSize(
                  duration: MediaQuery.disableAnimationsOf(context) ? AppMotion.reduced : AppMotion.base,
                  curve: AppMotion.curve,
                  alignment: Alignment.topCenter,
                  child: reached == null
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(top: AppSpace.s18),
                          // The phone vibrates when the truck gets near, and again when it is here.
                          child: StepTracker(
                            labels: steps,
                            reached: reached!,
                            vibrateAt: const {2, 3},
                            onSurface: flat,
                          ),
                        ),
                ),
                const SizedBox(height: AppSpace.s14),
                _InfoRow(icon: infoIcon, text: sub, sideLabel: sideLabel, sideValue: sideValue, ink: ink),
                if (showActions) ...[
                  const SizedBox(height: AppSpace.s12),
                  Row(
                    children: [
                      Expanded(
                        flex: 11,
                        child: _Action(
                          label: primaryLabel,
                          icon: primaryIcon,
                          onTap: onPrimary,
                          filled: true,
                          arrow: primaryArrow,
                          ink: ink,
                        ),
                      ),
                      const SizedBox(width: AppSpace.s10),
                      Expanded(
                        flex: 9,
                        child: _Action(
                          label: secondaryLabel,
                          icon: secondaryIcon,
                          onTap: onSecondary,
                          filled: false,
                          ink: ink,
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Text and line colours of the status content, on the card or on a plain sheet.
typedef _Ink = ({Color text, Color muted, Color line, Color glass});

/// Today's waste type, as plain text in the top-right corner.
class _CategoryChip extends StatelessWidget {
  const _CategoryChip(this.text, {required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.s12),
    child: AppText(text, style: AppType.rowValue, color: color, maxLines: 1),
  );
}

class _BigValue extends StatelessWidget {
  const _BigValue(this.text, {this.steady = false, required this.color});
  final String text;
  final bool steady;
  final Color color;

  @override
  Widget build(BuildContext context) => FluidSwitcher(
    alignment: Alignment.centerLeft,
    child: Align(
      key: ValueKey(steady ? 'steady' : text),
      alignment: Alignment.centerLeft,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: AppText(
          text,
          style: (text.length > 12 ? AppType.onboardingTitle : AppType.brandTitle).copyWith(
            fontWeight: FontWeight.w600,
          ),
          color: color,
          maxLines: 1,
          tabular: true,
        ),
      ),
    ),
  );
}

/// One sentence on a glass row; the expected time sits beside it when there is one.
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.text,
    required this.sideLabel,
    required this.sideValue,
    required this.ink,
  });
  final _Ink ink;
  final String icon, text, sideLabel;
  final String? sideValue;

  @override
  // No panel and no outline: the sentence sits straight on the card.
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
    child: IntrinsicHeight(
      child: Row(
        children: [
          AppIcon(icon, size: 20, color: ink.text),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: AppText(text, style: AppType.support, color: ink.text),
          ),
          if (sideValue != null) ...[
            const SizedBox(width: AppSpace.s12),
            Container(width: 1, color: ink.line),
            const SizedBox(width: AppSpace.s12),
            MergeSemantics(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(sideLabel, style: AppType.caption, color: ink.muted, maxLines: 1),
                  AppText(sideValue!, style: AppType.rowTitle, color: ink.text, maxLines: 1, tabular: true),
                ],
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// A pill button on the status card: the accent for the main action, outlined for the other.
class _Action extends StatelessWidget {
  const _Action({
    required this.label,
    required this.icon,
    required this.onTap,
    required this.filled,
    required this.ink,
    this.arrow = true,
  });
  final _Ink ink;
  final String label, icon;
  final VoidCallback onTap;
  final bool filled, arrow;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? AppColors.onAccent : ink.text;
    return Pressable(
      onTap: onTap,
      haptic: filled,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
        decoration: BoxDecoration(
          color: filled ? AppColors.accent : ink.glass,
          borderRadius: BorderRadius.circular(AppRadius.pill),
          border: filled ? null : Border.all(color: ink.line),
        ),
        child: ExcludeSemantics(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AppIcon(icon, size: 18, color: fg),
              const SizedBox(width: AppSpace.s8),
              Flexible(
                child: AppText(
                  label,
                  style: AppType.support.copyWith(fontWeight: FontWeight.w500),
                  color: fg,
                  maxLines: 1,
                ),
              ),
              if (filled && arrow) ...[const SizedBox(width: AppSpace.s6), AppIcon('forward', size: 16, color: fg)],
            ],
          ),
        ),
      ),
    );
  }
}
