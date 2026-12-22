import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import '../ui/app_icon.dart';
import '../ui/app_text.dart';
import '../ui/pressable.dart';

/// Home's status card in Simple mode: the state's colours, its icon, and two plain sentences in large
/// type: what is happening, and what to do. No countdown, bar or buttons. While the truck is on its
/// way the card opens the map.
class SimpleStatusCard extends StatelessWidget {
  const SimpleStatusCard({
    super.key,
    required this.look,
    required this.icon,
    required this.title,
    required this.body,
    this.onTap,
    this.tapLabel,
  });
  final StatusLook look;
  final String icon, title, body;
  final VoidCallback? onTap;
  final String? tapLabel; // what a tap does, said under the text, in the light tint (accent is too faint for text)

  @override
  Widget build(BuildContext context) {
    final card = AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context) ? AppMotion.reduced : AppMotion.base,
      curve: AppMotion.curve,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(gradient: look.gradient, borderRadius: BorderRadius.circular(AppRadius.card)),
      child: Stack(
        children: [
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ExcludeSemantics(
              child: Opacity(
                opacity: 0.2,
                child: Image.asset(
                  'assets/illustrations/colombo_skyline.webp',
                  fit: BoxFit.fitWidth,
                  alignment: Alignment.bottomCenter,
                  color: look.tint,
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpace.s20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: look.accent, shape: BoxShape.circle),
                  child: AppIcon(icon, size: 26, color: look.onAccent),
                ),
                const SizedBox(height: AppSpace.s16),
                Semantics(
                  liveRegion: true,
                  child: AppText(title, style: AppType.authTitle, color: AppColors.onDeep),
                ),
                const SizedBox(height: AppSpace.s8),
                AppText(body, style: AppType.lead, color: AppColors.onDeepMuted),
                if (tapLabel != null) ...[
                  const SizedBox(height: AppSpace.s16),
                  Row(
                    children: [
                      Flexible(
                        child: AppText(tapLabel!, style: AppType.button, color: look.tint),
                      ),
                      const SizedBox(width: AppSpace.s4),
                      AppIcon('forward', size: 18, color: look.tint),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
    return onTap == null ? card : Pressable(onTap: onTap, semanticLabel: '$title. $body', child: card);
  }
}
