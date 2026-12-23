import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:maplibre/maplibre.dart';

import 'package:latlong2/latlong.dart' show LatLng;

import '../../config/map_styles.dart';
import '../../config/ward_colors.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/app_icon.dart';
import '../../ui/controls.dart';
import '../track/route_map.dart' show mapStyleOf, tuneMapStyle;
import 'fleet.dart';

/// Every truck of the fleet on one map. The trucks are points of a single clustered source that
/// the map engine draws and groups itself, so hundreds of them cost no more than a handful: a
/// new position is a data update, never a rebuild of widgets. Close trucks merge into a counted
/// circle (with an accent ring when the user's own truck is inside); a tap on it zooms in until it
/// splits, and a tap on a truck picks it.
class FleetMap extends StatefulWidget {
  const FleetMap({
    super.key,
    required this.trucks,
    required this.points,
    required this.look,
    required this.selected,
    required this.onSelect,
    this.topInset = 0,
    this.bottomInset = 0,
  });
  final List<FleetTruck> trucks;
  final ValueListenable<List<FleetPoint>> points; // moved without rebuilding the map
  final Map3d look;
  final String? selected; // id of the picked truck
  final ValueChanged<String> onSelect;
  final double topInset; // where the map's own buttons start, below the bar laid over it
  final double bottomInset; // part of the map hidden by the card at the bottom

  @override
  State<FleetMap> createState() => _FleetMapState();
}

class _FleetMapState extends State<FleetMap> {
  static const _source = 'fleet';
  static const _icon = 'fleet-truck';
  static const _minZoom = 10.0, _maxZoom = 18.0;

  MapController? _map;
  StyleController? _style;
  late final _ground = mapStyleOf(widget.look); // a new look is a new map
  int _pushes = 0;

  @override
  void initState() {
    super.initState();
    widget.points.addListener(_moved);
  }

  @override
  void didUpdateWidget(FleetMap old) {
    super.didUpdateWidget(old);
    if (old.points != widget.points) {
      old.points.removeListener(_moved);
      widget.points.addListener(_moved);
    }
    if (old.selected != widget.selected) _push();
  }

  @override
  void dispose() {
    widget.points.removeListener(_moved);
    super.dispose();
  }

  static String _hex(Color c) => '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  GeoJsonData _data() => GeoJsonData.featureCollection(
    FeatureCollection([
      for (final (i, p) in widget.points.value.indexed)
        Feature(
          id: i,
          geometry: Point(Geographic(lon: p.position.longitude, lat: p.position.latitude)),
          properties: {
            'id': p.truck.id,
            'name': p.truck.trip.vehicle.name,
            'live': p.state == FleetState.live ? 1 : 0,
            'mine': p.truck.mine ? 1 : 0,
            'sel': p.truck.id == widget.selected ? 1 : 0,
          },
        ),
    ]),
  );

  /// New positions, once a second. From afar a truck moves less than a pixel in that time, and each
  /// update groups every truck and draws the map again, so there only one in four is passed on.
  void _moved() {
    final far = (_map?.camera?.zoom ?? _maxZoom) < 14;
    if (_pushes++ % (far ? 4 : 1) == 0) _push();
  }

  /// Hands the trucks' new positions to the map engine.
  void _push() {
    final style = _style;
    if (style == null || style.sources[_source] == null) return;
    unawaited(style.sources.updateGeoJsonData(_source, _data()).catchError((Object _) {}));
  }

  /// The truck glyph in white, as a picture the map can stamp on each truck.
  static Future<Uint8List> _glyph(IconData icon, double size, double ratio) async {
    final painter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: size * ratio,
          color: const Color(0xFFFFFFFF),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final recorder = ui.PictureRecorder();
    painter.paint(Canvas(recorder), Offset.zero);
    final picture = recorder.endRecording();
    final image = await picture.toImage(painter.width.ceil(), painter.height.ceil());
    picture.dispose();
    try {
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      return Uint8List.sublistView(bytes!);
    } finally {
      image.dispose();
    }
  }

  /// Adds the trucks' source and layers to a newly loaded style.
  Future<void> _addFleet(StyleController style) async {
    if (style.sources[_source] != null) return;
    const ratio = 3.0;
    await style.addImage(_icon, await _glyph(appIcons['truck']!, 13, ratio), pixelRatio: ratio);
    await style.sources.add(
      GeoJsonSourceData(
        id: _source,
        data: _data(),
        cluster: const GeoJsonCluster(
          radius: 50,
          maxZoom: 15, // from zoom 16 every truck stands on its own
          properties: {
            // How many trucks of the cluster are the user's: an accent ring marks where theirs is.
            'mine': ClusterProperty(
              reduce: Expression.raw([
                '+',
                ['accumulated'],
                ['get', 'mine'],
              ]),
              map: Expression.raw(['get', 'mine']),
            ),
          },
        ),
      ),
    );
    const clustered = Expression<bool>.raw(['has', 'point_count']);
    const single = Expression<bool>.raw([
      '!',
      ['has', 'point_count'],
    ]);
    final ring = _hex(AppColors.accent), white = _hex(AppColors.raised);
    for (final layer in [
      CircleStyleLayer(
        id: 'fleet-clusters',
        sourceId: _source,
        filter: clustered,
        radius: const Expression.raw([
          'step',
          ['get', 'point_count'],
          17,
          10,
          21,
          25,
          26,
        ]),
        color: const .literal(AppColors.deep),
        opacity: const .literal(0.92),
        strokeWidth: const .literal(3),
        strokeColor: Expression.raw([
          'case',
          [
            '>',
            ['get', 'mine'],
            0,
          ],
          ring,
          white,
        ]),
        onClick: _zoomInto,
      ),
      SymbolStyleLayer(
        id: 'fleet-count',
        sourceId: _source,
        filter: clustered,
        textField: const Expression.raw(['get', 'point_count_abbreviated']),
        textFont: .literal([widget.look.labelFont]),
        textSize: const .literal(13),
        textColor: const .literal(AppColors.onDeep),
        textAllowOverlap: const .literal(true),
        textIgnorePlacement: const .literal(true),
      ),
      CircleStyleLayer(
        id: 'fleet-trucks',
        sourceId: _source,
        filter: single,
        radius: const Expression.raw([
          'case',
          [
            '==',
            ['get', 'sel'],
            1,
          ],
          16,
          12,
        ]),
        color: Expression.raw([
          'case',
          [
            '==',
            ['get', 'mine'],
            1,
          ],
          _hex(AppColors.deep),
          [
            '==',
            ['get', 'live'],
            1,
          ],
          _hex(AppColors.leaf),
          '#8E9094',
        ]),
        strokeWidth: const Expression.raw([
          'case',
          [
            '==',
            ['get', 'sel'],
            1,
          ],
          4,
          [
            '==',
            ['get', 'mine'],
            1,
          ],
          3.5,
          2,
        ]),
        strokeColor: Expression.raw([
          'case',
          [
            '==',
            ['get', 'mine'],
            1,
          ],
          ring,
          white,
        ]),
        onClick: _pick,
      ),
      SymbolStyleLayer(
        id: 'fleet-icons',
        sourceId: _source,
        filter: single,
        iconImage: const .literal(_icon),
        iconSize: const Expression.raw([
          'case',
          [
            '==',
            ['get', 'sel'],
            1,
          ],
          1.25,
          1,
        ]),
        iconAllowOverlap: const .literal(true),
        iconIgnorePlacement: const .literal(true),
        onClick: _pick,
      ),
      SymbolStyleLayer(
        id: 'fleet-names',
        sourceId: _source,
        filter: single,
        minZoom: 14.5,
        textField: const Expression.raw(['get', 'name']),
        textFont: .literal([widget.look.labelFont]),
        textSize: const .literal(11.5),
        textOffset: const .literal(Offset(0, 1.7)),
        textAnchor: const .literal(TextAnchor.top),
        textColor: const .literal(AppColors.onMap),
        textHaloColor: const .literal(AppColors.raised),
        textHaloWidth: const .literal(1.6),
        textOptional: const .literal(true),
      ),
    ]) {
      await style.layers.add(layer);
    }
  }

  /// A tap on a cluster: zoom in until it breaks apart.
  Future<void> _zoomInto(StyleLayerFeatureEvent event) async {
    final id = event.feature.properties['cluster_id'];
    final map = _map;
    if (id is! num || map == null) return;
    try {
      final zoom = await map.getClusterExpansionZoom(_source, id.toInt());
      await map.animateCamera(CameraUpdate.position(center: event.point, zoom: zoom + 0.3));
    } on Object {
      // The map went away or into the background: nothing to zoom.
    }
  }

  void _pick(StyleLayerFeatureEvent event) {
    final id = event.feature.properties['id'];
    if (id is String) widget.onSelect(id);
  }

  EdgeInsets get _padding => EdgeInsets.fromLTRB(48, widget.topInset + 24, 80, widget.bottomInset + 32);

  /// A camera that shows every truck between the bar at the top and the card at the bottom.
  CameraUpdate _all() => CameraUpdate.points([
    for (final p in widget.points.value) Geographic(lon: p.position.longitude, lat: p.position.latitude),
  ], padding: _padding);

  void _zoom(double by) {
    final zoom = _map?.camera?.zoom;
    if (zoom == null) return;
    _map?.animateCamera(CameraUpdate.position(zoom: (zoom + by).clamp(_minZoom, _maxZoom).toDouble()));
  }

  /// The trucks with a path, grouped by their ward's path colour.
  static Map<Color, List<FleetTruck>> _byColor(Iterable<FleetTruck> trucks) {
    final out = <Color, List<FleetTruck>>{};
    for (final t in trucks) {
      if (t.plan.path.length > 1) (out[wardColor(t.wardCode)] ??= []).add(t);
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final ground = widget.look.buildingsLayer.isEmpty
        ? const LayerAnchor.top()
        : LayerAnchor.below(widget.look.buildingsLayer);
    return MapLibreMap(
      options: MapOptions(
        style: _ground,
        initCamera: widget.points.value.length > 1 ? _all() : const CameraUpdate.position(zoom: 13),
        minZoom: _minZoom,
        maxZoom: _maxZoom,
        maxPitch: 0,
      ),
      onMapCreated: (map) => _map = map,
      onStyleLoaded: (style) async {
        _style = style;
        try {
          await tuneMapStyle(style, widget.look);
          await _addFleet(style);
        } on Object {
          // A style that went away while loading: the next one adds the trucks again.
        }
      },
      layers: [
        // Each truck's trip, faint, in its ward's colour as in the CMC stop viewer, so the trucks are seen
        // on the roads they serve. One layer a ward, and only close up: from afar they are a tangle.
        for (final MapEntry(key: color, value: trucks) in _byColor(widget.trucks.where((t) => !t.mine)).entries)
          PolylineLayer(
            polylines: [for (final t in trucks) Feature(geometry: LineString.from(t.plan.path.map(_geo)))],
            color: .literal(color),
            opacity: Expression.interpolate(const .linear(), .zoom(), {
              13.5: const .literal(0),
              14.5: const .literal(0.35),
            }),
            minZoom: 13.5,
            width: const .literal(2.5),
            anchor: ground,
          ),
        // The user's own truck and the picked one show their trip from any distance.
        for (final MapEntry(key: color, value: trucks) in _byColor(
          widget.trucks.where((t) => t.mine || t.id == widget.selected),
        ).entries)
          PolylineLayer(
            polylines: [for (final t in trucks) Feature(geometry: LineString.from(t.plan.path.map(_geo)))],
            color: .literal(color),
            opacity: const .literal(0.9),
            width: const .literal(4),
            anchor: ground,
          ),
      ],
      children: [
        Positioned(
          top: widget.topInset,
          right: AppSpace.page,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (label, icon, onTap) in [
                (context.t('track.zoomIn'), 'plus', () => _zoom(1)),
                (context.t('track.zoomOut'), 'minus', () => _zoom(-1)),
                (context.t('fleet.fit'), 'route', () => _map?.animateCamera(_all())),
              ])
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpace.s8),
                  child: CircleButton(
                    onTap: onTap,
                    size: 44,
                    color: AppColors.mapGlass,
                    shadow: AppShadows.onMap,
                    label: label,
                    child: AppIcon(icon, size: AppSize.iconDense, color: AppColors.onMap),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

Geographic _geo(LatLng p) => Geographic(lon: p.longitude, lat: p.latitude);
