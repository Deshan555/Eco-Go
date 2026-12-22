import 'package:latlong2/latlong.dart';

import '../lib_util/geo.dart';
import 'models.dart';
import 'routes_repository.dart';

abstract interface class TripsRepository {
  /// The truck trip that serves [wardCode] on [shift], or null when the ward has no surveyed roads.
  ///
  /// When [roadId] is given and the configured trip does not visit it, the trip is
  /// derived from the ward's road list instead.
  Future<Trip?> tripFor(String wardCode, Shift shift, {String? roadId});
  Future<TripPlan?> plan(String wardCode, Shift shift, {String? roadId});

  /// The path of [trip] through its roads in [wardCode], or null when none of them has a line.
  Future<TripPlan?> planTrip(Trip trip, String wardCode);

  /// Every truck trip of [wardCode] on [shift], for the map of all trucks: the configured trips,
  /// then the ward's other roads, [perTruck] at a time in the ward's order, each with a truck.
  Future<List<Trip>> fleetOfWard(String wardCode, Shift shift, {int perTruck = 3});
}

/// One road of a trip, with where it starts and ends along the trip path (metres).
class TripRoad {
  const TripRoad({required this.route, required this.startM, required this.endM});
  final RouteSummary route;
  final double startM, endM;
}

/// A trip resolved to geometry: one continuous path through its roads.
class TripPlan {
  TripPlan({required this.trip, required this.roads, required this.path, required this.stops}) : cum = cumulative(path);
  final Trip trip;
  final List<TripRoad> roads;
  final List<LatLng> path, stops;
  final List<double> cum;

  double get lengthM => cum.isEmpty ? 0 : cum.last;

  /// When the truck sets off on the day of [day].
  DateTime startsOn(DateTime day) => DateTime(day.year, day.month, day.day, 0, trip.startMinute);

  /// When it reaches the end of the trip that day, at [speedMps].
  DateTime endsOn(DateTime day, double speedMps) => startsOn(day).add(Duration(seconds: (lengthM / speedMps).round()));

  /// How far along the trip the truck is at [now], in metres, by the clock alone: null before it has set
  /// off that day, and the whole length once it has finished.
  double? metresAt(DateTime now, double speedMps) {
    final since = now.difference(startsOn(now));
    return since.isNegative ? null : (since.inMilliseconds / 1000 * speedMps).clamp(0.0, lengthM);
  }

  LatLng positionAt(double m) => pointAt(path, cum, m);
  int indexOfRoad(String roadId) => roads.indexWhere((r) => r.route.id == roadId);

  /// Index of the road the truck is on (or heading to) at distance [m].
  int roadIndexAt(double m) {
    for (var i = 0; i < roads.length; i++) {
      if (m < roads[i].endM) return i;
    }
    return roads.length - 1;
  }

  /// The part of the path from distance [from] to [to]: one road of the trip, for its name on the map.
  List<LatLng> section(double from, double to) {
    if (path.length < 2 || to <= from) return const [];
    final a = from.clamp(0.0, lengthM), b = to.clamp(0.0, lengthM);
    final i = segmentAt(cum, a), j = segmentAt(cum, b);
    return [positionAt(a), ...path.sublist(i + 1, j + 1), positionAt(b)];
  }

  /// The path split at distance [m] into the part driven and the part ahead.
  (List<LatLng> passed, List<LatLng> ahead) split(double m) {
    if (path.length < 2) return (path, path);
    final d = m.clamp(0.0, lengthM);
    final i = segmentAt(cum, d);
    final p = positionAt(d);
    return ([...path.sublist(0, i + 1), p], [p, ...path.sublist(i + 1)]);
  }
}

/// Backed by assets/config/trips.json. Wards without an entry follow their route list in order.
class ConfigTripsRepository implements TripsRepository {
  ConfigTripsRepository(this._json, this._routes);
  final Map<String, dynamic> _json;
  final RoutesRepository _routes;
  final _plans = <String, Future<TripPlan?>>{};

  /// A trip's own start time ("07:00"), or its shift's.
  int _startMinute(Object? own, String tag) {
    final p = ((own ?? (_json['startTimes'] as Map<String, dynamic>)[tag]) as String).split(':');
    return int.parse(p[0]) * 60 + int.parse(p[1]);
  }

  @override
  Future<Trip?> tripFor(String wardCode, Shift shift, {String? roadId}) async {
    final tag = shift == Shift.night ? 'N' : 'D';
    final list = ((_json[wardCode] as Map<String, dynamic>?)?[tag] as List?)?.cast<Map<String, dynamic>>();
    final t = list?.where((t) => roadId == null || (t['roadIds'] as List).contains(roadId)).firstOrNull;
    if (t != null) {
      return Trip(
        id: t['id'] as String,
        vehicle: Vehicle.fromJson(t['vehicle'] as Map<String, dynamic>),
        roadIds: (t['roadIds'] as List).cast<String>(),
        startMinute: _startMinute(t['start'], tag),
      );
    }
    final roads = (await _routes.routesInWard(wardCode))
        .where((r) => r.surveyed && (r.shifts.isEmpty ? shift == Shift.day : r.shifts.contains(shift)));
    if (roads.isEmpty) return null;
    return Trip(
      id: 'trip-${wardCode.toLowerCase()}-${tag.toLowerCase()}',
      vehicle: Vehicle.fromJson(_json['defaultVehicle'] as Map<String, dynamic>),
      roadIds: [for (final r in roads) r.id],
      startMinute: _startMinute(null, tag),
    );
  }

  @override
  Future<TripPlan?> plan(String wardCode, Shift shift, {String? roadId}) =>
      _plans['$wardCode/${shift.name}/$roadId'] ??= _build(wardCode, shift, roadId);

  Future<TripPlan?> _build(String wardCode, Shift shift, String? roadId) async {
    final trip = await tripFor(wardCode, shift, roadId: roadId);
    return trip == null ? null : planTrip(trip, wardCode);
  }

  @override
  Future<List<Trip>> fleetOfWard(String wardCode, Shift shift, {int perTruck = 3}) async {
    final tag = shift == Shift.night ? 'N' : 'D';
    final configured = [
      for (final t
          in ((_json[wardCode] as Map<String, dynamic>?)?[tag] as List? ?? const []).cast<Map<String, dynamic>>())
        Trip(
          id: t['id'] as String,
          vehicle: Vehicle.fromJson(t['vehicle'] as Map<String, dynamic>),
          roadIds: (t['roadIds'] as List).cast<String>(),
          startMinute: _startMinute(t['start'], tag),
        ),
    ];
    final taken = {for (final t in configured) ...t.roadIds};
    final rest = [
      for (final r in await _routes.routesInWard(wardCode))
        if (r.surveyed && !taken.contains(r.id) && (r.shifts.isEmpty ? shift == Shift.day : r.shifts.contains(shift)))
          r.id,
    ];
    final fallback = _json['defaultVehicle'] as Map<String, dynamic>;
    final code = wardCode.toUpperCase();
    return [
      ...configured,
      for (var i = 0; i * perTruck < rest.length; i++)
        Trip(
          id: 'fleet-${wardCode.toLowerCase()}-${tag.toLowerCase()}-${i + 1}',
          vehicle: Vehicle(
            operator: fallback['operator'] as String,
            name: 'Truck $code-${(i + 1).toString().padLeft(2, '0')}',
            plate: '',
          ),
          roadIds: rest.sublist(i * perTruck, ((i + 1) * perTruck).clamp(0, rest.length)),
          startMinute: _startMinute(null, tag),
        ),
    ];
  }

  @override
  Future<TripPlan?> planTrip(Trip trip, String wardCode) async {
    final path = <LatLng>[], stops = <LatLng>[], roads = <TripRoad>[];
    var length = 0.0;
    for (final id in trip.roadIds) {
      final route = await _routes.route(id);
      final geo = await _routes.geometry(wardCode, id);
      if (route == null || geo == null || geo.path.isEmpty) continue;
      // Drive each road from whichever end is nearer to where the last one finished.
      var pts = geo.path;
      if (path.isNotEmpty && metresBetween(path.last, pts.last) < metresBetween(path.last, pts.first)) {
        pts = pts.reversed.toList();
      }
      if (path.isNotEmpty) length += metresBetween(path.last, pts.first);
      final start = length;
      for (var i = 1; i < pts.length; i++) {
        length += metresBetween(pts[i - 1], pts[i]);
      }
      path.addAll(pts);
      stops.addAll(geo.stops.map((s) => s.position));
      roads.add(TripRoad(route: route, startM: start, endM: length));
    }
    if (roads.isEmpty) return null;
    return TripPlan(trip: trip, roads: roads, path: path, stops: stops);
  }
}
