import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// The Colombo skyline, by day or by night, with a collection truck driving across its road.
///
/// The drawings are 800 × 270. Their source files animated the truck in SVG, which Flutter does
/// not play, so the scene is drawn still and the truck moves here: from off the left edge to off
/// the right in the first 82% of a 12 s loop, then a pause, its wheels turning all the while.
/// Under Reduce motion there is no truck, as the source files had it.
class AnimatedSkyline extends StatefulWidget {
  const AnimatedSkyline({super.key, required this.night});
  final bool night;

  static const day = 'assets/illustrations/skyline_day.svg';
  static const nightScene = 'assets/illustrations/skyline_night.svg';
  static const aspectRatio = 800 / 270;

  @override
  State<AnimatedSkyline> createState() => _AnimatedSkylineState();
}

class _AnimatedSkylineState extends State<AnimatedSkyline> with TickerProviderStateMixin {
  static const _loop = Duration(seconds: 12);
  static const _turn = Duration(milliseconds: 600);
  late final _drive = AnimationController(vsync: this, duration: _loop);
  late final _wheels = AnimationController(vsync: this, duration: _turn);
  bool _reduce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    if (_reduce) {
      _drive.stop();
      _wheels.stop();
    } else {
      if (!_drive.isAnimating) _drive.repeat();
      if (!_wheels.isAnimating) _wheels.repeat();
    }
  }

  @override
  void dispose() {
    _drive.dispose();
    _wheels.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.night;
    return AspectRatio(
      aspectRatio: AnimatedSkyline.aspectRatio,
      child: LayoutBuilder(
        builder: (context, box) {
          final s = box.maxWidth / 800; // one unit of the drawing, in logical pixels
          return ClipRect(
            child: Stack(
              children: [
                Positioned.fill(child: SvgPicture.asset(n ? AnimatedSkyline.nightScene : AnimatedSkyline.day)),
                if (!_reduce)
                  AnimatedBuilder(
                    animation: _drive,
                    builder: (context, truck) {
                      final t = math.min(_drive.value / 0.82, 1.0);
                      return Positioned(left: (-140 + 960 * t) * s, top: 211.4 * s, child: truck!);
                    },
                    child: _Truck(scale: 1.5 * s, night: n, wheels: _wheels),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The truck at [scale] pixels to its own unit: the body, and a wheel at (19, 27.5) and (69, 27.5).
class _Truck extends StatelessWidget {
  const _Truck({required this.scale, required this.night, required this.wheels});
  final double scale;
  final bool night;
  final Animation<double> wheels;

  @override
  Widget build(BuildContext context) {
    Widget wheel(double cx) => Positioned(
      left: (cx - 5.7) * scale,
      top: (27.5 - 5.7) * scale,
      width: 11.4 * scale,
      height: 11.4 * scale,
      child: RotationTransition(turns: wheels, child: SvgPicture.asset('assets/illustrations/skyline_truck_wheel.svg')),
    );
    return SizedBox(
      width: 84 * scale,
      height: 34 * scale,
      child: Stack(
        children: [
          Positioned.fill(child: SvgPicture.asset('assets/illustrations/skyline_truck_${night ? 'night' : 'day'}.svg')),
          wheel(19),
          wheel(69),
        ],
      ),
    );
  }
}
