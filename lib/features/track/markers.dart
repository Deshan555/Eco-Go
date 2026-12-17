import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_text.dart';

/// The citizen's home: a glass label over a `good` disc with the house glyph, standing on the map point.
class HomeMarker extends StatelessWidget {
  const HomeMarker({super.key, required this.label});
  final String label;

  static const width = 132.0, height = 70.0;

  @override
  Widget build(BuildContext context) => MediaQuery.withNoTextScaling(
    child: Semantics(
      label: label,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.mapGlass,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              boxShadow: AppShadows.onMap,
            ),
            child: AppText(label, style: AppType.tag, color: AppColors.onMap, maxLines: 1),
          ),
          const SizedBox(height: AppSpace.s4),
          Container(
            width: 36,
            height: 36,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.good,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.raised, width: 2),
              boxShadow: AppShadows.pin,
            ),
            child: const AppIcon('home', size: AppSize.iconDense, color: AppColors.onLeaf),
          ),
        ],
      ),
    ),
  );
}

/// The sheets of truck pictures made by `tool/truck_marker` from the 3D model: one square per
/// direction of travel, clockwise from north, and one sheet per lean of the map's camera, so the
/// truck is seen from the same angle as the buildings around it.
abstract final class TruckSprite {
  static const pitches = [0, 40, 55]; // degrees from straight down

  /// The sheet drawn for the lean nearest to [pitch].
  static String assetFor(double pitch) {
    final nearest = pitches.reduce((a, b) => (a - pitch).abs() <= (b - pitch).abs() ? a : b);
    return 'assets/illustrations/truck_marker_$nearest.webp';
  }

  static const frames = 48, columns = 8;
  static const cell = 224.0; // pixels per square in the sheet
  static const size = 84.0; // drawn size on the map

  static const step = 360 / frames; // degrees between neighbouring squares

  /// The square of the sheet that faces [heading] (degrees clockwise from north).
  static Rect frameFor(double heading) {
    final i = (heading % 360 / step).round() % frames;
    return Rect.fromLTWH((i % columns) * cell, (i ~/ columns) * cell, cell, cell).deflate(0.5);
  }

  /// How far [heading] lies past the square drawn for it, in degrees, at most half a [step] either
  /// way: the picture is turned by this much, so the truck turns smoothly, not a square at a time.
  static double leftoverFor(double heading) {
    final h = heading % 360;
    return h - (h / step).round() * step;
  }
}

/// The collection truck, drawn from its 3D model and turned to face [heading] on a map whose top is
/// [viewBearing], over a pulse on the road. Three looks: driving, it rocks a little on its springs
/// and puffs exhaust behind it; stopped, it stands still; offline (no live signal), it is grey,
/// without the pulse, with a no-signal badge.
class TruckMarker extends StatefulWidget {
  const TruckMarker({
    super.key,
    required this.stale,
    this.moving = false,
    this.heading = 0,
    this.viewBearing = 0,
    this.viewPitch = 40,
  });
  final bool stale; // offline: no live signal
  final bool moving; // driving now, rather than standing still
  final double heading; // direction of travel, degrees clockwise from north
  final double viewBearing; // the compass direction at the top of the map; 0 on a north-up map
  final double viewPitch; // how far the map's camera leans over, in degrees from straight down

  @override
  State<TruckMarker> createState() => _TruckMarkerState();
}

class _TruckMarkerState extends State<TruckMarker> with TickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  late final _drive = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));

  // Turning: the heading drawn eases towards the heading of travel every frame, as a vehicle
  // steers, so a run of small changes round a bend is one smooth turn, not a string of restarts.
  static const _ease = 0.22; // seconds to make up most of the way to the new heading
  static const _maxRate = 220.0; // degrees a second at most: a U-turn takes close to a second
  late final _shown = ValueNotifier<double>(widget.heading); // the heading drawn now
  late final _turner = createTicker(_steer);
  Duration _lastTick = Duration.zero;
  ImageStream? _stream;
  ImageInfo? _sheet;
  late final _onSheet = ImageStreamListener((info, _) {
    final old = _sheet;
    setState(() => _sheet = info);
    old?.dispose();
  }, onError: (_, _) {});

  /// From [from] to [to] by the shorter way round, in degrees: negative to turn left.
  static double _arc(double from, double to) => (to - from + 540) % 360 - 180;

  void _steer(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    final left = _arc(_shown.value, widget.heading);
    if (left.abs() < 0.1) {
      _shown.value = widget.heading;
      _turner.stop();
      return;
    }
    final turn = left * (1 - math.exp(-dt / _ease));
    _shown.value = (_shown.value + turn.clamp(-_maxRate * dt, _maxRate * dt)) % 360;
  }

  bool get _driving => widget.moving && !widget.stale;

  void _sync() {
    final calm = MediaQuery.disableAnimationsOf(context);
    !widget.stale && !calm ? _pulse.repeat() : _pulse.stop();
    if (_driving && !calm) {
      if (!_drive.isAnimating) _drive.repeat();
    } else {
      _drive.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
    _load();
  }

  /// Asks for the sheet of the current lean. The one on screen stays until the new one is ready.
  void _load() {
    final asset = AssetImage(TruckSprite.assetFor(widget.viewPitch));
    final stream = asset.resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_onSheet);
    _stream = stream..addListener(_onSheet);
  }

  @override
  void didUpdateWidget(TruckMarker old) {
    super.didUpdateWidget(old);
    _sync();
    if (TruckSprite.assetFor(widget.viewPitch) != TruckSprite.assetFor(old.viewPitch)) _load();
    if (widget.heading == old.heading) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      _turner.stop();
      _shown.value = widget.heading;
    } else if (!_turner.isActive) {
      _lastTick = Duration.zero;
      _turner.start();
    }
  }

  @override
  void dispose() {
    _stream?.removeListener(_onSheet);
    _sheet?.dispose();
    _pulse.dispose();
    _drive.dispose();
    _turner.dispose();
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: Stack(
      alignment: Alignment.center,
      children: [
        if (!widget.stale)
          AnimatedBuilder(
            animation: _pulse,
            // The pulse lies on the road, so a leaning camera sees it as an ellipse.
            builder: (context, child) => Transform.scale(
              scaleX: 0.7 + 1.5 * Curves.easeOut.transform(_pulse.value),
              scaleY: (0.7 + 1.5 * Curves.easeOut.transform(_pulse.value)) * math.cos(widget.viewPitch * math.pi / 180),
              child: Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.leaf.withValues(alpha: 0.45 * (1 - _pulse.value)),
                ),
              ),
            ),
          ),
        // Exhaust, under the truck, from its back end.
        if (_driving && _drive.isAnimating)
          AnimatedBuilder(
            animation: Listenable.merge([_drive, _shown]),
            builder: (context, child) => CustomPaint(
              size: const Size.square(TruckSprite.size),
              painter: _ExhaustPainter(
                t: _drive.value,
                heading: _shown.value - widget.viewBearing,
                pitch: widget.viewPitch,
              ),
            ),
          ),
        if (_sheet != null)
          AnimatedBuilder(
            animation: Listenable.merge([_shown, _drive]),
            builder: (context, child) {
              final onScreen = _shown.value - widget.viewBearing;
              // On the move, the body rocks gently on its springs.
              final rock = _drive.isAnimating ? math.sin(_drive.value * math.pi * 2 * 4) * 0.7 : 0.0;
              return Transform.translate(
                offset: Offset(0, rock),
                child: CustomPaint(
                  size: const Size.square(TruckSprite.size),
                  painter: _TruckPainter(
                    _sheet!.image,
                    TruckSprite.frameFor(onScreen),
                    turn: TruckSprite.leftoverFor(onScreen) * math.pi / 180,
                    grey: widget.stale,
                  ),
                ),
              );
            },
          ),
        // Offline: a no-signal badge over the grey truck.
        if (widget.stale)
          Transform.translate(
            offset: const Offset(22, -22),
            child: Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: AppColors.mapGlass,
                shape: BoxShape.circle,
                boxShadow: AppShadows.onMap,
              ),
              child: const AppIcon('offline', size: 14, color: AppColors.onMap),
            ),
          ),
      ],
    ),
  );
}

/// Puffs of exhaust from the back of a driving truck: each one starts small at the tailpipe, then
/// drifts back and up, grows and fades, one after another.
class _ExhaustPainter extends CustomPainter {
  const _ExhaustPainter({required this.t, required this.heading, required this.pitch});
  final double t; // 0..1 through the cycle
  final double heading; // the truck's direction on screen, degrees clockwise from up
  final double pitch; // the camera's lean, degrees

  static const _puffs = 4;

  @override
  void paint(Canvas canvas, Size size) {
    final h = heading * math.pi / 180;
    // Backwards along the road, as the leaning camera sees it: shortened up and down the screen.
    final back = Offset(-math.sin(h), math.cos(h) * math.cos(pitch * math.pi / 180));
    final pipe = size.center(Offset.zero) + back * (size.width * 0.34) + const Offset(0, -4);
    for (var i = 0; i < _puffs; i++) {
      final p = (t + i / _puffs) % 1;
      final centre = pipe + back * (18 * p) + Offset(0, -12 * p);
      final fadeIn = (p * 6).clamp(0.0, 1.0);
      final radius = 3.5 + 8 * p;
      // A soft grey body with a lighter core, so it reads on dark and light maps alike.
      canvas
        ..drawCircle(
          centre,
          radius,
          Paint()
            ..color = const Color(0xFF8E959B).withValues(alpha: 0.7 * (1 - p) * fadeIn)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
        )
        ..drawCircle(
          centre + Offset(-radius * 0.2, -radius * 0.25),
          radius * 0.55,
          Paint()
            ..color = const Color(0xFFE3E6E8).withValues(alpha: 0.55 * (1 - p) * fadeIn)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5),
        );
    }
  }

  @override
  bool shouldRepaint(_ExhaustPainter old) => old.t != t || old.heading != heading || old.pitch != pitch;
}

class _TruckPainter extends CustomPainter {
  const _TruckPainter(this.sheet, this.frame, {required this.turn, required this.grey});
  final ui.Image sheet;
  final Rect frame;
  final double turn; // radians, clockwise: the part of the heading between two squares of the sheet
  final bool grey;

  // Every channel becomes the picture's brightness; a little see-through, as a last-known position.
  static const _greyscale = ColorFilter.matrix([
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0.2126, 0.7152, 0.0722, 0, 0, //
    0, 0, 0, 0.8, 0,
  ]);

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate(turn)
      ..translate(-centre.dx, -centre.dy)
      ..drawImageRect(
        sheet,
        frame,
        Offset.zero & size,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = grey ? _greyscale : null,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_TruckPainter old) =>
      old.sheet != sheet || old.frame != frame || old.turn != turn || old.grey != grey;
}

/// The collection truck from its 3D model, seen from the side and a little above, facing [heading]
/// (degrees clockwise from north, as seen on a north-up map), for cards. It shows what the truck is
/// doing, as the map does: driving, it rocks on its springs, puffs exhaust and the road runs past
/// under it; stopped, it stands still; offline, it is grey with a no-signal badge.
class TruckPicture extends StatefulWidget {
  const TruckPicture({super.key, this.size = 76, this.heading = 250, this.grey = false, this.moving = false});
  final double size, heading;
  final bool grey; // offline, as on the map
  final bool moving; // driving now

  @override
  State<TruckPicture> createState() => _TruckPictureState();
}

class _TruckPictureState extends State<TruckPicture> with SingleTickerProviderStateMixin {
  static const _pitch = 40.0; // the lean of the sheet of pictures used
  late final _drive = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  ImageStream? _stream;
  ImageInfo? _sheet;
  late final _onSheet = ImageStreamListener((info, _) {
    final old = _sheet;
    setState(() => _sheet = info);
    old?.dispose();
  }, onError: (_, _) {});

  bool get _driving => widget.moving && !widget.grey;

  void _sync() {
    if (_driving && !MediaQuery.disableAnimationsOf(context)) {
      if (!_drive.isAnimating) _drive.repeat();
    } else {
      _drive.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
    final stream = AssetImage(TruckSprite.assetFor(_pitch)).resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_onSheet);
    _stream = stream..addListener(_onSheet);
  }

  @override
  void didUpdateWidget(TruckPicture old) {
    super.didUpdateWidget(old);
    _sync();
  }

  @override
  void dispose() {
    _drive.dispose();
    _stream?.removeListener(_onSheet);
    _sheet?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = Size.square(widget.size);
    return SizedBox.fromSize(
      size: size,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (_drive.isAnimating) ...[
            // The road running past, then the exhaust, both under the truck.
            CustomPaint(
              size: size,
              painter: _RoadPainter(_drive, heading: widget.heading, pitch: _pitch, color: AppColors.faint),
            ),
            AnimatedBuilder(
              animation: _drive,
              builder: (context, child) => CustomPaint(
                size: size,
                painter: _ExhaustPainter(t: _drive.value, heading: widget.heading, pitch: _pitch),
              ),
            ),
          ],
          if (_sheet != null)
            AnimatedBuilder(
              animation: _drive,
              builder: (context, child) => Transform.translate(
                offset: Offset(0, _drive.isAnimating ? math.sin(_drive.value * math.pi * 2 * 4) * 0.7 : 0),
                child: child,
              ),
              child: CustomPaint(
                size: size,
                painter: _TruckPainter(
                  _sheet!.image,
                  TruckSprite.frameFor(widget.heading),
                  turn: TruckSprite.leftoverFor(widget.heading) * math.pi / 180,
                  grey: widget.grey,
                ),
              ),
            ),
          if (widget.grey)
            Transform.translate(
              offset: Offset(widget.size * 0.3, -widget.size * 0.26),
              child: Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: AppColors.raised, shape: BoxShape.circle),
                child: AppIcon('offline', size: 13, color: AppColors.muted),
              ),
            ),
        ],
      ),
    );
  }
}

/// Short dashes of road markings sliding back under a driving truck, so a still picture reads as moving.
class _RoadPainter extends CustomPainter {
  _RoadPainter(this.t, {required this.heading, required this.pitch, required this.color}) : super(repaint: t);
  final Animation<double> t;
  final double heading, pitch;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final h = heading * math.pi / 180;
    final along = Offset(math.sin(h), -math.cos(h) * math.cos(pitch * math.pi / 180));
    final unit = along / along.distance;
    final base = size.center(Offset.zero) + Offset(0, size.height * 0.24);
    const dashes = 3, dash = 9.0;
    final span = size.width * 1.1;
    for (var i = 0; i < dashes; i++) {
      // From in front of the truck to behind it, over and over.
      final p = (t.value * 2 + i / dashes) % 1;
      final at = base + unit * (span / 2 - span * p);
      final fade = math.sin(p * math.pi); // in at the front, out at the back
      canvas.drawLine(
        at,
        at - unit * dash,
        Paint()
          ..color = color.withValues(alpha: color.a * fade)
          ..strokeWidth = 2
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(_RoadPainter old) => old.heading != heading || old.pitch != pitch || old.color != color;
}
