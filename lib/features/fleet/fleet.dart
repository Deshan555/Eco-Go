import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../data/trips_repository.dart';
import '../../data/truck_source.dart';
import '../home/providers.dart';

/// One truck of the city's fleet and the trip it drives.
class FleetTruck {
  const FleetTruck({
    required this.plan,
    required this.wardCode,
    required this.wardName,
    required this.mine,
    required this.phase,
    required this.noSignal,
    this.collects = true,
  });
  final TripPlan plan;
  final String wardCode, wardName;
  final bool mine; // the truck of the user's own trip, as Track follows it
  final double
  phase; // for a scenario of Developer tools: where along its trip it was at the start of the clock, 0 to 1
  final bool collects; // its ward has a collection today
  final bool
  noSignal; // only while Developer tools plays a scenario: its tracker has gone quiet: it stays where it was last seen

  Trip get trip => plan.trip;
  String get id => trip.id;
}

/// What a truck of the fleet is doing: driving its trip, gone quiet (no signal), not off yet, back from
/// its trip, or not out at all because its ward has no collection today.
enum FleetState { live, quiet, waiting, done, off }

/// Where a truck of the fleet is now.
typedef FleetPoint = ({FleetTruck truck, LatLng position, double progress, FleetState state, String road});

/// A number from 0 to 1 that is the same for [s] on every run, unlike [String.hashCode].
double stableFraction(String s) {
  var h = 0x811c9dc5;
  for (final c in s.codeUnits) {
    h = ((h ^ c) * 0x01000193) & 0xffffffff;
  }
  return h / 0xffffffff;
}

/// Every truck out on [shiftProvider]'s shift: the user's own trip first, then each ward's other
/// trips. A road is driven by one truck only: the user's trip keeps its roads, and a road that
/// lies in two wards goes to the first ward that lists it.
final fleetProvider = FutureProvider<List<FleetTruck>>((ref) async {
  final routes = ref.watch(routesRepositoryProvider), trips = ref.watch(tripsRepositoryProvider);
  final shift = ref.watch(shiftProvider);
  final schedule = ref.watch(scheduleRepositoryProvider), today = ref.watch(todayProvider);
  final myWard = ref.watch(profileProvider.select((p) => p.wardCode));
  final mine = await ref.watch(tripSetupProvider.future);
  final wards = await routes.wards();
  final names = {for (final w in wards) w.code: w.name};
  final taken = <String>{...?mine?.plan.trip.roadIds};
  final fleet = <FleetTruck>[
    if (mine != null)
      FleetTruck(
        plan: mine.plan,
        wardCode: myWard,
        wardName: names[myWard] ?? myWard,
        mine: true,
        phase: 0,
        noSignal: false,
        collects: (await schedule.day(myWard, today)).category != null,
      ),
  ];
  for (final ward in wards) {
    final collects = (await schedule.day(ward.code, today)).category != null;
    for (final trip in await trips.fleetOfWard(ward.code, shift)) {
      final roads = trip.roadIds.where((id) => !taken.contains(id)).toList();
      if (roads.isEmpty) continue;
      taken.addAll(roads);
      final plan = await trips.planTrip(
        Trip(id: trip.id, vehicle: trip.vehicle, roadIds: roads, startMinute: trip.startMinute),
        ward.code,
      );
      if (plan == null || plan.lengthM <= 0) continue;
      fleet.add(
        FleetTruck(
          plan: plan,
          wardCode: ward.code,
          wardName: ward.name,
          mine: false,
          phase: stableFraction(trip.id),
          // One truck in twelve has lost its signal, the same ones each time.
          noSignal: fleet.length % 12 == 6,
          collects: collects,
        ),
      );
    }
  }
  return fleet;
});

/// Where [truck] is at [now], at [speedMps]: on its trip since its start time, waiting at the start before
/// that, and at the end after it. While Developer tools plays a scenario ([playing]) the trucks drive round
/// and round instead, a few of them without a signal, so there is something to see at any time. The user's
/// own truck is where Track has it ([mineAt]).
FleetPoint fleetPointAt(
  FleetTruck truck,
  DateTime now,
  double speedMps, {
  TruckFix? mineAt,
  bool mineStale = false,
  bool playing = false,
}) {
  final plan = truck.plan, length = plan.lengthM;
  FleetPoint at(double m, FleetState state) => (
    truck: truck,
    position: plan.positionAt(m),
    progress: length == 0 ? 0 : m / length,
    state: state,
    road: plan.roads[plan.roadIndexAt(m)].route.name,
  );

  if (truck.mine && (playing || mineStale)) {
    return at((mineAt?.progress ?? 0) * length, mineAt == null || mineStale ? FleetState.quiet : FleetState.live);
  }
  if (playing) {
    final start = truck.phase * length;
    return truck.noSignal
        ? at(start, FleetState.quiet)
        : at((start + now.millisecondsSinceEpoch / 1000 * speedMps) % length, FleetState.live);
  }
  if (!truck.collects) return at(0, FleetState.off);
  final m = plan.metresAt(now, speedMps);
  return m == null ? at(0, FleetState.waiting) : at(m, m >= length ? FleetState.done : FleetState.live);
}
