import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:maplibre/maplibre.dart';

import '../../config/map_document.dart';
import '../../config/map_styles.dart';
import '../../config/ward_colors.dart';
import '../../data/app_settings.dart' show AutoCamera;
import '../../i18n/strings.dart';
import '../../lib_util/geo.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_text.dart';
import '../../ui/controls.dart';
import 'markers.dart';

/// The 3D map's own store of map data on the phone: what it has shown is kept and read from
/// there afterwards, so the map opens quickly and still shows visited areas with no connection.
abstract final class Map3dCache {
  static Future<void> _with(Future<void> Function(OfflineManager) run) async {
    try {
      if (!OfflineManager.isSupported) return;
      final manager = await OfflineManager.createInstance();
      try {
        await run(manager);
      } finally {
        manager.dispose();
      }
    } on Object {
      // No map engine here (tests, an unsupported device): there is nothing to keep or clear.
    }
  }

  static int? _limit;

  /// Sets the largest size of the store. Asked of the engine once per size.
  static Future<void> limit(int bytes) async {
    if (_limit == bytes) return;
    _limit = bytes;
    await _with((m) => m.setMaximumAmbientCacheSize(bytes: bytes));
  }

  /// Deletes what the 3D map has kept and gives the space back to the phone.
  static Future<void> clear() {
    _kept.clear();
    return _with((m) async {
      for (final region in await m.listOfflineRegions()) {
        await m.deleteRegion(regionId: region.id);
      }
      await m.clearAmbientCache();
      await m.packDatabase();
    });
  }

  static final _kept = <String>{};

  /// Downloads the map of [styleUrl] around the points of [around] ahead of time, once, so the
  /// trip's area is drawn from the phone at once, with or without a connection. The area of an
  /// earlier trip is given up. Only a style document can be kept this way, not loose tile pictures.
  static Future<void> keep({required String styleUrl, required List<LatLng> around, required double pixelRatio}) async {
    if (styleUrl.isEmpty || around.isEmpty) return;
    const margin = 0.005; // about 550 m beyond the outermost points
    double edge(double Function(LatLng) of, double Function(double, double) pick, double by) =>
        ((around.map(of).reduce(pick) + by) * 1000).round() / 1000;
    final box = GeoBox(
      west: edge((p) => p.longitude, math.min, -margin),
      south: edge((p) => p.latitude, math.min, -margin),
      east: edge((p) => p.longitude, math.max, margin),
      north: edge((p) => p.latitude, math.max, margin),
    );
    final key = '$styleUrl|${box.west},${box.south},${box.east},${box.north}';
    if (!_kept.add(key)) return;
    await _with((m) async {
      Stream<DownloadProgress>? download;
      for (final region in await m.listOfflineRegions()) {
        if (region.metadata['use'] != 'trip') continue;
        if (region.metadata['key'] != key) {
          await m.deleteRegion(regionId: region.id);
        } else if (!(await m.getRegionStatus(regionId: region.id)).complete) {
          download = m.resumeDownload(regionId: region.id); // cut short last time
        } else {
          return;
        }
      }
      download ??= m.downloadRegion(
        // Vector tiles stop at zoom 14 and are stretched beyond it, so this covers every zoom of the map.
        definition: OfflineTilePyramidRegionDefinition(
          bounds: box,
          styleUrl: styleUrl,
          minZoom: 11,
          maxZoom: 16,
          pixelRatio: pixelRatio,
        ),
        metadata: {'use': 'trip', 'key': key},
      );
      // A tile that fails is tried again by the engine; with no connection for minutes, stop until next time.
      await download.handleError((Object _) {}).drain<void>().timeout(const Duration(minutes: 3));
    });
    // Not finished (no connection, timed out): ask again the next time the map or Home opens.
    _kept.remove(key);
  }
}

Geographic _geo(LatLng p) => Geographic(lon: p.longitude, lat: p.latitude);

Feature<LineString> _line(List<LatLng> points) => Feature(geometry: LineString.from(points.map(_geo)));

/// The style document for [look]: the app's own map, a provider's as it is, or a picture map laid
/// flat with grey 3D buildings standing on it.
MapStyle mapStyleOf(Map3d look) => look.document.isNotEmpty
    ? MapStyle.json(look.document)
    : look.styleUrl.isNotEmpty
    ? MapStyle.url(look.styleUrl)
    : MapStyle.json(
        jsonEncode({
          'version': 8,
          if (look.glyphsUrl.isNotEmpty) 'glyphs': look.glyphsUrl, // for the road names the app writes
          'sources': {
            'base': {
              'type': 'raster',
              'tiles': [look.tilesUrl],
              'tileSize': 256,
              'maxzoom': 19,
            },
            if (look.buildingsUrl.isNotEmpty) 'buildings': {'type': 'vector', 'url': look.buildingsUrl},
          },
          'layers': [
            {'id': 'base', 'type': 'raster', 'source': 'base'},
            if (look.buildingsUrl.isNotEmpty) buildingsLayerJson(source: 'buildings', color: '#DAD6CF'),
          ],
        }),
      );

/// Text size that grows as the camera comes closer: [far] at zoom 13, [near] at zoom 17.
Expression<num> _textSize(double far, double near) =>
    Expression.interpolate(const .linear(), .zoom(), {13: .literal(far), 17: .literal(near)});

/// The app's own standing buildings, on a map whose style has them flat.
const _standingBuildings = 'app-buildings-3d';

/// The colour of names written on a [dark] or light map, and of the halo that keeps them readable.
({Color text, Color halo}) _labelInk(bool dark) => dark
    ? (text: const Color(0xFFD6D7D3), halo: const Color(0xE6151617))
    : (text: const Color(0xFF3A3C40), halo: const Color(0xF2FFFFFF));

/// Shows the app's layer of standing buildings only on a map that leans over ([tilted]): seen from
/// straight above they hide streets, and they are the costliest part of the map to draw.
void showBuildings(StyleController style, {required bool tilted}) => style.batch(() {
  for (final layer in style.layers) {
    if (layer.id == standingBuildings && layer.visible != tilted) layer.visible = tilted;
  }
});

/// Makes a provider's own labels serve the trip: street names larger, on a firmer halo and from
/// further out, and the icons of shops, schools and bus stops only close up, where they no longer
/// crowd the route. On a map whose buildings lie flat ([Map3d.extrudeFrom]), stands them up. Works
/// by the layers' kind of data, so any OpenMapTiles style is handled.
Future<void> tuneMapStyle(StyleController style, Map3d look) async {
  if (look.styleUrl.isEmpty) return; // the app's own map is written this way already
  final ink = _labelInk(look.dark);
  String? firstLabel; // the buildings stand under the labels, so names stay readable
  style.batch(() {
    for (final layer in style.layers) {
      if (layer is FillStyleLayer && look.extrudeFrom.isNotEmpty && layer.sourceLayerId == 'building') {
        layer.visible = false; // replaced by the standing ones below
      }
      if (layer is! SymbolStyleLayer) continue;
      firstLabel ??= layer.id;
      switch (layer.sourceLayerId) {
        case 'poi':
          layer.minZoom = math.max(layer.minZoom, 16.5);
        case 'transportation_name' when !layer.id.contains('shield'):
          layer.minZoom = math.min(layer.minZoom, 14);
          layer.textSize = _textSize(11.5, 15);
          layer.textColor = .literal(ink.text);
          layer.textHaloColor = .literal(ink.halo);
          layer.textHaloWidth = const .literal(1.6);
        case 'place':
          layer.textHaloColor = .literal(ink.halo);
          layer.textHaloWidth = const .literal(1.6);
      }
    }
  });
  if (look.extrudeFrom.isEmpty || style.layers.any((l) => l.id == _standingBuildings)) return;
  await style.layers.add(
    FillExtrusionStyleLayer(
      id: _standingBuildings,
      sourceId: look.extrudeFrom,
      sourceLayerId: 'building',
      minZoom: 14,
      color: .literal(look.dark ? const Color(0xFF2C2E32) : const Color(0xFFDAD6CF)),
      opacity: const .literal(0.85),
      height: const Expression.raw([
        'coalesce',
        ['get', 'render_height'],
        4,
      ]),
      base: const Expression.raw([
        'coalesce',
        ['get', 'render_min_height'],
        0,
      ]),
    ),
    belowLayerId: firstLabel,
  );
}

/// The names of the trip's roads, written along the route line so each stretch of it says where it is.
class _RoadNameLayer extends Layer<Feature<LineString>> {
  const _RoadNameLayer({
    required List<Feature<LineString>> roads,
    required this.font,
    required this.color,
    required this.halo,
  }) : super(list: roads);
  final String font;
  final Color color, halo;

  @override
  StyleLayer createStyleLayer({required String id, required String sourceId}) => SymbolStyleLayer(
    id: id,
    sourceId: sourceId,
    minZoom: 14.5,
    placement: const .literal(SymbolPlacement.line),
    spacing: const .literal(480),
    textField: Expression.get('name').asString(),
    textFont: .literal([font]),
    textSize: _textSize(11, 14),
    textMaxAngle: const .literal(35),
    textPadding: const .literal(14),
    textLetterSpacing: const .literal(0.03),
    textColor: .literal(color),
    textHaloColor: .literal(halo),
    textHaloWidth: const .literal(2),
  );

  @override
  bool operator ==(Object other) =>
      super == other && other is _RoadNameLayer && other.font == font && other.color == color && other.halo == halo;

  @override
  int get hashCode => Object.hash(super.hashCode, font, color, halo);
}

/// A trip road's name and the stretch of the route it covers.
typedef RoadName = ({String name, List<LatLng> line});

/// Bare ground in the map's background colour: the trip is still drawn when the map itself cannot be fetched.
MapStyle _plainStyle() => MapStyle.json(
  jsonEncode({
    'version': 8,
    'sources': <String, Object>{},
    'layers': [
      {
        'id': 'ground',
        'type': 'background',
        'paint': {
          'background-color': '#${(AppColors.mapBackground.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}',
        },
      },
    ],
  }),
);

/// The trip on a 3D map: tilted, with buildings standing up, and turned or tilted with two fingers.
/// With map_preview.dart and fleet/fleet_map.dart, the only files that import a map package. Swap providers here.
class RouteMap extends StatefulWidget {
  const RouteMap({
    super.key,
    required this.passed,
    required this.ahead,
    required this.stops,
    required this.truck,
    this.heading,
    required this.home,
    required this.look,
    required this.cacheBytes,
    required this.homeLabel,
    this.delayed = const [],
    this.initialFocus = const [],
    this.coverage = const [],
    this.roadNames = const [],
    this.pathColor = AppColors.truckPath,
    this.topInset = 0,
    this.bottomInset = 0,
    this.showTruck = true,
    this.stale = false,
    this.tilted = true,
    this.auto,
    this.onTilt,
    this.onCameraOptions,
    this.onUserPan,
    this.onReady,
    this.onMoving,
  });
  final List<LatLng> passed, ahead, stops;
  final ValueNotifier<LatLng> truck; // moved without rebuilding the map
  final ValueListenable<double?>? heading; // the road's direction where the truck is; set before [truck] moves
  final LatLng? home;
  final Map3d look; // what the map draws, from app config, never hard-coded
  final int cacheBytes; // largest size of the map kept on the phone
  final String homeLabel;
  final List<LatLng> delayed; // the stretch of the route held up by a delay; empty = on time
  final double topInset; // where the map's own controls start, below the bars laid over it
  final double bottomInset; // part of the map hidden by the sheet at its resting size
  final List<List<LatLng>> coverage; // outer bound of each covered ward, drawn under the route
  final List<RoadName> roadNames; // written along the route
  final Color pathColor; // the route line: its ward's colour, as in the CMC stop viewer
  final List<LatLng> initialFocus; // two or more points: the first view frames them
  final bool showTruck, stale;
  final bool tilted; // 3D: the camera leans over; false = straight down
  final AutoCamera? auto; // what the camera does by itself as the truck moves; null = nothing
  final VoidCallback? onTilt; // the 3D button
  final VoidCallback? onCameraOptions; // the automatic camera button
  final VoidCallback? onUserPan; // the user moved the map (ends the automatic camera)
  final VoidCallback? onReady; // the map has drawn its ground: its style, or bare ground when it cannot be fetched
  final ValueChanged<bool>? onMoving; // the truck started driving (true) or stopped (false)

  /// How far the camera leans over when the map opens. The truck's pictures are drawn for a
  /// view close to this one.
  static const pitch = 40.0;

  /// The lean of the drive view, close to the road.
  static const drivePitch = 55.0;

  @override
  State<RouteMap> createState() => _RouteMapState();
}

class _RouteMapState extends State<RouteMap> {
  MapController? _map;
  StyleController? _ground3d; // the loaded style, whose buildings stand while the map is tilted
  late MapStyle _style = mapStyleOf(widget.look);
  CameraUpdate? _start; // set once the map's size is known

  // This map's zoom levels are one less than the flat map's for the same view.
  static const _minZoom = 11.0, _maxZoom = 18.0;

  /// Zooms that suit a tilted map: further out its buildings flatten and the horizon shows,
  /// closer in one building fills the screen.
  static const _min3d = 15.0, _max3d = 16.5;

  /// How the camera moves when its view changes by itself or for the 3D button: a slow glide, never a jump.
  static const _glide = CameraAnimation.ease(duration: Duration(milliseconds: 900), curve: Curves.easeInOutCubic);

  /// The zoom buttons' glide: shorter, as the change is smaller.
  static const _step = CameraAnimation.ease(duration: Duration(milliseconds: 350), curve: Curves.easeOutCubic);

  /// The zoom the camera settles at when it starts to follow the truck: closer when tilted, as
  /// the lean already shows more of the streets ahead.
  double get _followZoom => widget.tilted ? 17.0 : 15.0;

  /// The drive view's zoom: close to the road, and closer still when tilted.
  double get _driveZoom => widget.tilted ? 17.5 : 16.0;
  LatLng? _anchor; // where the truck's direction was last measured from
  double? _heading; // its direction of travel, once it has moved
  bool _plain = false; // the map could not be fetched: bare ground until the next try
  bool _loaded = false; // the map's style is in place
  Timer? _retry;
  Size _size = Size.zero; // of the map, once laid out
  double? _driveBearing; // where the drive view looks, easing towards the truck's heading
  bool _settling = false; // the camera is gliding to where the automatic camera wants it
  double? _zoomTarget; // where the zoom buttons are taking the camera
  final _moving = ValueNotifier(false); // the truck is driving, not standing still
  LatLng? _lastSeen; // where the truck was drawn last
  Timer? _stopped; // fires once the truck has stood still for a moment
  int _glides = 0; // counts glides, so a stopped one leaves the camera to the one that stopped it

  double get _pitch => widget.tilted ? RouteMap.pitch : 0;

  /// The way the truck faces: along the road where it is, or else the way it last moved.
  double? get _travelHeading => widget.heading?.value ?? _heading;

  /// Where the trip's layers go among the map's own: right under the standing buildings, so a
  /// building in front of a road hides it; on top when the map has no such layer.
  LayerAnchor get _ground =>
      _plain || widget.look.buildingsLayer.isEmpty ? const .top() : .below(widget.look.buildingsLayer);

  @override
  void initState() {
    super.initState();
    widget.truck.addListener(_onTruck);
    _moving.addListener(() => widget.onMoving?.call(_moving.value));
    Map3dCache.limit(widget.cacheBytes);
  }

  @override
  void didUpdateWidget(RouteMap old) {
    super.didUpdateWidget(old);
    if (old.look != widget.look) {
      _style = mapStyleOf(widget.look);
      _ground3d = null;
      _plain = false;
      _loaded = false;
      _retry?.cancel();
    }
    if (old.truck != widget.truck) {
      old.truck.removeListener(_onTruck);
      widget.truck.addListener(_onTruck);
      _anchor = _heading = null;
    }
    if (widget.tilted != old.tilted) _showBuildings();
    if (widget.auto != old.auto && widget.auto != null) {
      _engage();
    } else if (widget.tilted != old.tilted) {
      if (widget.auto != null && widget.showTruck) {
        _engage(); // the automatic camera's view for the new lean, at its zoom for it
      } else {
        // On its own, the camera leans over and comes to a zoom that suits 3D; flat, it keeps its zoom.
        final zoom = _map?.camera?.zoom;
        _glideTo(
          CameraUpdate.position(
            pitch: _pitch,
            zoom: widget.tilted && zoom != null ? zoom.clamp(_min3d, _max3d).toDouble() : null,
          ),
          _glide,
        );
      }
    }
  }

  void _showBuildings() {
    final style = _ground3d;
    if (style == null || _plain) return;
    try {
      showBuildings(style, tilted: widget.tilted);
    } on Object {
      // The style went away while a new one loads: it sets its own buildings.
    }
  }

  /// The camera the map opens with: the points of [RouteMap.initialFocus] framed, or else the home.
  CameraUpdate _firstView() {
    final focus = widget.initialFocus;
    return focus.length < 2
        ? CameraUpdate.position(
            center: _geo(widget.home ?? widget.truck.value),
            zoom: widget.tilted ? 15.5 : 15,
            pitch: _pitch,
            padding: EdgeInsets.only(bottom: widget.bottomInset),
          )
        : _frame(focus);
  }

  /// A north-up camera that shows all of [points] between the bars at the top and the sheet at the bottom.
  CameraUpdatePosition _frame(List<LatLng> points) {
    // Room at the top for the address bar, the attribution and the home marker's label.
    // Room at the right for the column of map buttons, so the truck is never framed under them.
    final padding = EdgeInsets.fromLTRB(
      56,
      MediaQuery.paddingOf(context).top + 84 + HomeMarker.height,
      AppSpace.page + _Controls._size + 32,
      64 + widget.bottomInset,
    );
    var south = 90.0, north = -90.0, west = 180.0, east = -180.0;
    for (final p in points) {
      south = math.min(south, p.latitude);
      north = math.max(north, p.latitude);
      west = math.min(west, p.longitude);
      east = math.max(east, p.longitude);
    }
    final centre = LatLng((south + north) / 2, (west + east) / 2);
    final across = metresBetween(LatLng(centre.latitude, west), LatLng(centre.latitude, east));
    final along = metresBetween(LatLng(south, centre.longitude), LatLng(north, centre.longitude));
    final tilt = math.cos(_pitch * math.pi / 180); // the lean shortens distances up the screen
    // Metres to a pixel that shows every point, with a margin: the far half of a tilted map is smaller.
    final scale =
        1.3 *
        math.max(
          across / math.max(_size.width - padding.horizontal, 80),
          along * tilt / math.max(_size.height - padding.vertical, 80),
        );
    // The whole world is 512 pixels wide at zoom 0.
    final world = 40075016.686 * math.cos(centre.latitude * math.pi / 180) / 512;
    final zoom = math.log(world / math.max(scale, 0.01)) / math.ln2;
    return CameraUpdatePosition(
      center: _geo(centre),
      zoom: zoom.clamp(_minZoom, 16).toDouble(),
      bearing: 0,
      pitch: _pitch,
      padding: padding,
    );
  }

  /// Where the automatic camera wants to be now; null when it is off or there is no truck.
  /// With [arriving], the view it glides to when switched on: the drive view also comes in close.
  CameraUpdate? _autoView({bool arriving = false}) {
    if (!widget.showTruck) return null;
    final truck = widget.truck.value, home = widget.home;
    switch (widget.auto) {
      case null:
        return null;
      case AutoCamera.trip when home != null:
        return _frame([truck, home]);
      case AutoCamera.truck || AutoCamera.trip:
        // Coming from the drive view, the lean goes back to the usual one; from far out, it comes
        // close enough to see the streets around the truck.
        return CameraUpdate.position(
          center: _geo(truck),
          pitch: arriving ? _pitch : null,
          zoom: arriving ? _followZoom : null,
        );
      case AutoCamera.drive:
        final heading =
            _travelHeading ?? (widget.ahead.length > 1 ? bearingBetween(widget.ahead[0], widget.ahead[1]) : 0.0);
        // Turns a part of the way each step of the truck (30 a second), by the shorter way round, so corners are smooth.
        final from = _driveBearing ?? heading;
        final bearing = arriving ? heading : from + ((heading - from + 540) % 360 - 180) * 0.12;
        _driveBearing = bearing;
        return CameraUpdate.position(
          center: _geo(truck),
          bearing: bearing,
          pitch: widget.tilted ? RouteMap.drivePitch : 0,
          zoom: arriving ? _driveZoom : null,
        );
    }
  }

  /// Glides to the automatic camera's view, at the zoom that suits it, when it is switched on or
  /// changed, or the map is tilted; it then keeps up frame by frame.
  Future<void> _engage() async {
    final view = _autoView(arriving: true);
    if (view != null) await _glideTo(view, _glide);
  }

  /// Glides the camera to [update]. While it glides, the automatic camera waits, so the two do not
  /// pull the camera different ways; it then picks the truck up again where it has got to.
  Future<void> _glideTo(CameraUpdate update, CameraAnimation animation) async {
    final map = _map;
    if (map == null) return;
    final glide = ++_glides;
    _settling = true;
    try {
      await map.animateCamera(update, animation: animation);
    } finally {
      // A newer glide stops this one: only the last to start hands the camera back.
      if (glide == _glides) {
        _settling = false;
        _zoomTarget = null;
      }
    }
  }

  void _zoom(double by) {
    // From the zoom the camera is heading to, so quick presses add up.
    final zoom = _zoomTarget ?? _map?.camera?.zoom;
    if (zoom == null) return;
    final to = (zoom + by).clamp(_minZoom, _maxZoom).toDouble();
    _zoomTarget = to;
    unawaited(_glideTo(CameraUpdate.position(zoom: to), _step));
  }

  /// Driving while the truck keeps moving; stopped once it has stood still for a moment. Moves
  /// arrive frame by frame along a glide, so a short gap between two glides is not a stop.
  void _trackMotion(LatLng at) {
    final last = _lastSeen;
    _lastSeen = at;
    if (last == null) return;
    final step = metresBetween(last, at);
    if (step <= 0.01 || step > 400) return; // standing still, or a jump to a new place
    _moving.value = true;
    _stopped?.cancel();
    _stopped = Timer(const Duration(milliseconds: 1500), () => _moving.value = false);
  }

  void _onTruck() {
    _trackMotion(widget.truck.value);
    // The truck faces the way it last moved. A few metres are needed to tell; a jump tells nothing.
    final at = widget.truck.value, anchor = _anchor;
    final moved = anchor == null ? 0.0 : metresBetween(anchor, at);
    if (anchor == null || moved > 400) {
      _anchor = at;
    } else if (moved > 3) {
      _heading = bearingBetween(anchor, at);
      _anchor = at;
    }
    if (_settling) return;
    final view = _autoView();
    if (view != null) _map?.moveCamera(view);
  }

  @override
  void dispose() {
    _retry?.cancel();
    _stopped?.cancel();
    _moving.dispose();
    widget.truck.removeListener(_onTruck);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final home = widget.home;
    final rings = [
      for (final ring in widget.coverage)
        if (ring.length > 2) [...ring, if (ring.first != ring.last) ring.first],
    ];
    return LayoutBuilder(
      builder: (context, box) {
        _size = box.biggest;
        return _build(context, home, rings, _start ??= _firstView());
      },
    );
  }

  Widget _build(BuildContext context, LatLng? home, List<List<LatLng>> rings, CameraUpdate start) {
    return MapLibreMap(
      options: MapOptions(
        style: _plain ? _plainStyle() : _style,
        initCamera: start,
        minZoom: _minZoom,
        maxZoom: _maxZoom,
        maxPitch: 60,
      ),
      onMapCreated: (map) => _map = map,
      // No connection and nothing kept on the phone: show the trip on bare ground and try again shortly.
      // A failed request is reported even when the map then loads from the phone, so wait and see.
      onStyleLoaded: (style) {
        _loaded = true;
        _ground3d = style;
        _showBuildings();
        if (!_plain) unawaited(tuneMapStyle(style, widget.look).catchError((Object _) {}));
        widget.onReady?.call();
      },
      onError: (error) {
        if (error.kind != MapErrorKind.style || _plain || _loaded || (_retry?.isActive ?? false)) return;
        _retry = Timer(const Duration(seconds: 4), () {
          if (!mounted || _loaded) return;
          setState(() => _plain = true);
          _retry = Timer(const Duration(seconds: 20), () {
            if (!mounted) return;
            setState(() {
              _plain = false;
              _loaded = false;
            });
          });
        });
      },
      onCameraMoveStart: (event) {
        if (event.reason == CameraChangeReason.gesture) widget.onUserPan?.call();
      },
      layers: [
        if (rings.isNotEmpty) ...[
          PolylineLayer(
            polylines: [for (final ring in rings) _line(ring)],
            color: const .literal(AppColors.leaf),
            opacity: const .literal(0.35), // a hint of where the service ends, behind the trip
            width: const .literal(1.2),
            dashArray: const .literal([4, 3.3]),
            anchor: _ground,
          ),
        ],
        // An edge in the ground's own shade lifts the route off the streets under it.
        for (final part in [widget.passed, if (!widget.stale) widget.ahead])
          if (part.length > 1)
            PolylineLayer(
              polylines: [_line(part)],
              color: .literal(widget.look.dark ? const Color(0xFF15171A) : const Color(0xFFFFFFFF)),
              width: const .literal(8.5),
              anchor: _ground,
            ),
        if (widget.passed.length > 1)
          PolylineLayer(
            polylines: [_line(widget.passed)],
            color: .literal(AppColors.done),
            width: const .literal(5),
            anchor: _ground,
          ),
        if (widget.ahead.length > 1)
          PolylineLayer(
            polylines: [_line(widget.ahead)],
            color: .literal(widget.stale ? AppColors.done : widget.pathColor),
            width: const .literal(5),
            dashArray: widget.stale ? const .literal([0.4, 2.4]) : null,
            anchor: _ground,
          ),
        // The delay: amber as on the trip's bar, and wider with a dark edge, so it shows on a route
        // line of any ward's colour.
        if (widget.delayed.length > 1) ...[
          for (final (color, width) in [(StatusLook.delayed.start, 11.0), (StatusLook.delayed.accent, 7.0)])
            PolylineLayer(
              polylines: [_line(widget.delayed)],
              color: .literal(color),
              width: .literal(width),
              anchor: _ground,
            ),
        ],
        if (widget.stops.isNotEmpty)
          CircleLayer(
            points: [for (final s in widget.stops) Feature(geometry: Point(_geo(s)))],
            // Stops along a transit line: small and light, and none from afar, where they only hide the roads.
            radius: Expression.interpolate(const .linear(), .zoom(), {
              13.5: const .literal(0),
              14.5: const .literal(2),
              17: const .literal(4),
            }),
            color: const .literal(AppColors.raised),
            strokeWidth: Expression.interpolate(const .linear(), .zoom(), {
              13.5: const .literal(0),
              14.5: const .literal(1.5),
              17: const .literal(2),
            }),
            strokeColor: .literal(widget.stale ? AppColors.done : widget.pathColor),
            anchor: _ground,
          ),
        if (widget.roadNames.isNotEmpty)
          _RoadNameLayer(
            roads: [
              for (final road in widget.roadNames)
                if (road.line.length > 1 && road.name.isNotEmpty)
                  Feature(geometry: LineString.from(road.line.map(_geo)), properties: {'name': road.name}),
            ],
            font: widget.look.labelFont,
            color: wardLabelColor(widget.pathColor, dark: widget.look.dark),
            halo: _labelInk(widget.look.dark).halo,
          ),
      ],
      children: [
        ListenableBuilder(
          listenable: Listenable.merge([widget.truck, _moving]),
          builder: (context, _) {
            final position = widget.truck.value;
            final camera = CameraPosition.maybeOf(context);
            return WidgetLayer(
              markers: [
                if (widget.showTruck)
                  Marker(
                    point: _geo(position),
                    size: const Size.square(96),
                    // Seen from the camera's own angle, and a little larger close up, smaller from afar.
                    child: Transform.scale(
                      scale: math.pow(2, ((camera?.zoom ?? 15.5) - 15.5) * 0.5).clamp(0.75, 1.5).toDouble(),
                      child: TruckMarker(
                        stale: widget.stale,
                        moving: _moving.value,
                        // Before it has moved, it faces along the road ahead.
                        heading:
                            _travelHeading ??
                            (widget.ahead.length > 1 ? bearingBetween(widget.ahead[0], widget.ahead[1]) : 0),
                        viewBearing: camera?.bearing ?? 0,
                        viewPitch: camera?.pitch ?? _pitch,
                      ),
                    ),
                  ),
                // After the truck, so the home and its label stay readable when the truck drives past.
                if (home != null)
                  Marker(
                    point: _geo(home),
                    size: const Size(HomeMarker.width, HomeMarker.height),
                    alignment: Alignment.bottomCenter,
                    child: HomeMarker(label: widget.homeLabel),
                  ),
              ],
            );
          },
        ),
        Positioned(
          top: widget.topInset,
          right: AppSpace.page,
          child: _Controls(
            dark: widget.look.dark,
            tilted: widget.tilted,
            auto: widget.auto != null,
            onTilt: widget.onTilt,
            onCameraOptions: widget.onCameraOptions,
            onZoom: _zoom,
          ),
        ),
      ],
    );
  }
}

/// The fill of a map button that is switched on: ink on a light map, green on a dark one.
Color mapButtonOn({required bool dark}) => dark ? AppPalette.light.good : AppColors.onMap;

/// The map's own buttons, down its right edge: 3D or flat, closer, further, the automatic camera,
/// and north while the map is turned.
class _Controls extends StatelessWidget {
  const _Controls({
    required this.dark,
    required this.tilted,
    required this.auto,
    required this.onTilt,
    required this.onCameraOptions,
    required this.onZoom,
  });
  final bool dark; // a dark map, where a dark button would be lost
  final bool tilted, auto;
  final VoidCallback? onTilt, onCameraOptions;
  final ValueChanged<double> onZoom;

  static const _size = 44.0;

  Widget _button(String label, VoidCallback? onTap, Widget Function(Color ink) child, {bool on = false}) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.s8),
    child: CircleButton(
      onTap: onTap,
      size: _size,
      color: on ? mapButtonOn(dark: dark) : AppColors.mapGlass,
      shadow: AppShadows.onMap,
      label: label,
      child: child(on ? AppColors.raised : AppColors.onMap),
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _button(
        context.t(tilted ? 'track.view3d' : 'track.view2d'),
        onTilt,
        (ink) => MediaQuery.withNoTextScaling(
          child: AppText('3D', style: AppType.rowValue, color: ink, maxLines: 1),
        ),
        on: tilted,
      ),
      _button(
        context.t('track.zoomIn'),
        () => onZoom(1),
        (ink) => AppIcon('plus', size: AppSize.iconDense, color: ink),
      ),
      _button(
        context.t('track.zoomOut'),
        () => onZoom(-1),
        (ink) => AppIcon('minus', size: AppSize.iconDense, color: ink),
      ),
      _button(
        context.t('track.camera'),
        onCameraOptions,
        (ink) => AppIcon('autoCamera', size: AppSize.iconDense, color: ink),
        on: auto,
      ),
      const _NorthButton(),
    ],
  );
}

/// Shown while the map is turned away from north: its arrow points north, and a tap turns the map back.
class _NorthButton extends StatelessWidget {
  const _NorthButton();

  @override
  Widget build(BuildContext context) {
    final bearing = CameraPosition.maybeOf(context)?.bearing ?? 0;
    final turned = bearing.abs() % 360 > 1;
    return IgnorePointer(
      ignoring: !turned,
      child: AnimatedOpacity(
        opacity: turned ? 1 : 0,
        duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200),
        child: CircleButton(
          size: _Controls._size,
          onTap: () => MapController.maybeOf(context)?.animateCamera(const CameraUpdate.position(bearing: 0)),
          color: AppColors.mapGlass,
          shadow: AppShadows.onMap,
          label: context.t('track.north'),
          child: Transform.rotate(
            angle: -bearing * math.pi / 180,
            child: const AppIcon('north', size: AppSize.iconDense, color: AppColors.onMap),
          ),
        ),
      ),
    );
  }
}
