import 'package:flutter/widgets.dart';

/// The CMC: Eco Track logo: the pin, the truck and the leaves. Drawn for a white page; the artwork
/// fills about two thirds of its square canvas.
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 96, this.semanticLabel});
  final double size;
  final String? semanticLabel; // null: decoration only

  static const asset = 'assets/launcher/eco_track_foreground.png';

  @override
  Widget build(BuildContext context) => Image.asset(
    asset,
    width: size,
    height: size,
    cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
    semanticLabel: semanticLabel,
    excludeFromSemantics: semanticLabel == null,
  );
}
