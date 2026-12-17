import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'app_icon.dart';
import 'app_text.dart';
import 'pressable.dart';

/// "SettingRow": optional icon disc, title (weight 500), a muted second line, optional trailing, chevron.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.showChevron = true,
    this.padding = const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s10),
    this.titleStyle,
    this.onHero = false,
  });

  final String title;
  final String? subtitle;
  final Widget? leading, trailing;
  final VoidCallback? onTap;
  final bool showChevron, onHero;
  final EdgeInsetsGeometry padding;
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    button: onTap != null,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 60),
      child: Padding(
        padding: padding,
        child: Row(
          children: [
            if (leading != null) ...[leading!, const SizedBox(width: AppSpace.s12)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppText(
                    title,
                    style: titleStyle ?? AppType.rowTitle,
                    color: onHero ? AppColors.onHero : AppColors.ink,
                    maxLines: 2,
                  ),
                  if (subtitle != null)
                    AppText(
                      subtitle!,
                      style: AppType.support,
                      color: onHero ? AppColors.onHero : AppColors.muted,
                      maxLines: 2,
                    ),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: AppSpace.s8), trailing!],
            if (showChevron && onTap != null) ...[
              const SizedBox(width: AppSpace.s8),
              AppIcon('forward', size: AppSize.iconDense, color: onHero ? AppColors.onHero : AppColors.faint),
            ],
          ],
        ),
      ),
    ),
  );
}
