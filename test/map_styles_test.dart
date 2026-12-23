import 'dart:convert';

import 'package:dumpster/config/map_styles.dart';
import 'package:dumpster/data/app_settings.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Automatic follows the app: light map in light mode, dark map in dark mode', () {
    expect(resolveMapStyle(MapStyle.standard, dark: false), MapStyle.light);
    expect(resolveMapStyle(MapStyle.standard, dark: true), MapStyle.dark);
    expect(map3d(MapStyle.standard, dark: false), map3d(MapStyle.light));
    expect(map3d(MapStyle.standard, dark: true), map3d(MapStyle.dark));
    expect(map3d(MapStyle.standard, dark: true).dark, isTrue);
    expect(map3d(MapStyle.standard, dark: false).dark, isFalse);
    expect(mapTiles(MapStyle.standard, dark: true).url, isNot(mapTiles(MapStyle.standard, dark: false).url));
  });

  test('a chosen style keeps its look in either mode', () {
    for (final style in [MapStyle.light, MapStyle.dark, MapStyle.streets, MapStyle.outdoors, MapStyle.satellite]) {
      expect(map3d(style, dark: true), map3d(style, dark: false), reason: style.name);
      expect(mapTiles(style, dark: true), mapTiles(style, dark: false), reason: style.name);
    }
    expect(map3d(MapStyle.light, dark: true).dark, isFalse);
    expect(map3d(MapStyle.dark, dark: false).dark, isTrue);
  });

  test("light and dark draw the app's own map, with the trip under its standing buildings", () {
    for (final style in [MapStyle.light, MapStyle.dark]) {
      final look = map3d(style);
      final document = jsonDecode(look.document) as Map<String, dynamic>;
      final layers = [for (final l in document['layers'] as List) l as Map<String, dynamic>];
      expect(look.styleUrl, isEmpty);
      expect(look.keepUrl, isNotEmpty, reason: 'its data is downloaded ahead of time');
      expect(layers.length, lessThan(20), reason: 'every layer costs time in each frame');
      expect({for (final l in layers) l['id']}.length, layers.length);
      expect(layers.any((l) => l['source-layer'] == 'poi'), isFalse);
      // Hidden until the map is tilted, and below every name.
      final buildings = layers.indexWhere((l) => l['id'] == look.buildingsLayer);
      expect((layers[buildings]['layout'] as Map)['visibility'], 'none');
      expect(layers.skip(buildings + 1).every((l) => l['type'] == 'symbol'), isTrue);
    }
    expect(map3d(MapStyle.light).document, isNot(map3d(MapStyle.dark).document));
  });

  test('a saved choice comes back, and an unknown one falls back to Automatic', () {
    for (final style in MapStyle.values) {
      expect(AppSettings.fromJson(AppSettings(mapStyle: style).toJson()).mapStyle, style);
    }
    expect(AppSettings.fromJson({'mapStyle': 'neon'}).mapStyle, MapStyle.standard);
  });
}
