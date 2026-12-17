import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../theme/tokens.dart';

/// The striped photo placeholder from the prototype.
class StripePainter extends CustomPainter {
  const StripePainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.chip);
    final p = Paint()
      ..color = AppColors.line
      ..strokeWidth = 8;
    for (var x = -size.height; x < size.width + size.height; x += 22) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), p);
    }
  }

  @override
  bool shouldRepaint(StripePainter old) => false;
}

/// A dashed rounded rectangle, for the "Add photo" tile.
class DashedBorderPainter extends CustomPainter {
  const DashedBorderPainter({required this.color, required this.radius});
  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(0.75), Radius.circular(radius)));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 10) {
        canvas.drawPath(m.extractPath(d, math.min(d + 6, m.length)), paint);
      }
    }
  }

  @override
  bool shouldRepaint(DashedBorderPainter old) => old.color != color || old.radius != radius;
}

/// A neutral street sketch behind the location pin (not real map data).
class MapSketchPainter extends CustomPainter {
  const MapSketchPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width / 350, h = size.height / 130;
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.mapBackground);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(20 * w, 58 * h, 70 * w, 30 * h), const Radius.circular(6)),
      Paint()..color = AppColors.accentSoft,
    );
    final road = Paint()
      ..color = AppColors.surface
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round;
    for (final l in const [
      [-10.0, 40.0, 360.0, 70.0],
      [120.0, -10.0, 160.0, 140.0],
      [-10.0, 110.0, 360.0, 95.0],
      [260.0, -10.0, 230.0, 140.0],
    ]) {
      canvas.drawLine(Offset(l[0] * w, l[1] * h), Offset(l[2] * w, l[3] * h), road);
    }
  }

  @override
  bool shouldRepaint(MapSketchPainter old) => false;
}
