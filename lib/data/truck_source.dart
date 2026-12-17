import 'package:latlong2/latlong.dart';

class TruckFix {
  const TruckFix({required this.at, required this.position, required this.roadId, required this.progress});
  final DateTime at;
  final LatLng position;
  final String roadId;
  final double progress; // 0..1 along the trip
}

abstract interface class TruckSource {
  /// Emits a fix on every update, or null when the signal is lost.
  Stream<TruckFix?> watch(String tripId);
}

/// How often the source is expected to emit; the map animates the marker over this interval.
const truckFixInterval = Duration(seconds: 4);
