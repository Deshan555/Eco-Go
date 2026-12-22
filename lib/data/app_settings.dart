import 'package:flutter/foundation.dart';

/// light, dark, or whatever the phone uses.
enum Appearance { system, light, dark }

enum ColourStyle { mono, pastel }

/// The app's typeface. Poppins, Inter, Roboto, DM Sans and Geist ship with the app; SF Pro is Apple's
/// system font, which may only be used on Apple devices, so elsewhere [family] gives Poppins.
enum AppFont {
  poppins('Poppins'),
  inter('Inter'),
  roboto('Roboto'),
  dmSans('DM Sans'),
  geist('Geist'),
  sfPro('SF Pro');

  const AppFont(this.label);
  final String label; // its own name, the same in every language

  /// Whether this phone has the font: SF Pro only on Apple devices.
  bool get available => this != sfPro || onApple;

  /// The font family to draw text in. CupertinoSystemText is Apple's system font (San Francisco).
  String get family => switch (this) {
    poppins => 'Poppins',
    inter => 'Inter',
    roboto => 'Roboto',
    dmSans => 'DMSans',
    geist => 'Geist',
    sfPro => onApple ? 'CupertinoSystemText' : 'Poppins',
  };
}

bool get onApple => switch (defaultTargetPlatform) {
  TargetPlatform.iOS || TargetPlatform.macOS => true,
  _ => false,
};

/// The maps' look. [standard] follows the app: [light] in light mode, [dark] in dark mode. Any other
/// choice keeps its look whatever the app's mode.
enum MapStyle { standard, light, dark, streets, outdoors, satellite }

/// What the Track map's camera does by itself while it follows: keeps the truck in the middle, rides
/// behind the truck and turns with it, or keeps the truck and the citizen's address both in view.
enum AutoCamera { truck, drive, trip }

/// Choices from Profile > App and Profile > Accessibility. Saved on the phone; they apply to the
/// whole app at once, on top of the phone's own accessibility settings.
class AppSettings {
  const AppSettings({
    this.appearance = Appearance.system,
    this.colourStyle = ColourStyle.mono,
    this.font = AppFont.poppins,
    this.mapStyle = MapStyle.standard,
    this.map3d = true,
    this.autoCamera = AutoCamera.truck,
    this.textScale = 1,
    this.boldText = false,
    this.wideSpacing = false,
    this.highContrast = false,
    this.reduceMotion = false,
    this.navLabels = false,
    this.longToasts = false,
    this.haptics = false,
    this.devBubble = false,
    this.simpleMode = false,
    this.monthSchedule = false,
  });

  final Appearance appearance;
  final ColourStyle colourStyle;
  final AppFont font;
  final MapStyle mapStyle;
  final bool map3d; // the Track map leans over and buildings stand up; false = seen from straight above
  final AutoCamera autoCamera;
  final double textScale; // one of [textScales]
  final bool boldText, wideSpacing, highContrast, reduceMotion, navLabels, longToasts, haptics;
  final bool simpleMode; // a short Home, larger text, and names on the bottom bar
  final bool monthSchedule; // Schedule shows the whole month instead of the week
  final bool devBubble; // the developer circle over every screen (demo builds)

  /// The names under the bottom bar's icons: their own option, and part of Simple mode.
  bool get showNavLabels => navLabels || simpleMode;

  /// The app's own text size: Simple mode makes the chosen one a step larger.
  double get appTextScale => simpleMode ? textScale * 1.15 : textScale;

  static const textScales = [0.8, 0.9, 1.0, 1.25, 1.5];

  AppSettings copyWith({
    Appearance? appearance,
    ColourStyle? colourStyle,
    AppFont? font,
    MapStyle? mapStyle,
    bool? map3d,
    AutoCamera? autoCamera,
    double? textScale,
    bool? boldText,
    bool? wideSpacing,
    bool? highContrast,
    bool? reduceMotion,
    bool? navLabels,
    bool? longToasts,
    bool? haptics,
    bool? devBubble,
    bool? simpleMode,
    bool? monthSchedule,
  }) => AppSettings(
    appearance: appearance ?? this.appearance,
    colourStyle: colourStyle ?? this.colourStyle,
    font: font ?? this.font,
    mapStyle: mapStyle ?? this.mapStyle,
    map3d: map3d ?? this.map3d,
    autoCamera: autoCamera ?? this.autoCamera,
    textScale: textScale ?? this.textScale,
    boldText: boldText ?? this.boldText,
    wideSpacing: wideSpacing ?? this.wideSpacing,
    highContrast: highContrast ?? this.highContrast,
    reduceMotion: reduceMotion ?? this.reduceMotion,
    navLabels: navLabels ?? this.navLabels,
    longToasts: longToasts ?? this.longToasts,
    haptics: haptics ?? this.haptics,
    devBubble: devBubble ?? this.devBubble,
    simpleMode: simpleMode ?? this.simpleMode,
    monthSchedule: monthSchedule ?? this.monthSchedule,
  );

  static T _pick<T extends Enum>(List<T> values, Object? name, T fallback) =>
      values.where((v) => v.name == name).firstOrNull ?? fallback;

  factory AppSettings.fromJson(Map<String, dynamic> j) {
    final scale = (j['textScale'] as num?)?.toDouble() ?? 1;
    return AppSettings(
      appearance: _pick(Appearance.values, j['appearance'], Appearance.system),
      colourStyle: _pick(ColourStyle.values, j['colourStyle'], ColourStyle.mono),
      font: _pick(AppFont.values, j['font'], AppFont.poppins),
      mapStyle: _pick(MapStyle.values, j['mapStyle'], MapStyle.standard),
      map3d: j['map3d'] != false,
      autoCamera: _pick(AutoCamera.values, j['autoCamera'], AutoCamera.truck),
      textScale: textScales.contains(scale) ? scale : 1,
      boldText: j['boldText'] == true,
      wideSpacing: j['wideSpacing'] == true,
      highContrast: j['highContrast'] == true,
      reduceMotion: j['reduceMotion'] == true,
      navLabels: j['navLabels'] == true,
      longToasts: j['longToasts'] == true,
      haptics: j['haptics'] == true,
      devBubble: j['devBubble'] == true,
      simpleMode: j['simpleMode'] == true,
      monthSchedule: j['monthSchedule'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
    'appearance': appearance.name,
    'colourStyle': colourStyle.name,
    'font': font.name,
    'mapStyle': mapStyle.name,
    'map3d': map3d,
    'autoCamera': autoCamera.name,
    'textScale': textScale,
    'boldText': boldText,
    'wideSpacing': wideSpacing,
    'highContrast': highContrast,
    'reduceMotion': reduceMotion,
    'navLabels': navLabels,
    'longToasts': longToasts,
    'haptics': haptics,
    'devBubble': devBubble,
    'simpleMode': simpleMode,
    'monthSchedule': monthSchedule,
  };
}

/// A place the citizen saved: one of their collection addresses ("My places" on Home). The one in
/// use is the profile's address; tapping another place makes it the one in use.
///
/// [roadId] and [wardCode] are the collection road; [address] is that road's name and ward as
/// shown. Places saved before they were collection addresses have no road and must be edited
/// before they can be used. [lat] and [lng] are set only when picked from the suggestions or from
/// the phone's location.
class SavedAddress {
  const SavedAddress({
    required this.id,
    required this.label,
    required this.address,
    this.houseNo = '',
    this.wardCode = '',
    this.roadId = '',
    this.lat,
    this.lng,
  });

  /// The address in use when it was never saved as a place (set in Profile, or a sample profile).
  static const currentId = 'current';

  final String id, label, address, houseNo, wardCode, roadId;
  final double? lat, lng;
  bool get located => lat != null && lng != null;
  bool get hasRoad => roadId.isNotEmpty && wardCode.isNotEmpty;
  bool isAt({required String houseNo, required String wardCode, required String roadId}) =>
      hasRoad && this.roadId == roadId && this.wardCode == wardCode && this.houseNo == houseNo;

  SavedAddress moveTo({required String houseNo, required String wardCode, required String roadId}) => SavedAddress(
    id: id,
    label: label,
    // The road changed: its name is looked up again where it is shown.
    address: roadId == this.roadId ? address : '',
    houseNo: houseNo,
    wardCode: wardCode,
    roadId: roadId,
    lat: roadId == this.roadId ? lat : null,
    lng: roadId == this.roadId ? lng : null,
  );

  factory SavedAddress.fromJson(Map<String, dynamic> j) => SavedAddress(
    id: j['id'] as String,
    label: j['label'] as String,
    address: j['address'] as String,
    houseNo: j['houseNo'] as String? ?? '',
    wardCode: j['wardCode'] as String? ?? '',
    roadId: j['roadId'] as String? ?? '',
    lat: (j['lat'] as num?)?.toDouble(),
    lng: (j['lng'] as num?)?.toDouble(),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'address': address,
    'houseNo': houseNo,
    'wardCode': wardCode,
    'roadId': roadId,
    'lat': lat,
    'lng': lng,
  };
}
