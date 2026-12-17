import 'dart:ui' show Color;

/// The colour of each ward's routes, the same as in the CMC stop viewer (`WARD_COLORS` in
/// `CMC stop viewer.html`), so a route has one colour on the web and in the app. Change both together.
const wardColors = <String, Color>{
  'ALM': Color(0xFF1A73E8), // Aluthmawatha
  'BLM': Color(0xFF9334E6), // Bloemendhal
  'KTE': Color(0xFF00897B), // Kotahena East
  'KTW': Color(0xFFC5221F), // Kotahena West
  'LNP': Color(0xFFB8860B), // Lunupokuna
  'MHW': Color(0xFFE52592), // Mahawaththa
  'MOD': Color(0xFF12B5CB), // Modara
  'MTK': Color(0xFFE37400), // Mattakkuliya
};

/// A road in no known ward, as in the stop viewer.
const noWardColor = Color(0xFF5F6368);

/// The path colour of the routes of [wardCode].
Color wardColor(String? wardCode) => wardColors[wardCode?.toUpperCase()] ?? noWardColor;

/// A shade of [color] for text written on the map along its path: darker on a light map, readable on
/// its white halo; lighter on a [dark] map, on its dark halo.
Color wardLabelColor(Color color, {bool dark = false}) =>
    Color.lerp(color, dark ? const Color(0xFFFFFFFF) : const Color(0xFF000000), dark ? 0.35 : 0.3)!;
