import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import '../ui/app_icon.dart';
import '../ui/app_text.dart';
import '../ui/motion.dart';
import '../ui/pressable.dart';
import '../ui/progress_bar.dart';

/// The collection after today's, for the last row of the card.
typedef NextCollection = ({Color dot, String text, VoidCallback onTap});

/// Home's status card, in the colours of the collection's state ([StatusLook]), with the skyline along its foot.
/// The headline and a line under it, a progress bar when the truck is out, one sentence
/// in a glass row (with the expected time beside it when there is one), then the two actions, and
/// the next collection under a line.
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
    this.look = StatusLook.approaching,
    this.showActions = true,
    this.tappable = true,
    this.primaryArrow = true,
    this.steadyBig = false,
    this.category,
    this.infoIcon = 'info',
    this.sideLabel = '',
    this.sideValue,
    this.progress = 0,
    this.delay = 0,
    this.stepLabel = '',
    this.reached,
    this.flat = false,
    this.large = false,
    this.next,
  });

  final String big, lead, sub, primaryLabel, primaryIcon, secondaryLabel;
  final String secondaryIcon, infoIcon, sideLabel;
  static const skylineOpacity = 0.2;
  final StatusLook look; // the state's colours
  final bool showActions; // false: no buttons, and the whole card does [onPrimary]
  final bool tappable; // false: without its buttons, the card only informs
  final bool primaryArrow; // false when the main action is a switch, not a way to another screen
  final bool steadyBig; // the headline changes every second: no cross-fade, no announcements
  final String? category; // today's waste type, in the top-right corner
  final String? sideValue; // null hides the slot beside the sentence
  final VoidCallback onPrimary, onSecondary;
  final double progress; // how far the truck is on its way to the citizen's road, 0 to 1
  final double delay; // how much of the bar the delay takes ([TripBar.delay])
  final String stepLabel; // where the trip is, in words, for screen readers
  final int? reached; // the trip's step ([TripBar.step]); null hides the bar
  final bool flat; // no card: the same content straight on a light sheet, in the page's own colours

  final bool large; // Simple mode: the same card, a little bigger
  static const largeScale = 1.12;

  final NextCollection? next; // the last row, under a line; null hides it

  /// The colours of the text and lines: white on the deep card, or the page's ink when [flat].
  _Ink get _ink => flat
      ? (text: AppColors.ink, muted: AppColors.muted, line: AppColors.line, glass: AppColors.transparent)
      : (text: AppColors.onDeep, muted: AppColors.onDeepMuted, line: AppColors.deepLine, glass: AppColors.deepGlass);

  @override
  Widget build(BuildContext context) {
    var card = _card(context);
    if (large) {
      final scale = _largeTextScale(context);
      card = MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: card,
      );
    }
    return showActions || !tappable ? card : Pressable(onTap: onPrimary, semanticLabel: primaryLabel, child: card);
  }

  /// On top of the text size the user chose, unless that is very large already.
  static double _largeTextScale(BuildContext context) {
    final chosen = MediaQuery.textScalerOf(context).scale(1);
    return chosen > 1.4 ? chosen : chosen * largeScale;
  }

  Widget _card(BuildContext context) {
    final ink = _ink;
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context) ? AppMotion.reduced : AppMotion.base,
      curve: AppMotion.curve,
      clipBehavior: flat ? Clip.none : Clip.antiAlias,
      decoration: flat
          ? null
          : BoxDecoration(gradient: look.gradient, borderRadius: BorderRadius.circular(AppRadius.card)),
      child: Stack(
        children: [
          if (!flat) ...[
            // The skyline, faint, along the bottom edge under the content.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ExcludeSemantics(
                child: Opacity(
                  opacity: skylineOpacity,
                  child: Image.asset(
                    'assets/illustrations/colombo_skyline.webp',
                    fit: BoxFit.fitWidth,
                    alignment: Alignment.bottomCenter,
                    color: look.tint,
                  ),
                ),
              ),
            ),
          ],
          Padding(
            padding: flat
                ? const EdgeInsets.symmetric(vertical: AppSpace.s4)
                : EdgeInsets.symmetric(horizontal: AppSpace.s18, vertical: large ? AppSpace.s24 : AppSpace.s18),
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
                      // A long name in large text wraps, and leaves the headline its room.
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 124),
                        child: _CategoryChip(category!, color: ink.text),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: AppSpace.s2),
                AppText(lead, style: AppType.body, color: ink.muted),
                AnimatedSize(
                  duration: MediaQuery.disableAnimationsOf(context) ? AppMotion.reduced : AppMotion.base,
                  curve: AppMotion.curve,
                  alignment: Alignment.topCenter,
                  child: reached == null
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(top: AppSpace.s18),
                          // The phone vibrates when the truck gets near, and again when it is here.
                          child: TripBar(
                            value: progress,
                            step: reached!,
                            label: stepLabel,
                            onSurface: flat,
                            delay: delay,
                            // On the amber card of a late truck, the part done stays green.
                            color: delay > 0 ? AppColors.accent : look.accent,
                            height: large ? 8 : 6,
                          ),
                        ),
                ),
                SizedBox(height: large ? AppSpace.s18 : AppSpace.s14),
                _InfoRow(
                  icon: infoIcon,
                  iconSize: large ? 24 : 20,
                  stacked: large && _largeTextScale(context) > 1.4,
                  text: sub,
                  sideLabel: sideLabel,
                  sideValue: sideValue,
                  ink: ink,
                ),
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
                          look: look,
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
                          look: look,
                        ),
                      ),
                    ],
                  ),
                ],
                if (next case final n?) ...[const SizedBox(height: AppSpace.s14), _NextRow(n, ink: ink)],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The collection after this one, under a line: its waste type's colour, then the day, type and time.
class _NextRow extends StatelessWidget {
  const _NextRow(this.next, {required this.ink});
  final NextCollection next;
  final _Ink ink;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: next.onTap,
    child: Column(
      children: [
        Container(height: 1, color: ink.line),
        Padding(
          padding: const EdgeInsets.only(top: AppSpace.s14),
          child: Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: next.dot, shape: BoxShape.circle),
              ),
              const SizedBox(width: AppSpace.s10),
              Expanded(
                child: AppText(next.text, style: AppType.support, color: ink.muted),
              ),
            ],
          ),
        ),
      ],
    ),
  );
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
    child: AppText(text, style: AppType.rowValue, color: color, maxLines: 2, align: TextAlign.end),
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
          style: text.length > 12 ? AppType.onboardingTitle.copyWith(fontWeight: FontWeight.w600) : AppType.heroTitle,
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
    required this.iconSize,
    required this.stacked,
    required this.text,
    required this.sideLabel,
    required this.sideValue,
    required this.ink,
  });
  final _Ink ink;
  final String icon, text, sideLabel;
  final double iconSize;
  final bool stacked; // very large text: the time goes under the sentence, which needs the whole width
  final String? sideValue;

  @override
  // No panel and no outline: the sentence sits straight on the card.
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
    child: IntrinsicHeight(
      child: Row(
        children: [
          AppIcon(icon, size: iconSize, color: ink.text),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(text, style: AppType.support, color: ink.text),
                if (stacked && sideValue != null) ...[const SizedBox(height: AppSpace.s8), _side()],
              ],
            ),
          ),
          if (!stacked && sideValue != null) ...[
            const SizedBox(width: AppSpace.s12),
            Container(width: 1, color: ink.line),
            const SizedBox(width: AppSpace.s12),
            // Large text or a long label wraps; it never pushes the sentence off the card.
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 104), child: _side()),
          ],
        ],
      ),
    ),
  );

  Widget _side() => MergeSemantics(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppText(sideLabel, style: AppType.caption, color: ink.muted, maxLines: 2),
        AppText(sideValue!, style: AppType.rowTitle, color: ink.text, maxLines: 1, tabular: true),
      ],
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
    required this.look,
    this.arrow = true,
  });
  final _Ink ink;
  final StatusLook look;
  final String label, icon;
  final VoidCallback onTap;
  final bool filled, arrow;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? look.onAccent : ink.text;
    return Pressable(
      onTap: onTap,
      haptic: filled,
      semanticLabel: label,
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
        decoration: BoxDecoration(
          color: filled ? look.accent : ink.glass,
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
