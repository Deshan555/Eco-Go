// Turns data/cmc-combined.json (raw survey) into app-ready assets.
//
//   dart run tool/build_routes.dart
//
// Output:
//   assets/data/index.json          wards, route summaries, unsurveyed roads
//   assets/data/wards/<CODE>.json   stops + simplified drive path per route
//
// Never edit the generated files by hand.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

const _simplifyM = 4.0; // Douglas-Peucker tolerance in metres
const _coverMarginM = 60.0; // how far past the outermost surveyed roads a ward's covered area reaches

void main() {
  final raw = jsonDecode(File('data/cmc-combined.json').readAsStringSync()) as Map<String, dynamic>;
  final routes = (raw['routes'] as List).cast<Map<String, dynamic>>();
  final wards = (raw['wards'] as List).cast<Map<String, dynamic>>();
  final excel = (raw['excelRoads'] as List).cast<Map<String, dynamic>>();

  final geometry = <String, Map<String, dynamic>>{};
  final summaries = <Map<String, dynamic>>[];

  for (final r in routes) {
    final id = r['roadId'] as String;
    final stops = [
      for (final s in (r['stops'] as List).cast<Map<String, dynamic>>())
        {'id': s['id'], 'seq': s['seq'], 'lat': _r6(s['lat'] as num), 'lng': _r6(s['lng'] as num)},
    ]..sort((a, b) => (a['seq'] as int).compareTo(b['seq'] as int));

    var path = _simplify(_bestTrack(r));
    if (path.length < 2) {
      path = [
        for (final s in stops) [s['lat'] as double, s['lng'] as double],
      ];
    }
    if (path.length == 1) path = [path.first, path.first];

    final points = [
      ...path,
      for (final s in stops) [s['lat'] as double, s['lng'] as double],
    ];
    final measured = (r['distanceM'] as num?)?.round() ?? 0;
    summaries.add({
      'id': id,
      'name': r['name'],
      'wards': r['wards'],
      'shifts': r['shiftTags'] ?? const [],
      'stopCount': stops.length,
      'distanceM': measured > 0 ? measured : _length(path).round(),
      if (points.isNotEmpty) 'bbox': _bbox(points),
    });
    geometry[id] = {'id': id, 'stops': stops, 'path': path};
  }

  final surveyed = geometry.keys.toSet();
  final unsurveyed = [
    for (final e in excel)
      if (!surveyed.contains(e['roadId'])) {'id': e['roadId'], 'name': e['name'], 'wards': e['wards']},
  ];

  final wardOut = <Map<String, dynamic>>[];
  Directory('assets/data/wards').createSync(recursive: true);
  for (final w in wards) {
    final code = w['code'] as String;
    final ids = (w['routeIds'] as List).cast<String>().where(geometry.containsKey).toList();
    final all = <List<double>>[];
    for (final id in ids) {
      all.addAll((geometry[id]!['path'] as List).cast<List<double>>());
      for (final s in (geometry[id]!['stops'] as List).cast<Map<String, dynamic>>()) {
        all.add([s['lat'] as double, s['lng'] as double]);
      }
    }
    final boundary = _outerBound(all, _coverMarginM);
    wardOut.add({
      'code': code,
      'name': w['name'],
      'routeIds': ids,
      'unsurveyedIds': w['roadsWithoutData'] ?? const [],
      if (all.isNotEmpty) 'bbox': _bbox(all),
      if (boundary.length >= 3) 'boundary': boundary,
    });
    File('assets/data/wards/$code.json').writeAsStringSync(
      jsonEncode({
        'code': code,
        'routes': [for (final id in ids) geometry[id]],
      }),
    );
  }

  File('assets/data/index.json').writeAsStringSync(
    jsonEncode({
      'version': raw['version'],
      'generatedAt': raw['generatedAt'],
      'wards': wardOut,
      'routes': summaries,
      'unsurveyed': unsurveyed,
    }),
  );

  final total = Directory('assets/data')
      .listSync(recursive: true)
      .whereType<File>()
      .fold<int>(0, (a, f) => a + f.lengthSync());
  stdout.writeln(
    'wards ${wardOut.length}, routes ${summaries.length}, unsurveyed ${unsurveyed.length}, '
    'output ${(total / 1024).toStringAsFixed(1)} KB',
  );
}

double _r6(num v) => (v * 1e6).round() / 1e6;

/// The longest recorded GPS session for a road, as [lat, lng] pairs.
List<List<double>> _bestTrack(Map<String, dynamic> route) {
  List? best;
  for (final src in (route['sources'] as List? ?? const [])) {
    for (final s in ((src as Map)['sessions'] as List? ?? const [])) {
      final t = (s as Map)['track'] as List? ?? const [];
      if (best == null || t.length > best.length) best = t;
    }
  }
  return [
    for (final p in best ?? const []) [_r6((p as List)[0] as num), _r6(p[1] as num)],
  ];
}

double _dist(List<double> a, List<double> b) {
  const r = 6371000.0, d = math.pi / 180;
  final x = (b[1] - a[1]) * d * math.cos((a[0] + b[0]) / 2 * d), y = (b[0] - a[0]) * d;
  return math.sqrt(x * x + y * y) * r;
}

double _length(List<List<double>> p) {
  var sum = 0.0;
  for (var i = 1; i < p.length; i++) {
    sum += _dist(p[i - 1], p[i]);
  }
  return sum;
}

List<double> _bbox(List<List<double>> p) {
  var s = 90.0, w = 180.0, n = -90.0, e = -180.0;
  for (final q in p) {
    s = math.min(s, q[0]);
    n = math.max(n, q[0]);
    w = math.min(w, q[1]);
    e = math.max(e, q[1]);
  }
  return [s, w, n, e];
}

/// Distance in metres from p to the segment a-b (flat-earth approximation).
double _segDist(List<double> p, List<double> a, List<double> b) {
  const m = 111320.0;
  final k = math.cos(a[0] * math.pi / 180);
  final px = (p[1] - a[1]) * m * k, py = (p[0] - a[0]) * m;
  final bx = (b[1] - a[1]) * m * k, by = (b[0] - a[0]) * m;
  final len2 = bx * bx + by * by;
  final t = len2 == 0 ? 0.0 : ((px * bx + py * by) / len2).clamp(0.0, 1.0);
  final dx = px - bx * t, dy = py - by * t;
  return math.sqrt(dx * dx + dy * dy);
}

List<List<double>> _simplify(List<List<double>> pts) {
  // Drop consecutive duplicates first.
  final p = <List<double>>[];
  for (final q in pts) {
    if (p.isEmpty || p.last[0] != q[0] || p.last[1] != q[1]) p.add(q);
  }
  if (p.length < 3) return p;
  final keep = List<bool>.filled(p.length, false);
  keep[0] = keep[p.length - 1] = true;
  final stack = <List<int>>[
    [0, p.length - 1],
  ];
  while (stack.isNotEmpty) {
    final seg = stack.removeLast();
    var maxD = 0.0, idx = -1;
    for (var i = seg[0] + 1; i < seg[1]; i++) {
      final d = _segDist(p[i], p[seg[0]], p[seg[1]]);
      if (d > maxD) {
        maxD = d;
        idx = i;
      }
    }
    if (idx > 0 && maxD > _simplifyM) {
      keep[idx] = true;
      stack
        ..add([seg[0], idx])
        ..add([idx, seg[1]]);
    }
  }
  return [
    for (var i = 0; i < p.length; i++)
      if (keep[i]) p[i],
  ];
}

/// The outer bound of a ward's covered area: the convex hull of every surveyed point,
/// pushed outwards by [marginM]. Returned as a closed ring of [lat, lng] without a repeated last point.
List<List<double>> _outerBound(List<List<double>> points, double marginM) {
  if (points.length < 3) return const [];
  const mLat = 110540.0;
  final lat0 = points.map((p) => p[0]).reduce((a, b) => a + b) / points.length;
  final lng0 = points.map((p) => p[1]).reduce((a, b) => a + b) / points.length;
  final mLng = 111320.0 * math.cos(lat0 * math.pi / 180);
  // Local metres: x east, y north.
  final pts = {
    for (final p in points) '${p[0]},${p[1]}': [(p[1] - lng0) * mLng, (p[0] - lat0) * mLat],
  }.values.toList()..sort((a, b) => a[0] != b[0] ? a[0].compareTo(b[0]) : a[1].compareTo(b[1]));
  if (pts.length < 3) return const [];
  double cross(List<double> o, List<double> a, List<double> b) =>
      (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]);
  // Andrew's monotone chain; the result runs anticlockwise.
  final hull = <List<double>>[];
  for (final p in pts) {
    while (hull.length >= 2 && cross(hull[hull.length - 2], hull.last, p) <= 0) {
      hull.removeLast();
    }
    hull.add(p);
  }
  final lower = hull.length + 1;
  for (final p in pts.reversed.skip(1)) {
    while (hull.length >= lower && cross(hull[hull.length - 2], hull.last, p) <= 0) {
      hull.removeLast();
    }
    hull.add(p);
  }
  hull.removeLast();
  if (hull.length < 3) return const [];
  final out = <List<double>>[];
  for (var i = 0; i < hull.length; i++) {
    final prev = hull[(i - 1 + hull.length) % hull.length], cur = hull[i], next = hull[(i + 1) % hull.length];
    List<double> normal(List<double> a, List<double> b) {
      final dx = b[0] - a[0], dy = b[1] - a[1], len = math.sqrt(dx * dx + dy * dy);
      return [dy / len, -dx / len]; // outward for an anticlockwise ring
    }

    final n1 = normal(prev, cur), n2 = normal(cur, next);
    var bx = n1[0] + n2[0], by = n1[1] + n2[1];
    final bl = math.sqrt(bx * bx + by * by);
    bx /= bl;
    by /= bl;
    // Mitre the corner so both edges move out by the full margin; cap very sharp corners.
    final cosHalf = math.max(bx * n1[0] + by * n1[1], 0.5);
    final d = marginM / cosHalf;
    out.add([_r6(lat0 + (cur[1] + by * d) / mLat), _r6(lng0 + (cur[0] + bx * d) / mLng)]);
  }
  return out;
}
