import 'package:latlong2/latlong.dart';

import '../config/categories.dart';

enum Shift { day, night }

typedef TimeWindow = ({DateTime start, DateTime end});

class GeoBox {
  const GeoBox(this.south, this.west, this.north, this.east);
  final double south, west, north, east;
  static GeoBox? fromJson(Object? j) {
    if (j is! List) return null;
    final v = j.cast<num>();
    return GeoBox(v[0].toDouble(), v[1].toDouble(), v[2].toDouble(), v[3].toDouble());
  }
}

class Ward {
  const Ward({
    required this.code,
    required this.name,
    required this.routeIds,
    this.unsurveyedIds = const [],
    this.bbox,
    this.boundary = const [],
  });
  final String code, name;
  final List<String> routeIds;
  final List<String> unsurveyedIds; // council roads in the ward with no route data yet
  final GeoBox? bbox;

  /// The outer bound of the area this ward's surveyed routes cover; empty when unknown.
  final List<LatLng> boundary;
  factory Ward.fromJson(Map<String, dynamic> j) => Ward(
    code: j['code'] as String,
    name: j['name'] as String,
    routeIds: (j['routeIds'] as List).cast<String>(),
    unsurveyedIds: (j['unsurveyedIds'] as List? ?? const []).cast<String>(),
    bbox: GeoBox.fromJson(j['bbox']),
    boundary: [
      for (final p in j['boundary'] as List? ?? const [])
        LatLng(((p as List)[0] as num).toDouble(), (p[1] as num).toDouble()),
    ],
  );
}

class RouteSummary {
  const RouteSummary({
    required this.id,
    required this.name,
    required this.wards,
    required this.shifts,
    required this.stopCount,
    required this.distanceM,
    this.bbox,
    this.surveyed = true,
  });
  final String id, name;
  final List<String> wards;
  final List<Shift> shifts; // empty in the source = treat as day
  final int stopCount, distanceM;
  final GeoBox? bbox;
  final bool surveyed; // false for council roads with no route data yet
  factory RouteSummary.fromJson(Map<String, dynamic> j, {bool surveyed = true}) => RouteSummary(
    id: j['id'] as String,
    name: j['name'] as String,
    wards: (j['wards'] as List).cast<String>(),
    shifts: [for (final s in (j['shifts'] as List? ?? const [])) s == 'N' ? Shift.night : Shift.day],
    stopCount: j['stopCount'] as int? ?? 0,
    distanceM: j['distanceM'] as int? ?? 0,
    bbox: GeoBox.fromJson(j['bbox']),
    surveyed: surveyed,
  );
}

class Stop {
  const Stop({required this.id, required this.seq, required this.position});
  final String id;
  final int seq;
  final LatLng position;
  factory Stop.fromJson(Map<String, dynamic> j) => Stop(
    id: j['id'] as String,
    seq: j['seq'] as int,
    position: LatLng((j['lat'] as num).toDouble(), (j['lng'] as num).toDouble()),
  );
}

/// A collection route near a point, with the ward whose survey contains it.
class NearestRoute {
  const NearestRoute({required this.route, required this.ward, required this.distanceM, this.covered = false});
  final RouteSummary route;
  final Ward ward;
  final double distanceM; // from the point to the nearest part of the route's line
  final bool covered; // the point is inside the outer bound of [ward]
}

class RouteGeometry {
  const RouteGeometry({required this.id, required this.stops, required this.path});
  final String id;
  final List<Stop> stops;
  final List<LatLng> path;
  factory RouteGeometry.fromJson(Map<String, dynamic> j) => RouteGeometry(
    id: j['id'] as String,
    stops: [for (final s in j['stops'] as List) Stop.fromJson(s as Map<String, dynamic>)],
    path: [for (final p in j['path'] as List) LatLng((p[0] as num).toDouble(), (p[1] as num).toDouble())],
  );
}

class Vehicle {
  const Vehicle({required this.operator, required this.name, required this.plate});
  final String operator, name, plate;
  factory Vehicle.fromJson(Map<String, dynamic> j) =>
      Vehicle(operator: j['operator'] as String, name: j['name'] as String, plate: j['plate'] as String? ?? '');
  String get line => [operator, name, plate].where((s) => s.isNotEmpty).join(' · ');
}

class Trip {
  const Trip({required this.id, required this.vehicle, required this.roadIds, this.startMinute = 7 * 60});
  final String id;
  final int startMinute; // when the truck sets off, in minutes after midnight: the same on every collection day
  final Vehicle vehicle;
  final List<String> roadIds;
}

/// One calendar day of the collection schedule for a ward.
class DayPlan {
  const DayPlan({required this.date, required this.category, required this.window, this.movedHere = false});
  final DateTime date;
  final CategoryId? category; // null = no collection
  final TimeWindow window;
  final bool movedHere; // true when a holiday moved a collection onto this day
}

/// A holiday change: the collection on [date] moves to [movedTo].
class ScheduleException {
  const ScheduleException({required this.date, required this.movedTo, required this.category, required this.titleKey});
  final DateTime date, movedTo;
  final CategoryId category;
  final String titleKey;
}

class Profile {
  const Profile({
    required this.name,
    required this.phone,
    required this.houseNo,
    required this.wardCode,
    required this.roadId,
    required this.city,
    this.locale = 'en',
    this.email = '',
    this.picture,
  });
  final String name, phone, houseNo, wardCode, roadId, city, locale, email;

  /// The profile picture: `avatar:N` for a built-in avatar, otherwise the path of a photo kept by the app.
  final String? picture;

  Profile withPicture(String? picture) => Profile(
    name: name,
    phone: phone,
    houseNo: houseNo,
    wardCode: wardCode,
    roadId: roadId,
    city: city,
    locale: locale,
    email: email,
    picture: picture,
  );

  Profile copyWith({String? wardCode, String? roadId, String? locale, String? houseNo}) => Profile(
    name: name,
    phone: phone,
    houseNo: houseNo ?? this.houseNo,
    wardCode: wardCode ?? this.wardCode,
    roadId: roadId ?? this.roadId,
    city: city,
    locale: locale ?? this.locale,
    email: email,
    picture: picture,
  );

  Profile withIdentity({required String name, required String phone, String? email}) => Profile(
    name: name,
    phone: phone,
    houseNo: houseNo,
    wardCode: wardCode,
    roadId: roadId,
    city: city,
    locale: locale,
    email: email ?? this.email,
    picture: picture,
  );

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
    name: j['name'] as String,
    phone: j['phone'] as String,
    houseNo: j['houseNo'] as String? ?? '',
    wardCode: j['wardCode'] as String,
    roadId: j['roadId'] as String,
    city: j['city'] as String? ?? '',
    locale: j['locale'] as String? ?? 'en',
    email: j['email'] as String? ?? '',
    picture: j['picture'] as String?,
  );
  Map<String, dynamic> toJson() => {
    'name': name, 'phone': phone, 'houseNo': houseNo, 'wardCode': wardCode, //
    'roadId': roadId, 'city': city, 'locale': locale, 'email': email, 'picture': picture,
  };
}

class ReminderSettings {
  const ReminderSettings({required this.on, required this.option});
  final Map<String, bool> on;
  final Map<String, String> option;

  bool isOn(String id) => on[id] ?? false;

  ReminderSettings toggle(String id) => ReminderSettings(on: {...on, id: !isOn(id)}, option: option);
  ReminderSettings pick(String id, String value) => ReminderSettings(on: on, option: {...option, id: value});

  factory ReminderSettings.fromJson(Map<String, dynamic> j) => ReminderSettings(
    on: (j['on'] as Map<String, dynamic>).cast<String, bool>(),
    option: (j['option'] as Map<String, dynamic>).cast<String, String>(),
  );
  Map<String, dynamic> toJson() => {'on': on, 'option': option};
}

class Report {
  const Report({
    required this.ref,
    required this.topicId,
    required this.place,
    required this.createdAt,
    required this.status,
    this.collectionLabel,
    this.photoPath,
    this.note = '',
    this.contact = 'sms',
    this.lat,
    this.lng,
  });
  final String ref, topicId, place, note, contact;
  final DateTime createdAt;
  final int status; // index into report_steps.json
  final String? collectionLabel, photoPath;
  final double? lat, lng;

  factory Report.fromJson(Map<String, dynamic> j) => Report(
    ref: j['ref'] as String,
    topicId: j['topicId'] as String,
    place: j['place'] as String,
    createdAt: DateTime.parse(j['createdAt'] as String),
    status: j['status'] as int,
    collectionLabel: j['collectionLabel'] as String?,
    photoPath: j['photoPath'] as String?,
    note: j['note'] as String? ?? '',
    contact: j['contact'] as String? ?? 'sms',
    lat: (j['lat'] as num?)?.toDouble(),
    lng: (j['lng'] as num?)?.toDouble(),
  );
  Map<String, dynamic> toJson() => {
    'ref': ref,
    'topicId': topicId,
    'place': place,
    'createdAt': createdAt.toIso8601String(), //
    'status': status,
    'collectionLabel': collectionLabel,
    'photoPath': photoPath,
    'note': note,
    'contact': contact, 'lat': lat, 'lng': lng,
  };
}

class AlertItem {
  const AlertItem({
    required this.id,
    required this.at,
    required this.titleKey,
    required this.bodyKey,
    required this.icon,
    required this.tone,
    required this.target,
    this.params = const {},
    this.seedRead = false,
  });
  final String id, titleKey, bodyKey, icon, tone, target;
  final DateTime at;
  final Map<String, String> params;
  final bool seedRead;

  factory AlertItem.fromJson(Map<String, dynamic> j) => AlertItem(
    id: j['id'] as String,
    at: DateTime.parse(j['at'] as String),
    titleKey: j['titleKey'] as String,
    bodyKey: j['bodyKey'] as String,
    icon: j['icon'] as String,
    tone: j['tone'] as String,
    target: j['target'] as String,
    params: (j['params'] as Map<String, dynamic>? ?? const {}).cast<String, String>(),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'at': at.toIso8601String(),
    'titleKey': titleKey,
    'bodyKey': bodyKey, //
    'icon': icon, 'tone': tone, 'target': target, 'params': params,
  };
}
