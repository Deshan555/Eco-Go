import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

/// The Colombo skyline standing on a thin shore line, with its reflection below: flipped, faint and
/// fading out downwards. On the splash screen and at the foot of Log in and Create account.
class MirroredSkyline extends StatelessWidget {
  const MirroredSkyline({super.key, required this.cacheWidth});
  final int cacheWidth; // decoded width in pixels: the widget's width times the device pixel ratio

  static const asset = 'assets/illustrations/colombo_skyline.webp';

  @override
  Widget build(BuildContext context) {
    final art = Image.asset(asset, fit: BoxFit.fitWidth, cacheWidth: cacheWidth);
    return ExcludeSemantics(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          art,
          Container(height: 1.5, color: AppPalette.light.ink.withValues(alpha: 0.55)),
          ClipRect(
            child: Align(
              alignment: Alignment.topCenter,
              heightFactor: 0.45, // only the top of the reflection: the bases of the buildings
              child: ShaderMask(
                blendMode: BlendMode.dstIn,
                shaderCallback: (rect) => const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x59000000), Color(0x00000000)],
                  stops: [0, 0.45],
                ).createShader(rect),
                child: Transform.flip(flipY: true, child: art),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
