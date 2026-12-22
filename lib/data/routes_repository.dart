import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import 'package:latlong2/latlong.dart';

import '../lib_util/geo.dart';
import '../lib_util/road_search.dart';
import 'models.dart';

abstract interface class RoutesRepository {
  Future<List<Ward>> wards();
  Future<List<RouteSummary>> routesInWard(String code);

  /// The council's roads in the ward that have no surveyed route yet.
  Future<List<RouteSummary>> unsurveyedInWard(String code);
  Future<RouteSummary?> route(String id);
  Future<RouteGeometry?> geometry(String wardCode, String routeId);

  /// Roads by name or ward, best match first, however they are spelled ([matchRoads]).
  Future<List<RouteSummary>> search(String query, {int limit = 20});

  /// The surveyed routes closest to [point], nearest first, each with its ward.
  Future<List<NearestRoute>> nearest(LatLng point, {int limit = 3});

  /// The wards whose outer bound contains [point]. Empty means outside every covered area.
  Future<List<Ward>> covering(LatLng point);
}

/// Reads the files produced by tool/build_routes.dart.
class AssetRoutesRepository implements RoutesRepository {
  AssetRoutesRepository({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;
  final AssetBundle _bundle;

  Future<_Index>? _index;
  final _geometry = <String, Future<Map<String, RouteGeometry>>>{};

  Future<_Index> _loadIndex() => _index ??= () async {
    final j = jsonDecode(await _bundle.loadString('assets/data/index.json')) as Map<String, dynamic>;
    final wards = [for (final w in j['wards'] as List) Ward.fromJson(w as Map<String, dynamic>)];
    final routes = [
      for (final r in j['routes'] as List) RouteSummary.fromJson(r as Map<String, dynamic>),
      for (final r in j['unsurveyed'] as List) RouteSummary.fromJson(r as Map<String, dynamic>, surveyed: false),
    ];
    return _Index(wards, {for (final r in routes) r.id: r});
  }();

  Future<Map<String, RouteGeometry>> _loadWard(String code) => _geometry[code] ??= () async {
    final j = jsonDecode(await _bundle.loadString('assets/data/wards/$code.json')) as Map<String, dynamic>;
    return {
      for (final r in j['routes'] as List) (r as Map<String, dynamic>)['id'] as String: RouteGeometry.fromJson(r),
    };
  }();

  @override
  Future<List<Ward>> wards() async => (await _loadIndex()).wards;

  @override
  Future<List<RouteSummary>> routesInWard(String code) async {
    final idx = await _loadIndex();
    final ward = idx.wards.where((w) => w.code == code).firstOrNull;
    return [for (final id in ward?.routeIds ?? const <String>[]) idx.routes[id]].nonNulls.toList();
  }

  @override
  Future<List<RouteSummary>> unsurveyedInWard(String code) async {
    final idx = await _loadIndex();
    final ward = idx.wards.where((w) => w.code == code).firstOrNull;
    return [for (final id in ward?.unsurveyedIds ?? const <String>[]) idx.routes[id]].nonNulls.toList();
  }

  @override
  Future<RouteSummary?> route(String id) async => (await _loadIndex()).routes[id];

  @override
  Future<RouteGeometry?> geometry(String wardCode, String routeId) async {
    final idx = await _loadIndex();
    if (!idx.wards.any((w) => w.code == wardCode)) return null;
    return (await _loadWard(wardCode))[routeId];
  }

  @override
  Future<List<RouteSummary>> search(String query, {int limit = 20}) async {
    if (query.trim().isEmpty) return const [];
    final idx = await _loadIndex();
    final wards = {for (final w in idx.wards) w.code: w.name};
    return matchRoads(
      query,
      idx.routes.values,
      name: (r) => r.name,
      area: (r) => r.wards.map((c) => wards[c] ?? '').join(' '),
      limit: limit,
    );
  }

  @override
  Future<List<NearestRoute>> nearest(LatLng point, {int limit = 3}) async {
    final idx = await _loadIndex();
    double toBox(GeoBox? b) => b == null ? 0 : metresToBox(point, b.south, b.west, b.north, b.east);
    // Closest wards first, so far-away ward files are usually never read.
    final wards = [...idx.wards]..sort((a, b) => toBox(a.bbox).compareTo(toBox(b.bbox)));
    final best = <String, NearestRoute>{}; // route id -> closest hit
    double cutoff() {
      if (best.length < limit) return double.infinity;
      final d = best.values.map((n) => n.distanceM).toList()..sort();
      return d[limit - 1];
    }

    for (final ward in wards) {
      if (toBox(ward.bbox) > cutoff()) break; // no route in this ward, or any later one, can be closer
      final geometry = await _loadWard(ward.code);
      for (final g in geometry.values) {
        final route = idx.routes[g.id];
        if (route == null) continue;
        if (toBox(route.bbox) > cutoff()) continue;
        final line = g.path.isNotEmpty ? g.path : [for (final s in g.stops) s.position];
        final d = metresToPath(point, line);
        final seen = best[g.id], covered = insideRing(point, ward.boundary);
        // A road shared by two wards is reported under the ward the point is in.
        if (seen == null || d < seen.distanceM || (d == seen.distanceM && covered && !seen.covered)) {
          best[g.id] = NearestRoute(route: route, ward: ward, distanceM: d, covered: covered);
        }
      }
    }
    final out = best.values.toList()..sort((a, b) => a.distanceM.compareTo(b.distanceM));
    return out.take(limit).toList();
  }

  @override
  Future<List<Ward>> covering(LatLng point) async => [
    for (final w in (await _loadIndex()).wards)
      if (insideRing(point, w.boundary)) w,
  ];
}

class _Index {
  const _Index(this.wards, this.routes);
  final List<Ward> wards;
  final Map<String, RouteSummary> routes;
}
