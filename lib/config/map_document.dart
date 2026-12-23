import 'dart:convert';

/// The app's layer of standing buildings, in its own map and on the picture maps. Written hidden:
/// the map shows it only while its camera leans over, so a flat map never pays for drawing it.
const standingBuildings = 'building-3d';

typedef _Ink = ({
  String ground,
  String green,
  String water,
  String building,
  String standing,
  String roadEdge,
  String road,
  String mainRoad,
  String motorway,
  String rail,
  String street,
  String place,
  String waterName,
});

// Quiet neutrals, close to the app's own page colours: only the trip, the truck and the home are strong.
const _Ink _light = (
  ground: '#EFEFEB',
  green: '#E0ECDA',
  water: '#C3DBE8',
  building: '#E7E7E2',
  standing: '#E9E9E4',
  roadEdge: '#DADAD4',
  road: '#FFFFFF',
  mainRoad: '#FFFFFF',
  motorway: '#FBEBC8',
  rail: '#D3D3CF',
  street: '#66676A',
  place: '#55575B',
  waterName: '#4F7C93',
);
const _Ink _dark = (
  ground: '#1B1D20',
  green: '#1F2B23',
  water: '#162B3A',
  building: '#212427',
  standing: '#2A2D31',
  roadEdge: '#15171A',
  road: '#33373C',
  mainRoad: '#42474D',
  motorway: '#504B3E',
  rail: '#2C2F33',
  street: '#A3A4A8',
  place: '#BDBEC2',
  waterName: '#7FA6BC',
);

const _class = ['get', 'class'];
const _name = [
  'coalesce',
  ['get', 'name:latin'],
  ['get', 'name_en'],
  ['get', 'name'],
];

List<Object> _is(List<String> classes) => ['match', _class, classes, true, false];

/// A road's width at each zoom, by its class; [extra] pixels wider for the edge drawn under it.
List<Object> _roadWidth(double extra) {
  List<Object> at(double motorway, double main, double middle, double minor) => [
    'match',
    _class,
    ['motorway', 'trunk'],
    motorway + extra,
    'primary',
    main + extra,
    ['secondary', 'tertiary'],
    middle + extra,
    minor + extra,
  ];
  return [
    'interpolate',
    ['exponential', 1.4],
    ['zoom'],
    11,
    at(1.8, 1.4, 0.9, 0.3),
    14,
    at(4.5, 4, 3, 1.6),
    18,
    at(20, 18, 15, 11),
  ];
}

/// The app's own map: an OpenMapTiles vector map ([tiles] is its TileJSON) cut down to what helps
/// someone find a road: ground, green, water, streets and their names. No shops, bus stops, road
/// numbers, footpaths or pictures. Few layers also means less to draw for each frame.
String mapDocument({required bool dark, required String tiles, required String glyphs}) {
  final ink = dark ? _dark : _light;
  Map<String, Object> layer(
    String id,
    String type,
    String from, {
    double? minzoom,
    Object? filter,
    Map<String, Object>? layout,
    required Map<String, Object> paint,
  }) => {
    'id': id,
    'type': type,
    'source': 'map',
    'source-layer': from,
    'minzoom': ?minzoom,
    'filter': ?filter,
    'layout': ?layout,
    'paint': paint,
  };
  Map<String, Object> label(
    String id,
    String from, {
    required double minzoom,
    Object? filter,
    required bool along,
    required List<double> size, // at zoom 12 and zoom 17
    required String color,
  }) => layer(
    id,
    'symbol',
    from,
    minzoom: minzoom,
    filter: filter,
    layout: {
      'text-field': _name,
      'text-font': ['Noto Sans Regular'],
      'text-size': [
        'interpolate',
        ['linear'],
        ['zoom'],
        12,
        size[0],
        17,
        size[1],
      ],
      'text-padding': along ? 12 : 18, // room around each name, so they never crowd
      if (along) ...{'symbol-placement': 'line', 'symbol-spacing': 420, 'text-max-angle': 30} else 'text-max-width': 8,
    },
    paint: {'text-color': color, 'text-halo-color': ink.ground, 'text-halo-width': 1.4},
  );

  const main = ['motorway', 'trunk', 'primary', 'secondary', 'tertiary'];
  const roundLine = {'line-cap': 'round', 'line-join': 'round'};
  return jsonEncode({
    'version': 8,
    'glyphs': glyphs,
    'light': {'intensity': 0.15}, // soft shade on the standing buildings: they are only a backdrop
    'sources': {
      'map': {'type': 'vector', 'url': tiles},
    },
    'layers': [
      {
        'id': 'ground',
        'type': 'background',
        'paint': {'background-color': ink.ground},
      },
      layer('green', 'fill', 'landcover', filter: _is(['wood', 'grass']), paint: {'fill-color': ink.green}),
      layer('park', 'fill', 'park', paint: {'fill-color': ink.green}),
      layer('water', 'fill', 'water', paint: {'fill-color': ink.water}),
      layer(
        'waterway',
        'line',
        'waterway',
        minzoom: 13,
        filter: _is(['river', 'canal']),
        paint: {'line-color': ink.water, 'line-width': 2},
      ),
      layer(
        'building',
        'fill',
        'building',
        minzoom: 15,
        paint: {
          'fill-color': ink.building,
          'fill-opacity': [
            'interpolate',
            ['linear'],
            ['zoom'],
            15,
            0,
            16,
            1,
          ],
        },
      ),
      layer(
        'rail',
        'line',
        'transportation',
        minzoom: 13,
        filter: _is(['rail']),
        paint: {'line-color': ink.rail, 'line-width': 1.2},
      ),
      layer(
        'service',
        'line',
        'transportation',
        minzoom: 15.5,
        filter: _is(['service', 'pedestrian']),
        layout: roundLine,
        paint: {'line-color': ink.road, 'line-width': 2.5},
      ),
      layer(
        'road-edge',
        'line',
        'transportation',
        minzoom: 13,
        filter: _is([...main, 'minor']),
        layout: roundLine,
        paint: {'line-color': ink.roadEdge, 'line-width': _roadWidth(1.6)},
      ),
      layer(
        'road-minor',
        'line',
        'transportation',
        minzoom: 12.5,
        filter: _is(['minor']),
        layout: roundLine,
        paint: {'line-color': ink.road, 'line-width': _roadWidth(0)},
      ),
      layer(
        'road-main',
        'line',
        'transportation',
        filter: _is(main),
        layout: roundLine,
        paint: {
          'line-color': [
            'match',
            _class,
            ['motorway', 'trunk'],
            ink.motorway,
            ink.mainRoad,
          ],
          'line-width': _roadWidth(0),
        },
      ),
      buildingsLayerJson(source: 'map', color: ink.standing),
      label(
        'street-name',
        'transportation_name',
        minzoom: 15.5,
        filter: _is(['minor']),
        along: true,
        size: [10, 12],
        color: ink.street,
      ),
      label(
        'main-road-name',
        'transportation_name',
        minzoom: 13.5,
        filter: _is(main),
        along: true,
        size: [10.5, 13],
        color: ink.street,
      ),
      label('water-name', 'water_name', minzoom: 11, along: false, size: [11, 13], color: ink.waterName),
      label(
        'area-name',
        'place',
        minzoom: 13,
        filter: _is(['suburb', 'quarter', 'neighbourhood']),
        along: false,
        size: [11, 13],
        color: ink.place,
      ),
      label(
        'town-name',
        'place',
        minzoom: 9,
        filter: _is(['city', 'town', 'village']),
        along: false,
        size: [12.5, 14],
        color: ink.place,
      ),
    ],
  });
}

/// The layer [standingBuildings], from the OpenMapTiles vector source named [source].
Map<String, Object> buildingsLayerJson({required String source, required String color}) => {
  'id': standingBuildings,
  'type': 'fill-extrusion',
  'source': source,
  'source-layer': 'building',
  'minzoom': 15.5,
  'layout': {'visibility': 'none'},
  'paint': {
    'fill-extrusion-color': color,
    'fill-extrusion-height': [
      'coalesce',
      ['get', 'render_height'],
      4,
    ],
    'fill-extrusion-base': [
      'coalesce',
      ['get', 'render_min_height'],
      0,
    ],
    'fill-extrusion-opacity': 0.6,
    'fill-extrusion-vertical-gradient': false,
  },
};
