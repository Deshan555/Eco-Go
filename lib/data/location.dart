import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

enum LocationStatus { ok, denied, off, failed }

class LocationResult {
  const LocationResult(this.status, [this.position]);
  final LocationStatus status;
  final LatLng? position; // set when status is ok
}

/// Where the phone is. The app reads it only to suggest the nearest collection route
/// and to place the pin on a report; alerts always follow the service address.
abstract interface class LocationService {
  /// True when the app may read the location without showing the system prompt.
  Future<bool> allowed();

  /// Reads the location once. With [ask] the system permission prompt may be shown;
  /// without it a missing permission returns [LocationStatus.denied] silently.
  Future<LocationResult> current({required bool ask});
}

class DeviceLocationService implements LocationService {
  const DeviceLocationService();

  static const freshFixTimeout = Duration(seconds: 10);

  static bool _granted(LocationPermission p) => p == LocationPermission.always || p == LocationPermission.whileInUse;

  @override
  Future<bool> allowed() async {
    try {
      return _granted(await Geolocator.checkPermission());
    } on Object {
      return false;
    }
  }

  @override
  Future<LocationResult> current({required bool ask}) async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return const LocationResult(LocationStatus.off);
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied && ask) permission = await Geolocator.requestPermission();
      if (!_granted(permission)) return const LocationResult(LocationStatus.denied);
      // A fresh fix if one arrives in time; otherwise the phone's last known position.
      Position? p;
      try {
        p = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
        ).timeout(freshFixTimeout);
      } on Object {
        p = await Geolocator.getLastKnownPosition();
      }
      if (p == null) return const LocationResult(LocationStatus.failed);
      return LocationResult(LocationStatus.ok, LatLng(p.latitude, p.longitude));
    } on Object {
      return const LocationResult(LocationStatus.failed);
    }
  }
}
