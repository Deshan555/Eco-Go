import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/providers.dart' show clockProvider;
import '../features/home/providers.dart' show minuteTickProvider;
import '../theme/tokens.dart';
import '../ui/controls.dart';

/// How far into the night [time] is, from 0 (day) to 1 (night): it rises through dusk, 17:30 to
/// 19:00, and falls through dawn, 05:30 to 07:00.
double skylineNight(DateTime time) {
  final h = time.hour + time.minute / 60;
  double ease(double t) => Curves.easeInOut.transform(t.clamp(0.0, 1.0));
  if (h >= 7 && h < 17.5) return 0;
  if (h >= 19 || h < 5.5) return 1;
  return h >= 17.5 ? ease((h - 17.5) / 1.5) : 1 - ease((h - 5.5) / 1.5);
}

/// A page header with the Colombo skyline behind it: on the right, running to the screen edge,
/// fading out towards the text. By day it is the line drawing, by night the lit-up night picture,
/// each in its own colours. Only one is ever shown: the two drawings do not line up, so a blend of
/// them reads as a double image. It switches halfway through dusk and dawn, with a short fade.
class SkylineBackdrop extends ConsumerWidget {
  const SkylineBackdrop({super.key, required this.child});
  final Widget child;

  static const _dayArt = 'assets/illustrations/colombo_skyline.webp';
  static const _nightArt = 'assets/illustrations/colombo_skyline_night.webp';

  Widget _layer(String art, double opacity) => AnimatedOpacity(
    opacity: opacity,
    duration: AppMotion.screen,
    child: Image.asset(art, fit: BoxFit.contain, alignment: Alignment.bottomRight),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(minuteTickProvider); // looks at the clock again every half minute
    final night = skylineNight(ref.watch(clockProvider)()) >= 0.5 ? 1.0 : 0.0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          right: -AppSpace.page,
          bottom: -AppSpace.s12,
          width: 250,
          child: ExcludeSemantics(
            child: ShaderMask(
              blendMode: BlendMode.dstIn,
              shaderCallback: (rect) => const LinearGradient(
                colors: [Color(0x00000000), Color(0xFF000000)],
                stops: [0.12, 0.72],
              ).createShader(rect),
              child: Stack(children: [_layer(_dayArt, 1 - night), _layer(_nightArt, night)]),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

/// The tab-page header of Schedule, Report and Profile: the title, a muted line under it and the
/// skyline behind them on the right. The skyline hangs 12 px below the text, so leave that gap.
class SkylineHeader extends StatelessWidget {
  const SkylineHeader({super.key, required this.title, this.subtitle, this.action});
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) => SkylineBackdrop(
    child: Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.s8),
      child: PageHeader(title: title, subtitle: subtitle, action: action),
    ),
  );
}
