import 'dart:math' as math;
import 'dart:ui' show PathMetric;

import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';

/// A quiet, civic backdrop for the splash: thin collection-route lines with stops, drawn like a
/// transit map in the app's green and the truck route's blue; faint concentric arcs in two corners;
/// and a small grid of dots. Everything keeps to the edges, so the logo and text stay clear.
///
/// As [progress] runs from 0 to 1 the arcs fade in and the routes draw themselves, each stop
/// appearing as its line reaches it; then the page holds still. With Reduce motion everything is in
/// place from the start.
class DecoShapes extends StatelessWidget {
  const DecoShapes({super.key, required this.progress});

  /// How far the backdrop has come in: 0 nothing, 1 all of it.
  final Animation<double> progress;

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.palette.dark;
    return IgnorePointer(
      child: ExcludeSemantics(
        child: CustomPaint(
          size: Size.infinite,
          painter: _RoutePainter(
            progress: MediaQuery.disableAnimationsOf(context) ? const AlwaysStoppedAnimation(1.0) : progress,
            green: AppColors.accent.withValues(alpha: dark ? 0.34 : 0.30),
            blue: AppColors.truckPath.withValues(alpha: dark ? 0.34 : 0.24),
            arc: AppColors.accent.withValues(alpha: dark ? 0.14 : 0.13),
            dot: AppColors.ink.withValues(alpha: dark ? 0.12 : 0.10),
            stopFill: AppColors.surface,
          ),
        ),
      ),
    );
  }
}

/// A route: corner points as fractions of the page, and stops as fractions of its length.
class _Route {
  const _Route(this.points, this.stops, {this.blue = false});
  final List<Offset> points;
  final List<double> stops;
  final bool blue;
}

// Straight runs with 45° bends, as on a route map; they enter and leave the page at its edges.
const _routes = [
  // Across the top left, rising to the top edge.
  _Route(
    [Offset(-0.04, 0.205), Offset(0.13, 0.205), Offset(0.22, 0.145), Offset(0.40, 0.145), Offset(0.47, -0.02)],
    [0.24, 0.58],
  ),
  // Down the right side, beside the text.
  _Route(
    [
      Offset(1.04, 0.40),
      Offset(0.94, 0.40),
      Offset(0.89, 0.45),
      Offset(0.89, 0.62),
      Offset(0.95, 0.68),
      Offset(1.04, 0.68),
    ],
    [0.30, 0.62],
    blue: true,
  ),
  // A short spur on the left, above the skyline.
  _Route([Offset(-0.04, 0.50), Offset(0.06, 0.50), Offset(0.10, 0.55), Offset(0.10, 0.66)], [0.5, 1.0]),
];

class _RoutePainter extends CustomPainter {
  _RoutePainter({
    required this.progress,
    required this.green,
    required this.blue,
    required this.arc,
    required this.dot,
    required this.stopFill,
  }) : super(repaint: progress);

  final Animation<double> progress;
  final Color green, blue, arc, dot, stopFill;

  /// [from]..[to] of [progress], eased, as 0..1.
  double _phase(double from, double to) =>
      AppMotion.curve.transform(((progress.value - from) / (to - from)).clamp(0.0, 1.0));

  @override
  void paint(Canvas canvas, Size size) {
    final u = math.min(size.width, size.height * 0.6);

    // Concentric arcs: from the top-right corner and from low on the left edge.
    final arcs = _phase(0.02, 0.2);
    if (arcs > 0) {
      final p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = arc.withValues(alpha: arc.a * arcs);
      for (var k = 0; k < 4; k++) {
        canvas.drawCircle(Offset(size.width, 0), u * (0.24 + 0.11 * k), p);
        canvas.drawCircle(Offset(0, size.height * 0.86), u * (0.20 + 0.11 * k), p);
      }
    }

    // A grid of dots, top right, inside the arcs.
    final grid = _phase(0.06, 0.24);
    if (grid > 0) {
      final p = Paint()..color = dot.withValues(alpha: dot.a * grid);
      const gap = 13.0;
      final origin = Offset(size.width * 0.70, size.height * 0.215);
      for (var r = 0; r < 4; r++) {
        for (var c = 0; c < 6; c++) {
          canvas.drawCircle(origin + Offset(c * gap, r * gap), 1.4, p);
        }
      }
    }

    // The routes draw themselves one after the other; each stop appears as the line reaches it.
    for (final (i, r) in _routes.indexed) {
      final drawn = _phase(0.05 + i * 0.05, 0.3 + i * 0.05);
      if (drawn <= 0) continue;
      final colour = r.blue ? blue : green;
      final path = _rounded([for (final o in r.points) Offset(o.dx * size.width, o.dy * size.height)], 14);
      final metric = path.computeMetrics().first;
      canvas.drawPath(
        metric.extractPath(0, metric.length * drawn),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = colour,
      );
      for (final s in r.stops) {
        if (s <= drawn) _stop(canvas, metric, s, colour);
      }
    }
  }

  /// A stop: a small ring on the line, filled with the page colour.
  void _stop(Canvas canvas, PathMetric metric, double at, Color colour) {
    final c = metric.getTangentForOffset(metric.length * at.clamp(0.0, 0.999))!.position;
    canvas.drawCircle(c, 5.5, Paint()..color = stopFill);
    canvas.drawCircle(
      c,
      5.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = colour.withValues(alpha: math.min(1, colour.a * 1.6)),
    );
  }

  /// A line through [points] with each corner rounded by [radius].
  static Path _rounded(List<Offset> points, double radius) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var k = 1; k < points.length - 1; k++) {
      final prev = points[k - 1], at = points[k], next = points[k + 1];
      final inDir = at - prev, outDir = next - at;
      final rIn = math.min(radius, inDir.distance / 2), rOut = math.min(radius, outDir.distance / 2);
      final a = at - inDir / inDir.distance * rIn, b = at + outDir / outDir.distance * rOut;
      path
        ..lineTo(a.dx, a.dy)
        ..quadraticBezierTo(at.dx, at.dy, b.dx, b.dy);
    }
    return path..lineTo(points.last.dx, points.last.dy);
  }

  @override
  bool shouldRepaint(_RoutePainter old) =>
      old.progress != progress ||
      old.green != green ||
      old.blue != blue ||
      old.arc != arc ||
      old.dot != dot ||
      old.stopFill != stopFill;
}
