import 'package:flutter/foundation.dart' show kReleaseMode;

import '../data/app_settings.dart';
import '../theme/tokens.dart' show AppColors;
import 'app_config.dart';
import 'map_document.dart';

/// Tiles for one map style: the URL template (empty = no map source) and the credit shown on the map.
typedef MapTiles = ({String url, String credit});

// Each style's tile URL is supplied with --dart-define and never committed. Check the provider's terms.
const _streetsUrl = String.fromEnvironment('TILE_URL_STREETS');
const _outdoorsUrl = String.fromEnvironment('TILE_URL_OUTDOORS');
const _satelliteUrl = String.fromEnvironment('TILE_URL_SATELLITE');
const _darkUrl = String.fromEnvironment('TILE_URL_DARK');

// Public tile servers: acceptable during development only, like [devTileUrl].
const _devStreets = 'https://a.tile.openstreetmap.fr/hot/{z}/{x}/{y}.png'; // the bare host now answers 404
const _devOutdoors = 'https://tile.opentopomap.org/{z}/{x}/{y}.png';
const _devSatellite = 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
const _devDark = 'https://basemaps.cartocdn.com/dark_all/{z}/{x}/{y}.png';

/// The look [style] stands for now: [MapStyle.standard] is the light map in light mode and the dark
/// map in dark mode ([dark], or the app's mode when null); every other style is itself.
MapStyle resolveMapStyle(MapStyle style, {bool? dark}) =>
    style == MapStyle.standard ? ((dark ?? AppColors.palette.dark) ? MapStyle.dark : MapStyle.light) : style;

/// The tiles for [style], in the app's mode when it is [MapStyle.standard]. A style with no URL of its
/// own in a release build uses the light map.
MapTiles mapTiles(MapStyle style, {bool? dark}) {
  String pick(String defined, String dev) => defined.isNotEmpty ? defined : (kReleaseMode ? '' : dev);
  final standard = (url: pick(tileUrl, devTileUrl), credit: tileAttribution);
  final MapTiles chosen = switch (resolveMapStyle(style, dark: dark)) {
    MapStyle.standard || MapStyle.light => standard,
    MapStyle.dark => (url: pick(_darkUrl, _devDark), credit: '© OpenStreetMap contributors © CARTO'),
    MapStyle.streets => (url: pick(_streetsUrl, _devStreets), credit: '© OpenStreetMap contributors, HOT'),
    MapStyle.outdoors => (url: pick(_outdoorsUrl, _devOutdoors), credit: '© OpenStreetMap contributors, OpenTopoMap'),
    MapStyle.satellite => (url: pick(_satelliteUrl, _devSatellite), credit: '© Esri, Maxar, Earthstar Geographics'),
  };
  return chosen.url.isEmpty ? standard : chosen;
}

// The 3D map draws the app's own quiet map (map_document.dart) for the light and dark styles, and
// lays the other styles' pictures flat with buildings from a vector tile set standing on them.
// OpenFreeMap needs no key; set these to move to another provider, and check its terms.
const _vectorUrl = String.fromEnvironment('MAP_VECTOR_URL', defaultValue: 'https://tiles.openfreemap.org/planet');
// A style document that uses the tiles of [_vectorUrl] and the letters of [_glyphsUrl]: the map engine
// downloads an area ahead of time by a document's address, and the app's own map has none.
const _keepUrl = String.fromEnvironment(
  'MAP_KEEP_STYLE_URL',
  defaultValue: 'https://tiles.openfreemap.org/styles/liberty',
);
// A provider's style document to draw instead of the app's own map (empty = the app's own).
const _styleUrl = String.fromEnvironment('MAP_STYLE_URL');
// The same for the dark map. Its flat buildings are stood up by the app from the style's vector
// source named here (empty = flat buildings).
const _darkStyleUrl = String.fromEnvironment('MAP_STYLE_URL_DARK');
const _darkBuildingsSource = String.fromEnvironment('MAP_STYLE_DARK_BUILDINGS_SOURCE', defaultValue: 'openmaptiles');
const _styleCredit = String.fromEnvironment(
  'MAP_STYLE_ATTRIBUTION',
  defaultValue: '© OpenFreeMap © OpenMapTiles © OpenStreetMap contributors',
);
// The style's layer of standing buildings. The route is drawn right under it, so buildings in
// front of a road hide it as they would in the street. Empty = the route is drawn over everything.
const _buildingsLayer = String.fromEnvironment('MAP_STYLE_BUILDINGS_LAYER', defaultValue: 'building-3d');
const _buildingsUrl = String.fromEnvironment('MAP_BUILDINGS_URL', defaultValue: 'https://tiles.openfreemap.org/planet');

// The letters the 3D map writes the trip's road names in: a font stack the glyph server below has.
// A style document brings its own glyph server, so the font must be one that style's server has.
const _labelFont = String.fromEnvironment('MAP_LABEL_FONT', defaultValue: 'Noto Sans Bold');
const _glyphsUrl = String.fromEnvironment(
  'MAP_GLYPHS_URL',
  defaultValue: 'https://tiles.openfreemap.org/fonts/{fontstack}/{range}.pbf',
);

/// What the 3D map draws: the app's own map in [document], a style document at [styleUrl], or, when
/// both are empty, the pictures at [tilesUrl] with the buildings of the tile set at [buildingsUrl] (empty = none). Labels the
/// app writes on the map use [labelFont], from [glyphsUrl] when the map is pictures. [dark] maps
/// get light labels on dark halos. [extrudeFrom] names the style's vector source whose flat
/// buildings the app stands up in 3D (empty = the style has its own, or none). [keepUrl] is the style
/// document whose map data is downloaded ahead of time (empty = none).
typedef Map3d = ({
  bool dark,
  String extrudeFrom,
  String document,
  String keepUrl,
  String styleUrl,
  String tilesUrl,
  String buildingsUrl,
  String buildingsLayer,
  String credit,
  String labelFont,
  String glyphsUrl,
});

Map3d _ownMap(bool dark) => (
  dark: dark,
  extrudeFrom: '',
  document: mapDocument(dark: dark, tiles: _vectorUrl, glyphs: _glyphsUrl),
  keepUrl: _keepUrl,
  styleUrl: '',
  tilesUrl: '',
  buildingsUrl: '',
  buildingsLayer: standingBuildings,
  credit: _styleCredit,
  labelFont: _labelFont,
  glyphsUrl: _glyphsUrl,
);
final _ownLight = _ownMap(false), _ownDark = _ownMap(true); // written once

/// The 3D map for [style], in the app's mode when it is [MapStyle.standard]. A style with no pictures
/// of its own uses the light map.
Map3d map3d(MapStyle style, {bool? dark}) {
  final look = resolveMapStyle(style, dark: dark);
  if (look == MapStyle.dark) {
    if (_darkStyleUrl.isEmpty) return _ownDark;
    return (
      dark: true,
      extrudeFrom: _darkBuildingsSource,
      document: '',
      keepUrl: _darkStyleUrl,
      styleUrl: _darkStyleUrl,
      tilesUrl: '',
      buildingsUrl: '',
      buildingsLayer: '', // the trip is drawn over everything: the stood-up buildings are added later
      credit: _styleCredit,
      labelFont: _labelFont,
      glyphsUrl: _glyphsUrl,
    );
  }
  final tiles = mapTiles(look);
  final light = look == MapStyle.light || tiles.url == mapTiles(MapStyle.light).url;
  if (light && _styleUrl.isEmpty) return _ownLight;
  return light
      ? (
          dark: false,
          extrudeFrom: '',
          document: '',
          keepUrl: _styleUrl,
          styleUrl: _styleUrl,
          tilesUrl: '',
          buildingsUrl: '',
          buildingsLayer: _buildingsLayer,
          credit: _styleCredit,
          labelFont: _labelFont,
          glyphsUrl: _glyphsUrl,
        )
      : (
          dark: false,
          extrudeFrom: '',
          document: '',
          keepUrl: '',
          styleUrl: '',
          tilesUrl: tiles.url,
          buildingsUrl: _buildingsUrl,
          buildingsLayer: _buildingsUrl.isEmpty ? '' : standingBuildings,
          credit: '${tiles.credit} © OpenMapTiles',
          labelFont: _labelFont,
          glyphsUrl: _glyphsUrl,
        );
}
