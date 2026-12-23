import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../config/map_styles.dart';
import '../../data/app_settings.dart' show MapStyle;
import '../../data/map_cache.dart';
import '../../theme/tokens.dart';

/// The flat map of the small still previews, and its saved tiles. With route_map.dart, the only
/// files that import a map package.
///
/// The saved map: tiles are written to the phone when first shown and read from there afterwards,
/// so the map opens quickly, uses less data and still shows visited areas with no connection.
class MapTileCache {
  MapTileCache._();

  static MapCachingProvider _open(MapCacheSettings s) => BuiltInMapCachingProvider.getOrCreateInstance(
    cacheDirectory: s.directory,
    maxCacheSize: s.maxBytes,
    overrideFreshAge: s.freshFor,
    tileKeyGenerator: (url) => BuiltInMapCachingProvider.uuidTileKeyGenerator(stableTileUrl(url)),
  );

  /// A tile provider that reads from and writes to the saved map.
  static TileProvider provider(MapCacheSettings s) => NetworkTileProvider(cachingProvider: _SavedMap(s));

  /// Deletes every saved tile. The next map view downloads what it shows again.
  static Future<void> clear(MapCacheSettings s) async {
    final cache = _open(s);
    if (cache is BuiltInMapCachingProvider) await cache.destroy(deleteCache: true);
  }
}

/// Looks the cache up on every read and write, so a map that is already open keeps saving
/// tiles after the cache was cleared (clearing closes the instance it was using).
class _SavedMap implements MapCachingProvider {
  const _SavedMap(this.settings);
  final MapCacheSettings settings;

  @override
  bool get isSupported => MapTileCache._open(settings).isSupported;

  @override
  Future<CachedMapTile?> getTile(String url) => MapTileCache._open(settings).getTile(url);

  @override
  Future<void> putTile({required String url, required CachedMapTileMetadata metadata, Uint8List? bytes}) =>
      MapTileCache._open(settings).putTile(url: url, metadata: metadata, bytes: bytes);
}

/// The map's pictures. Those of the light map are softened towards the 3D map's quiet greys, so what
/// is drawn on them (the pin, the route) stands out; every other style is shown as it is.
class _Ground extends StatelessWidget {
  const _Ground(this.tileUrl, this.cache);
  final String tileUrl;
  final MapCacheSettings cache;

  /// Two fifths of the colour, and paler: 0.8 of the strength, lifted by 48 of 255.
  static const _soft = ColorFilter.matrix([
    0.422, 0.343, 0.035, 0, 48, //
    0.102, 0.663, 0.035, 0, 48, //
    0.102, 0.343, 0.355, 0, 48, //
    0, 0, 0, 1, 0, //
  ]);

  @override
  Widget build(BuildContext context) {
    final tiles = TileLayer(
      urlTemplate: tileUrl,
      userAgentPackageName: 'com.eimsky.dumpster',
      maxNativeZoom: 19,
      tileProvider: MapTileCache.provider(cache),
    );
    return tileUrl == mapTiles(MapStyle.light).url ? ColorFiltered(colorFilter: _soft, child: tiles) : tiles;
  }
}

/// A still map centred on [point] with [pin] over it: no panning, no zooming.
/// With no map source the pin sits on the plain map-placeholder colour.
class MapPreview extends StatelessWidget {
  const MapPreview({
    super.key,
    required this.point,
    required this.pin,
    required this.tileUrl,
    required this.cache,
    this.zoom = 16,
  });
  final LatLng point;
  final Widget pin;
  final String tileUrl;
  final MapCacheSettings cache;
  final double zoom;

  @override
  Widget build(BuildContext context) => FlutterMap(
    key: ValueKey((point, tileUrl)),
    options: MapOptions(
      initialCenter: point,
      initialZoom: zoom,
      backgroundColor: AppColors.mapBackground,
      backgroundGridOptions: null, // tiles still loading show the plain map colour
      interactionOptions: const InteractionOptions(flags: InteractiveFlag.none),
    ),
    children: [
      if (tileUrl.isNotEmpty) _Ground(tileUrl, cache),
      MarkerLayer(
        markers: [Marker(point: point, width: 40, height: 40, child: pin)],
      ),
    ],
  );
}

/// One route on a flat map that can be moved and zoomed: its line, with its stops on it, framed
/// to fit when it opens. With no map source the route sits on the plain map-placeholder colour.
class RoutePreview extends StatelessWidget {
  const RoutePreview({
    super.key,
    required this.path,
    required this.stops,
    required this.tileUrl,
    required this.cache,
    this.padding = const EdgeInsets.all(36),
    this.color = AppColors.truckPath,
  });
  final List<LatLng> path, stops;
  final String tileUrl;
  final MapCacheSettings cache;
  final EdgeInsets padding; // room around the route when it is framed
  final Color color; // the route line: its ward's colour, as in the CMC stop viewer

  @override
  Widget build(BuildContext context) {
    final points = [...path, ...stops];
    return FlutterMap(
      key: ValueKey((path.firstOrNull, path.length, tileUrl)),
      options: MapOptions(
        initialCenter: points.firstOrNull ?? const LatLng(6.94, 79.86),
        initialZoom: 15,
        initialCameraFit: points.length < 2
            ? null
            : CameraFit.coordinates(coordinates: points, padding: padding, maxZoom: 17),
        minZoom: 11,
        maxZoom: 19,
        backgroundColor: AppColors.mapBackground,
        backgroundGridOptions: null, // tiles still loading show the plain map colour
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
      ),
      children: [
        if (tileUrl.isNotEmpty) _Ground(tileUrl, cache),
        if (path.length > 1)
          PolylineLayer(
            polylines: [Polyline(points: path, color: color, strokeWidth: 4.5)],
          ),
        CircleLayer(
          circles: [
            for (final s in stops)
              CircleMarker(point: s, radius: 4.5, color: AppColors.raised, borderColor: color, borderStrokeWidth: 2.5),
          ],
        ),
      ],
    );
  }
}

/// Moves a [PinPickerMap] from outside, e.g. to the phone's location.
class PinMapController {
  MapController? _map;

  void moveTo(LatLng point, {double zoom = 17}) => _map?.move(point, zoom);
}

/// A flat map that can be moved and zoomed under a pin that stays in the middle: the point under
/// the pin is the one picked. [onMoved] is called with it every time the map moves, with whether
/// the person moved it (rather than [PinMapController.moveTo]).
class PinPickerMap extends StatefulWidget {
  const PinPickerMap({
    super.key,
    required this.initial,
    required this.tileUrl,
    required this.cache,
    required this.onMoved,
    this.controller,
    this.zoom = 16.5,
  });
  final LatLng initial;
  final String tileUrl;
  final MapCacheSettings cache;
  final void Function(LatLng point, bool byUser) onMoved;
  final PinMapController? controller;
  final double zoom;

  @override
  State<PinPickerMap> createState() => _PinPickerMapState();
}

class _PinPickerMapState extends State<PinPickerMap> {
  final _map = MapController();

  @override
  void initState() {
    super.initState();
    widget.controller?._map = _map;
  }

  @override
  void dispose() {
    if (widget.controller?._map == _map) widget.controller?._map = null;
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FlutterMap(
    mapController: _map,
    options: MapOptions(
      initialCenter: widget.initial,
      initialZoom: widget.zoom,
      minZoom: 11,
      maxZoom: 19,
      backgroundColor: AppColors.mapBackground,
      backgroundGridOptions: null, // tiles still loading show the plain map colour
      interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
      onPositionChanged: (camera, byUser) => widget.onMoved(camera.center, byUser),
    ),
    children: [if (widget.tileUrl.isNotEmpty) _Ground(widget.tileUrl, widget.cache)],
  );
}
