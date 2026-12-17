import 'package:flutter/widgets.dart';

import '../config/app_config.dart';
import '../i18n/strings.dart';
import '../theme/tokens.dart';
import '../theme/type.dart';
import '../ui/app_icon.dart';
import '../ui/app_text.dart';
import '../ui/motion.dart';
import '../ui/pressable.dart';

/// "BottomTabs": the navigation bar. A capsule floating above the bottom of the screen with the page
/// showing around and behind it; dark in every theme, icons only
/// (the names are spoken labels). The open item is an onHero glyph on a white tile that slides between items.
class BottomTabs extends StatelessWidget {
  const BottomTabs({
    super.key,
    required this.items,
    required this.index,
    required this.onTap,
    this.badges = const {},
    this.itemKeys = const {},
  });
  final List<TabSpec> items;
  final int index;
  final ValueChanged<int> onTap;
  final Map<String, int> badges; // tab id -> count
  final Map<String, GlobalKey> itemKeys; // tab id -> key on its item, so the app tour can find it

  static const _tile = 48.0;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final x = items.length == 1 ? 0.0 : -1 + 2 * index / (items.length - 1);
    final inset = MediaQuery.paddingOf(context).bottom;
    return Container(
      height: AppLook.navLabels ? 82 : AppSize.navBarHeight,
      margin: EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, inset + AppSize.navBarGap),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8),
      decoration: BoxDecoration(
        color: AppColors.navBar,
        borderRadius: const BorderRadius.all(Radius.circular(AppRadius.navBar)),
        boxShadow: AppShadows.navBar,
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: reduce ? AppMotion.reduced : AppMotion.base,
            curve: AppMotion.curve,
            alignment: Alignment(x, AppLook.navLabels ? -0.55 : 0),
            child: FractionallySizedBox(
              widthFactor: 1 / items.length,
              child: Center(
                heightFactor: AppLook.navLabels ? 1 : null,
                child: SizedBox(
                  width: AppLook.navLabels ? 52 : _tile,
                  height: AppLook.navLabels ? 36 : _tile,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: AppColors.raised,
                      borderRadius: BorderRadius.all(Radius.circular(AppLook.navLabels ? 14 : AppRadius.navItem)),
                    ),
                  ),
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: KeyedSubtree(
                    key: itemKeys[items[i].id],
                    child: _TabItem(
                      spec: items[i],
                      active: i == index,
                      badge: badges[items[i].id] ?? 0,
                      onTap: () => onTap(i),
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

class _TabItem extends StatelessWidget {
  const _TabItem({required this.spec, required this.active, required this.badge, required this.onTap});
  final TabSpec spec;
  final bool active;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = context.t(spec.labelKey);
    return Pressable(
      onTap: onTap,
      selected: active,
      semanticLabel: badge > 0 ? context.t('a11y.tabBadge', {'tab': label, 'count': badge}) : label,
      child: FluidColor(
        // The glyph's colour changes together with the tile arriving under it.
        color: active ? AppColors.onHero : AppColors.onNavBar,
        builder: (fg) {
          final glyph = Stack(
            clipBehavior: Clip.none,
            children: [
              AppIcon(spec.icon, size: AppLook.navLabels ? 21 : AppSize.iconNav, color: fg),
              if (badge > 0)
                Positioned(
                  top: -7,
                  right: -11,
                  child: PopIn(trigger: badge, child: _Badge(badge)),
                ),
            ],
          );
          if (!AppLook.navLabels) return Center(child: glyph);
          // Names on the bottom bar: the icon in its 52 x 36 tile, the name below. The name does not scale.
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(height: 36, child: Center(child: glyph)),
              const SizedBox(height: AppSpace.s4),
              // A long name (Sinhala, Tamil) shrinks to fit, keeping a small gap from its neighbours.
              MediaQuery.withNoTextScaling(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      maxLines: 1,
                      style: AppType.caption.copyWith(
                        color: AppColors.onNavBar,
                        fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.count);
  final int count;
  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: AppColors.good, borderRadius: BorderRadius.circular(AppRadius.pill)),
    child: ConstrainedBox(
      constraints: const BoxConstraints(minWidth: 17, minHeight: 17),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s2),
        child: MediaQuery.withNoTextScaling(
          child: AppText('$count', style: AppType.micro, color: AppColors.onInk, align: TextAlign.center),
        ),
      ),
    ),
  );
}
