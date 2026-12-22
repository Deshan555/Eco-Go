import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

/// The Colombo skyline in line art (the Fort clock tower, City Hall, the Lotus Tower), for the foot of
/// the splash and of the dark panel on the sign-in pages. The drawing is dark green on clear; in dark
/// mode, and [onDeep] (the deep green panel, in both modes), its lines are lightened. On the panel it
/// is faint, so that what lies over it stays easy to read.
class ColomboSkyline extends StatelessWidget {
  const ColomboSkyline({super.key, this.onDeep = false});
  final bool onDeep;

  static const image = 'assets/illustrations/colombo_skyline.webp';
  static const aspectRatio = 1086 / 436;

  /// Every colour moved most of the way to white, more or less opaque.
  static ColorFilter _light(double opacity) =>
      ColorFilter.matrix([0.35, 0, 0, 0, 160, 0, 0.35, 0, 0, 160, 0, 0, 0.35, 0, 160, 0, 0, 0, opacity, 0]);

  @override
  Widget build(BuildContext context) {
    final drawing = Image.asset(image, fit: BoxFit.contain, excludeFromSemantics: true);
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: onDeep || AppColors.palette.dark
          ? ColorFiltered(colorFilter: _light(onDeep ? 0.2 : 0.6), child: drawing)
          : drawing,
    );
  }
}
