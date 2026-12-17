import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'app_icon.dart';
import 'app_text.dart';
import 'controls.dart';
import 'pressable.dart';

/// A card of setting rows: `surface`, radius 26, 6 px padding, rows stacked with no dividers.
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(AppSpace.s6),
    decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.card)),
    child: Column(children: [for (final (i, c) in children.indexed) c is SettingRow ? c._at(i) : c]),
  );
}

/// One setting: a 40 px glass disc with the icon, a title and a muted second line, then either the
/// current value with a chevron, or a switch. The whole row is the tap target; a disabled row stays
/// visible at half strength.
class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.on,
    this.onTap,
    this.enabled = true,
    this.danger = false,
    this.chevron = true,
    this.trailing,
    this.index = 0,
  });

  final String icon, title;
  final String? subtitle, value;
  final bool? on; // a switch row when set
  final VoidCallback? onTap;
  final bool enabled, danger, chevron;
  final Widget? trailing;
  final int index; // position in its card; picks the disc colour in the Pastel colour style

  SettingRow _at(int i) => SettingRow(
    key: key,
    icon: icon,
    title: title,
    subtitle: subtitle,
    value: value,
    on: on,
    onTap: onTap,
    enabled: enabled,
    danger: danger,
    chevron: chevron,
    trailing: trailing,
    index: i,
  );

  @override
  Widget build(BuildContext context) {
    final pastels = [AppColors.pastelGreen, AppColors.pastelButter, AppColors.pastelPeach, AppColors.pastelSky];
    final fg = danger ? AppColors.danger : AppColors.ink;
    final row = Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.s10, AppSpace.s12, AppSpace.s8, AppSpace.s12),
      child: Row(
        children: [
          IconTile(
            icon,
            size: AppSize.rowIcon,
            iconSize: 19,
            bg: AppLook.pastel ? pastels[index % pastels.length] : AppColors.glass,
            fg: fg,
          ),
          const SizedBox(width: AppSpace.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                AppText(title, style: AppType.rowTitle, color: fg, maxLines: 1),
                if (subtitle != null) AppText(subtitle!, style: AppType.caption, color: AppColors.muted, maxLines: 4),
              ],
            ),
          ),
          if (value != null) ...[
            const SizedBox(width: AppSpace.s8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: AppText(value!, style: AppType.rowValue, color: AppColors.muted, maxLines: 1),
            ),
          ],
          if (trailing != null) ...[const SizedBox(width: AppSpace.s8), trailing!],
          if (on != null) ...[
            const SizedBox(width: AppSpace.s8),
            AppSwitch(value: on!),
            const SizedBox(width: AppSpace.s4),
          ] else if (chevron && onTap != null && trailing == null) ...[
            const SizedBox(width: AppSpace.s4),
            AppIcon('forward', size: 20, color: AppColors.faint),
          ],
        ],
      ),
    );
    return Semantics(
      toggled: on,
      child: Pressable(
        onTap: enabled ? onTap : null,
        button: on == null,
        child: Opacity(opacity: enabled ? 1 : 0.5, child: row),
      ),
    );
  }
}
