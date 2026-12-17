import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

/// A card that scrolls up with the page until it reaches the top of the scroll area, then stays
/// there while the rest scrolls under it. It sits on a strip of the page colour, full width, so
/// nothing shows beside its rounded corners or in the [gap] below it.
class StickyCard extends StatelessWidget {
  const StickyCard({super.key, this.gap = AppSpace.cardGap, required this.child});
  final double gap;
  final Widget child;

  @override
  Widget build(BuildContext context) => PinnedHeaderSliver(
    child: ColoredBox(
      color: AppColors.bg,
      child: Padding(padding: EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, gap), child: child),
    ),
  );
}
