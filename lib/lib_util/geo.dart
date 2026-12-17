import 'dart:math' as math;

import 'package:latlong2/latlong.dart';

/// Distance in metres (equirectangular; accurate to well under a metre at city scale).
double metresBetween(LatLng a, LatLng b) {
  const r = 6371000.0, d = math.pi / 180;
  final x = (b.longitude - a.longitude) * d * math.cos((a.latitude + b.latitude) / 2 * d);
  final y = (b.latitude - a.latitude) * d;
  return math.sqrt(x * x + y * y) * r;
}

/// Running distance at each vertex; `[0]` is 0 and the last value is the path length.
List<double> cumulative(List<LatLng> path) {
  final out = List<double>.filled(path.length, 0);
  for (var i = 1; i < path.length; i++) {
    out[i] = out[i - 1] + metresBetween(path[i - 1], path[i]);
  }
  return out;
}

/// Index of the segment that contains distance [m] (the vertex at or before it).
int segmentAt(List<double> cum, double m) {
  var lo = 0, hi = cum.length - 1;
  while (lo < hi - 1) {
    final mid = (lo + hi) >> 1;
    cum[mid] <= m ? lo = mid : hi = mid;
  }
  return lo;
}

/// The point at distance [m] along [path].
LatLng pointAt(List<LatLng> path, List<double> cum, double m) {
  if (path.length == 1 || m <= 0) return path.first;
  if (m >= cum.last) return path.last;
  final i = segmentAt(cum, m);
  final span = cum[i + 1] - cum[i];
  final t = span == 0 ? 0.0 : (m - cum[i]) / span;
  final a = path[i], b = path[i + 1];
  return LatLng(a.latitude + (b.latitude - a.latitude) * t, a.longitude + (b.longitude - a.longitude) * t);
}

/// Direction of travel from [a] to [b], in degrees clockwise from north (0 up to 360).
double bearingBetween(LatLng a, LatLng b) {
  const d = math.pi / 180;
  final x = (b.longitude - a.longitude) * math.cos((a.latitude + b.latitude) / 2 * d);
  return (math.atan2(x, b.latitude - a.latitude) / d + 360) % 360;
}

LatLng lerpLatLng(LatLng a, LatLng b, double t) =>
    LatLng(a.latitude + (b.latitude - a.latitude) * t, a.longitude + (b.longitude - a.longitude) * t);

/// Shortest distance in metres from [p] to the segment [a]-[b].
double metresToSegment(LatLng p, LatLng a, LatLng b) {
  const d = math.pi / 180;
  // Local flat projection around p, in metres.
  final k = math.cos(p.latitude * d) * 111320.0;
  final ax = (a.longitude - p.longitude) * k, ay = (a.latitude - p.latitude) * 110540.0;
  final bx = (b.longitude - p.longitude) * k, by = (b.latitude - p.latitude) * 110540.0;
  final dx = bx - ax, dy = by - ay;
  final len2 = dx * dx + dy * dy;
  final t = len2 == 0 ? 0.0 : (-(ax * dx + ay * dy) / len2).clamp(0.0, 1.0);
  final x = ax + dx * t, y = ay + dy * t;
  return math.sqrt(x * x + y * y);
}

/// Shortest distance in metres from [p] to the line [path]. Infinity for an empty path.
double metresToPath(LatLng p, List<LatLng> path) {
  if (path.isEmpty) return double.infinity;
  if (path.length == 1) return metresBetween(p, path.first);
  var best = double.infinity;
  for (var i = 1; i < path.length; i++) {
    best = math.min(best, metresToSegment(p, path[i - 1], path[i]));
  }
  return best;
}

/// Distance in metres from [p] to a south/west/north/east box; 0 when inside it.
double metresToBox(LatLng p, double south, double west, double north, double east) =>
    metresBetween(p, LatLng(p.latitude.clamp(south, north).toDouble(), p.longitude.clamp(west, east).toDouble()));

/// True when [p] is inside the closed ring [ring] (ray casting). False for fewer than three points.
bool insideRing(LatLng p, List<LatLng> ring) {
  if (ring.length < 3) return false;
  var inside = false;
  for (var i = 0, j = ring.length - 1; i < ring.length; j = i++) {
    final a = ring[i], b = ring[j];
    if ((a.latitude > p.latitude) != (b.latitude > p.latitude) &&
        p.longitude <
            (b.longitude - a.longitude) * (p.latitude - a.latitude) / (b.latitude - a.latitude) + a.longitude) {
      inside = !inside;
    }
  }
  return inside;
}
