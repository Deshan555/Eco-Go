import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../theme/tokens.dart';

/// The app's mark (assets/launcher/mark.svg): a pin drawn as one open stroke ending in a tick, with
/// a lime dot. The stroke takes [ink], the page's text colour unless given, so it shows on dark
/// pages too. Laid out like the launcher's foreground layer: the mark's square fills 862/1024 of a
/// [size] square, centred.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 96, this.ink, this.semanticLabel});
  final double size;
  final Color? ink;
  final String? semanticLabel; // null: decoration only

  static const asset = 'assets/launcher/mark.svg';
  static const _fill = 862 / 1024; // as tool/build_launcher_icon.sh draws it on its canvas

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Center(
      child: SvgPicture.asset(
        asset,
        width: size * _fill,
        height: size * _fill,
        theme: SvgTheme(currentColor: ink ?? AppColors.ink),
        semanticsLabel: semanticLabel,
        excludeFromSemantics: semanticLabel == null,
      ),
    ),
  );
}
