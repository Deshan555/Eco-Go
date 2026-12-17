import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

enum PhotoState { none, uploading, done }

/// Where a report's location came from: the service address (the default), a road picked from
/// the list, or a pin placed on the map.
enum LocationSource { address, road, map }

@immutable
class ReportDraft {
  const ReportDraft({
    this.collection = 0,
    this.photo = PhotoState.none,
    this.photoPath,
    this.note = '',
    this.contact = 'sms',
    this.source = LocationSource.address,
    this.place,
    this.roadId,
    this.roadName,
    this.lat,
    this.lng,
  });
  final int collection; // index into the "Which collection?" options
  final PhotoState photo;
  final String? photoPath;
  final String note, contact;
  final LocationSource source;
  final String? place; // the location's name; null with the service address, which is read when shown
  final String? roadId, roadName; // the road the location is on: picked, nearest the pin, or the address's
  final double? lat, lng;

  LatLng? get point => lat == null || lng == null ? null : LatLng(lat!, lng!);

  ReportDraft copyWith({int? collection, PhotoState? photo, String? photoPath, String? note, String? contact}) =>
      ReportDraft(
        collection: collection ?? this.collection,
        photo: photo ?? this.photo,
        photoPath: photoPath ?? this.photoPath,
        note: note ?? this.note,
        contact: contact ?? this.contact,
        source: source,
        place: place,
        roadId: roadId,
        roadName: roadName,
        lat: lat,
        lng: lng,
      );

  /// Replaces the whole location: a field left out is cleared, not kept.
  ReportDraft withLocation(LocationSource source, {String? place, String? roadId, String? roadName, LatLng? point}) =>
      ReportDraft(
        collection: collection,
        photo: photo,
        photoPath: photoPath,
        note: note,
        contact: contact,
        source: source,
        place: place,
        roadId: roadId,
        roadName: roadName,
        lat: point?.latitude,
        lng: point?.longitude,
      );
}
