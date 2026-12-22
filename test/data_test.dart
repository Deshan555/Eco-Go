import 'package:dumpster/data/map_cache.dart';

import 'dart:io';

import 'package:dumpster/lib_util/format.dart';
import 'package:dumpster/lib_util/geo.dart';
import 'package:latlong2/latlong.dart';
import 'package:dumpster/config/app_config.dart';
import 'package:dumpster/config/categories.dart';
import 'package:dumpster/data/models.dart';
import 'package:dumpster/data/routes_repository.dart';
import 'package:dumpster/data/schedule_repository.dart';
import 'package:dumpster/features/home/status.dart';
import 'package:dumpster/features/track/trip_sheet.dart';
import 'package:dumpster/data/simulated_truck_source.dart';
import 'package:dumpster/data/trips_repository.dart';
import 'package:dumpster/data/truck_source.dart';
import 'package:dumpster/features/home/road_line_model.dart';
import 'package:dumpster/data/providers.dart' show TripSetup;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  final bundle = FileAssetBundle();
  final routes = AssetRoutesRepository(bundle: bundle);
  late AppConfig config;
  setUpAll(() async => config = await AppConfig.load(bundle: bundle));

  group('routes', () {
    test('index has 8 wards and Mattakkuliya has 38 surveyed routes', () async {
      final wards = await routes.wards();
      expect(wards, hasLength(8));
      expect(wards.map((w) => w.code), containsAll(['ALM', 'BLM', 'KTE', 'KTW', 'LNP', 'MHW', 'MOD', 'MTK']));
      expect(await routes.routesInWard('MTK'), hasLength(38));
      expect(await routes.routesInWard('NOPE'), isEmpty);
    });

    test('geometry loads per ward and unknown wards return null', () async {
      final g = await routes.geometry('MTK', 'RD0074');
      expect(g, isNotNull);
      expect(g!.path.length, greaterThanOrEqualTo(2));
      expect(g.stops, hasLength(3));
      expect(await routes.geometry('NOPE', 'RD0074'), isNull);
      expect(await routes.geometry('MTK', 'RD9999'), isNull);
    });

    test('search is case-insensitive, limited, and includes unsurveyed roads', () async {
      expect((await routes.search('church')).map((r) => r.id), contains('RD0074'));
      expect(await routes.search('  '), isEmpty);
      expect(await routes.search('rd', limit: 5), hasLength(5));
      final lucia = await routes.search('St. Lucia');
      expect(lucia.single.surveyed, isFalse);
      expect((await routes.route('RD0074'))!.name, 'Church Rd');
    });

    test('search finds a road however it is typed', () async {
      Future<List<String>> names(String q) async => [for (final r in await routes.search(q)) r.name];
      for (final (typed, road) in [
        ('Church Road', 'Church Rd'),
        ('42 church rd, Colombo 15', 'Church Rd'),
        ('No 7/3 Mayfield Road', 'Mayfield Rd'),
        ('Chruch', 'Church Rd'),
        ('curch road', 'Church Rd'),
        ('Malwatta', 'Malwaththa Rd'),
        ('Muthuwella Mawatha', 'Muthuwella Mw'),
        ('Jampetta Street', 'Jampettah St'),
        ('Saint Marys Road', 'St Marys Rd'),
        ("st mary's lane", "St. Mary's Ln"),
        ('kcc perera', 'K.C.C. Perera Mw'),
        ('16th lane', '16th Ln'),
      ]) {
        expect((await names(typed)).firstOrNull, road, reason: typed);
      }
      // A ward's name lists all its roads; nonsense and another script find nothing.
      final ward = (await routes.wards()).firstWhere((w) => w.code == 'MTK');
      final roads = await routes.search(ward.name, limit: 100);
      expect(roads.map((r) => r.id), containsAll([...ward.routeIds, ...ward.unsurveyedIds]));
      for (final q in ['xqzvbn', '99', 'Colombo 15', 'පාර', ',']) {
        expect(await names(q), isEmpty, reason: q);
      }
    });

    test('there are 101 surveyed and 20 unsurveyed roads', () async {
      final all = await routes.search('', limit: 1000);
      expect(all, isEmpty); // empty query returns nothing
      final j = readJson('assets/data/index.json');
      expect(j['routes'], hasLength(101));
      expect(j['unsurveyed'], hasLength(20));
    });
  });

  group('map cache', () {
    test('a tile keeps one identity whatever key or token the URL carries', () {
      const a = 'https://tiles.example/styles/v1/a/b/tiles/256/15/23654/15763@2x?access_token=AAA';
      const b = 'https://tiles.example/styles/v1/a/b/tiles/256/15/23654/15763@2x?access_token=BBB';
      expect(stableTileUrl(a), stableTileUrl(b));
      expect(stableTileUrl(a), isNot(contains('AAA')));
      expect(stableTileUrl(a), isNot(endsWith('?')));
      expect(stableTileUrl('https://t.example/1/2/3.png?key=K&style=dark'), 'https://t.example/1/2/3.png?style=dark');
      expect(stableTileUrl('https://t.example/1/2/3.png'), 'https://t.example/1/2/3.png');
      expect(stableTileUrl('https://t.example/1/2/3.png'), isNot(stableTileUrl('https://t.example/1/2/4.png')));
    });

    test('folder size counts every file and is 0 for a missing folder', () async {
      final dir = Directory.systemTemp.createTempSync('map_cache_test');
      addTearDown(() => dir.deleteSync(recursive: true));
      File('${dir.path}/a.bin').writeAsBytesSync(List.filled(1200, 1));
      Directory('${dir.path}/sub').createSync();
      File('${dir.path}/sub/b.bin').writeAsBytesSync(List.filled(800, 1));
      expect(await folderBytes(dir.path), 2000);
      expect(await folderBytes('${dir.path}/nothing'), 0);
      expect(await folderBytes(null), 0);
      expect(formatMegabytes(0), '0 MB');
      expect(formatMegabytes(3400000), '3.4 MB');
      expect(formatMegabytes(128000000), '128 MB');
    });
  });

  group('nearest route', () {
    test('a point on a road returns that road and its ward first', () async {
      final church = (await routes.geometry('MTK', 'RD0074'))!;
      final hits = await routes.nearest(church.path[church.path.length ~/ 2]);
      expect(hits, hasLength(3));
      expect(hits.first.route.id, 'RD0074');
      expect(hits.first.ward.code, 'MTK');
      expect(hits.first.distanceM, lessThan(1));
      expect(hits[1].distanceM, lessThanOrEqualTo(hits[2].distanceM));
    });

    test('every surveyed route is the nearest one to its own first stop', () async {
      for (final ward in await routes.wards()) {
        for (final r in await routes.routesInWard(ward.code)) {
          final g = await routes.geometry(ward.code, r.id);
          if (g == null || g.path.isEmpty) continue;
          final hit = (await routes.nearest(g.path.first, limit: 1)).single;
          // Roads cross and share corners, so another road may tie at zero distance.
          expect(hit.distanceM, lessThan(1), reason: r.id);
        }
      }
    });

    test('a point far from Colombo still returns the closest route, with its real distance', () async {
      final hits = await routes.nearest(const LatLng(7.2906, 80.6337), limit: 1); // Kandy
      expect(hits.single.distanceM, greaterThan(50000));
    });

    test('every ward has an outer bound that contains all of its surveyed roads', () async {
      for (final ward in await routes.wards()) {
        expect(ward.boundary.length, greaterThanOrEqualTo(3), reason: ward.code);
        for (final r in await routes.routesInWard(ward.code)) {
          final g = (await routes.geometry(ward.code, r.id))!;
          for (final p in [...g.path, for (final s in g.stops) s.position]) {
            expect(insideRing(p, ward.boundary), isTrue, reason: '${ward.code} ${r.id}');
          }
        }
      }
    });

    test('covered only inside an outer bound', () async {
      final church = (await routes.geometry('MTK', 'RD0074'))!;
      final on = church.path.first;
      expect((await routes.covering(on)).map((w) => w.code), contains('MTK'));
      expect((await routes.nearest(on, limit: 1)).single.covered, isTrue);
      expect(await routes.covering(const LatLng(7.2906, 80.6337)), isEmpty); // Kandy
      // Just past the edge of every bound: close to a road, but not covered.
      final wards = await routes.wards();
      final north = wards.map((w) => w.bbox!.north).reduce((a, b) => a > b ? a : b);
      final edge = LatLng(north + 0.002, on.longitude); // about 220 m beyond the northernmost road
      expect(await routes.covering(edge), isEmpty);
      expect((await routes.nearest(edge, limit: 1)).single.covered, isFalse);
    });

    test('inside a ring', () {
      const ring = [LatLng(0, 0), LatLng(0, 2), LatLng(2, 2), LatLng(2, 0)];
      expect(insideRing(const LatLng(1, 1), ring), isTrue);
      expect(insideRing(const LatLng(3, 1), ring), isFalse);
      expect(insideRing(const LatLng(1, 1), const [LatLng(0, 0), LatLng(2, 2)]), isFalse);
    });

    test('distance to a line is measured to the segment, not only to its vertices', () {
      const a = LatLng(6.97, 79.87), b = LatLng(6.97, 79.88);
      expect(metresToPath(const LatLng(6.971, 79.875), [a, b]), closeTo(110.5, 1.5));
      expect(metresToPath(const LatLng(6.97, 79.89), [a, b]), closeTo(metresBetween(b, const LatLng(6.97, 79.89)), 2));
      expect(metresToPath(a, const []), double.infinity);
      expect(formatDistance(239.6), '240 m');
      expect(formatDistance(1420), '1.4 km');
    });
  });

  group('schedule', () {
    late ScheduleRepository repo;
    setUp(() => repo = ConfigScheduleRepository(config.schedule));

    test('week runs Monday to Sunday with the configured categories', () async {
      final week = await repo.week('MTK', DateTime(2026, 12, 9));
      expect(week.first.date, DateTime(2026, 12, 7));
      expect(week.map((d) => d.category), [
        CategoryId.org, CategoryId.org, CategoryId.rec, CategoryId.org, CategoryId.res, CategoryId.org, null, //
      ]);
      expect(week.first.window.start, DateTime(2026, 12, 7, 7));
      expect(week.first.window.end, DateTime(2026, 12, 7, 10));
    });

    test('a holiday moves the collection to the next day', () async {
      expect((await repo.day('MTK', DateTime(2026, 12, 25))).category, isNull);
      final moved = await repo.day('MTK', DateTime(2026, 12, 26));
      expect(moved.category, CategoryId.res);
      expect(moved.movedHere, isTrue);
      expect(await repo.exceptions(from: DateTime(2026, 12, 12)), hasLength(1));
      expect(await repo.exceptions(from: DateTime(2026, 12, 27)), isEmpty);
    });

    test('wards without their own entry use the default week', () async {
      expect((await repo.day('ALM', DateTime(2026, 12, 9))).category, CategoryId.rec);
    });
  });

  group('trips', () {
    late TripsRepository trips;
    setUp(() => trips = ConfigTripsRepository(config.trips, routes));

    test('the configured MTK trip resolves to one continuous path', () async {
      final plan = (await trips.plan('MTK', Shift.day, roadId: 'RD0074'))!;
      expect(plan.trip.id, 'trip-mtk-d1');
      expect(plan.roads.map((r) => r.route.name), [
        'Ferguson Rd', "St. Mary's Ln", 'Aluthmawatha (area)', 'Church Rd', 'Malwaththa Rd', 'Sumithpura', //
      ]);
      expect(plan.lengthM, greaterThan(4000));
      for (var i = 1; i < plan.roads.length; i++) {
        expect(plan.roads[i].startM, greaterThanOrEqualTo(plan.roads[i - 1].endM));
      }
      final (passed, ahead) = plan.split(plan.lengthM / 2);
      expect(passed.last, ahead.first);
      expect(plan.roadIndexAt(plan.roads[3].startM + 1), 3);
      // Each road's own stretch of the path, for its name on the map.
      final road = plan.roads[2], line = plan.section(road.startM, road.endM);
      expect(line.first, plan.positionAt(road.startM));
      expect(line.last, plan.positionAt(road.endM));
      var length = 0.0;
      for (var i = 1; i < line.length; i++) {
        length += metresBetween(line[i - 1], line[i]);
      }
      expect(length, closeTo(road.endM - road.startM, 1));
      expect(plan.section(10, 5), isEmpty);
    });

    test('a road outside the configured trip, or a ward without config, gets a derived trip', () async {
      final other = (await trips.tripFor('MTK', Shift.day, roadId: 'RD0070'))!;
      expect(other.roadIds, contains('RD0070'));
      final alm = (await trips.tripFor('ALM', Shift.day))!;
      expect(alm.id, 'trip-alm-d');
      expect(alm.roadIds, isNotEmpty);
    });

    test('a delay is a stretch of the route after the truck, before the citizen\'s road', () async {
      final plan = (await trips.plan('MTK', Shift.day, roadId: 'RD0074'))!;
      final setup = TripSetup(plan: plan, userIndex: 3);
      final window = (start: DateTime(2026, 12, 8, 7), end: DateTime(2026, 12, 8, 10));
      final delay = (start: DateTime(2026, 12, 8, 10), end: DateTime(2026, 12, 8, 13));
      CollectionStatus late(CollectionState state) =>
          CollectionStatus(state: state, window: window, delay: delay, progress: 0.2);
      // Half of the time from 7 to 13 is lost, so half of the way left: from 20% to 60%.
      final path = tripDelayPath(late(CollectionState.delayed), setup), target = setup.userStartM!;
      expect(metresBetween(path.first, plan.positionAt(target * 0.2)), lessThan(1));
      expect(metresBetween(path.last, plan.positionAt(target * 0.6)), lessThan(1));
      expect(tripDelayPath(late(CollectionState.approaching), setup), isEmpty);
      expect(tripDelayPath(late(CollectionState.delayed), TripSetup(plan: plan)), isEmpty);
    });

    test('road line marks passed, now and ahead around the fix', () async {
      final plan = (await trips.plan('MTK', Shift.day, roadId: 'RD0074'))!;
      final setup = TripSetup(plan: plan, userIndex: 3);
      final at = (plan.roads[2].startM + plan.roads[2].endM) / 2;
      final fix = TruckFix(
        at: DateTime(2026, 12, 8, 8, 12),
        position: plan.positionAt(at),
        roadId: 'RD0076',
        progress: at / plan.lengthM,
      );
      final line = buildRoadLine(setup: setup, fix: fix, speedMps: 3);
      expect(line.map((r) => r.phase), [
        RoadPhase.passed, RoadPhase.passed, RoadPhase.now, RoadPhase.ahead, RoadPhase.ahead, RoadPhase.ahead, //
      ]);
      expect(line[3].yours, isTrue);
      expect(line[3].at!.isAfter(fix.at), isTrue);
      expect(line[0].at!.isBefore(fix.at), isTrue);
      expect(shortRoadLine(line, before: 1, after: 2).map((r) => r.name).first, "St. Mary's Ln");
      expect(buildRoadLine(setup: setup, fix: null, speedMps: 3).every((r) => r.phase == RoadPhase.ahead), isTrue);
    });
  });

  group('simulated truck', () {
    test('drives forward along the path, then freezes with a back-dated fix when stale', () async {
      final plan = (await ConfigTripsRepository(config.trips, routes).plan('MTK', Shift.day, roadId: 'RD0074'))!;
      final settings = ValueNotifier(const SimSettings(scenario: SimScenario.approaching));
      final now = DateTime(2026, 12, 8, 8);
      final source = SimulatedTruckSource(
        resolve: (_) async => SimSetup(plan: plan, userStartM: plan.roads[3].startM, userEndM: plan.roads[3].endM),
        settings: settings,
        speedMps: 3,
        tick: const Duration(milliseconds: 5),
        clock: () => now,
      );
      final events = <TruckFix?>[];
      final sub = source.watch('trip-mtk-d1').listen(events.add);
      await Future<void>.delayed(const Duration(milliseconds: 120));
      final live = events.nonNulls.toList();
      expect(live.length, greaterThan(3));
      for (var i = 1; i < live.length; i++) {
        expect(live[i].progress, greaterThanOrEqualTo(live[i - 1].progress));
      }
      // Starts about 12 minutes (2160 m) before the user's road.
      expect(live.first.progress * plan.lengthM, closeTo(plan.roads[3].startM - 2160, 1));

      events.clear();
      settings.value = settings.value.copyWith(stale: true);
      await Future<void>.delayed(const Duration(milliseconds: 30));
      // A tick already in flight may still arrive first, so look at the end of the list.
      expect(events.length, greaterThanOrEqualTo(2));
      expect(events[events.length - 2]!.at, now.subtract(const Duration(minutes: 14)));
      expect(events.last, isNull);
      final frozen = events.length;
      await Future<void>.delayed(const Duration(milliseconds: 30));
      expect(events, hasLength(frozen)); // nothing more while the signal is lost
      await sub.cancel();
    });
  });
}
