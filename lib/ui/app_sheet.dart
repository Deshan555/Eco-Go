import 'package:flutter/material.dart' show showModalBottomSheet;
import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';
import 'app_icon.dart';
import 'app_text.dart';
import 'pressable.dart';

/// A bottom sheet: `surface`, 26 px top corners, a drag handle, a title, then [builder]'s content.
Future<T?> showAppSheet<T>(
  BuildContext context, {
  required String title,
  required WidgetBuilder builder,
  bool tall = false,
}) => showModalBottomSheet<T>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: AppColors.transparent,
  barrierColor: AppColors.scrim,
  elevation: 0,
  builder: (context) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * (tall ? 0.9 : 0.75)),
    child: Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
      ),
      padding: EdgeInsets.fromLTRB(0, AppSpace.s10, 0, AppSpace.s16 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 5,
              decoration: BoxDecoration(color: AppColors.faint, borderRadius: BorderRadius.circular(AppRadius.pill)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s14, AppSpace.page, AppSpace.s8),
            child: Semantics(header: true, child: AppText(title, style: AppType.sheetTitle)),
          ),
          Flexible(
            child: SingleChildScrollView(child: Builder(builder: builder)),
          ),
        ],
      ),
    ),
  ),
);

/// One row of a sheet: an optional 20 px icon, a title, and an ink check when it is the current choice.
class SheetRow extends StatelessWidget {
  const SheetRow({
    super.key,
    required this.title,
    required this.onTap,
    this.icon,
    this.selected = false,
    this.danger = false,
    this.subtitle,
    this.titleStyle,
  });
  final String title;
  final String? icon, subtitle;
  final TextStyle? titleStyle; // instead of the button style, e.g. a font's name drawn in that font
  final bool selected, danger;
  final VoidCallback? onTap; // null: shown but not a choice here

  @override
  Widget build(BuildContext context) {
    final fg = danger ? AppColors.danger : AppColors.ink;
    return Pressable(
      onTap: onTap,
      selected: selected,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.page, vertical: AppSpace.s8),
          child: Row(
            children: [
              if (icon != null) ...[AppIcon(icon!, color: fg), const SizedBox(width: AppSpace.s16)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AppText(title, style: titleStyle ?? AppType.button, color: fg),
                    if (subtitle != null) AppText(subtitle!, style: AppType.support, color: AppColors.muted),
                  ],
                ),
              ),
              if (selected) const AppIcon('check'),
            ],
          ),
        ),
      ),
    );
  }
}

/// Picks one of [options] (value -> title) in a sheet; returns the choice, or null when dismissed.
Future<T?> showOptionSheet<T>(
  BuildContext context, {
  required String title,
  required Map<T, String> options,
  required T current,
  Map<T, String> icons = const {},
}) => showAppSheet<T>(
  context,
  title: title,
  builder: (context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final e in options.entries)
        SheetRow(
          title: e.value,
          icon: icons[e.key],
          selected: e.key == current,
          onTap: () => Navigator.of(context).pop(e.key),
        ),
    ],
  ),
);

/// A sheet of plain paragraphs.
Future<void> showTextSheet(BuildContext context, {required String title, required String body}) => showAppSheet<void>(
  context,
  title: title,
  builder: (context) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, AppSpace.s8),
    child: AppText(body, style: AppType.body.copyWith(height: 1.45)),
  ),
);

/// Asks before a destructive action. Returns true when the citizen confirms.
Future<bool> showConfirm(
  BuildContext context, {
  required String title,
  required String body,
  required String confirm,
  required String cancel,
}) async {
  final ok = await showGeneralDialog<bool>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: cancel,
    barrierColor: AppColors.scrim,
    transitionDuration: AppMotion.base,
    pageBuilder: (context, _, _) => Center(
      // A dialog route has no Material above it; without this the text gets the debug underline.
      child: DefaultTextStyle(
        style: AppType.body.copyWith(decoration: TextDecoration.none),
        child: Container(
          margin: const EdgeInsets.all(AppSpace.s24),
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.fromLTRB(AppSpace.s24, AppSpace.s24, AppSpace.s12, AppSpace.s12),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.card)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: AppText(title, style: AppType.sheetTitle)),
              const SizedBox(height: AppSpace.s10),
              Padding(
                padding: const EdgeInsets.only(right: AppSpace.s12),
                child: AppText(body, style: AppType.body, color: AppColors.muted),
              ),
              const SizedBox(height: AppSpace.s12),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  _DialogButton(cancel, AppColors.ink, () => Navigator.of(context).pop(false)),
                  _DialogButton(confirm, AppColors.danger, () => Navigator.of(context).pop(true)),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
  return ok ?? false;
}

class _DialogButton extends StatelessWidget {
  const _DialogButton(this.label, this.color, this.onTap);
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    semanticLabel: label,
    child: ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kHit, minWidth: 64),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
        child: Center(
          widthFactor: 1,
          child: AppText(label, style: AppType.rowValue, color: color),
        ),
      ),
    ),
  );
}
