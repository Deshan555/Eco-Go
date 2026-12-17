import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../data/trips_repository.dart';
import '../../data/truck_source.dart';

/// One truck of the city's fleet and the trip it drives.
class FleetTruck {
  const FleetTruck({
    required this.plan,
    required this.wardCode,
    required this.wardName,
    required this.mine,
    required this.phase,
    required this.noSignal,
  });
  final TripPlan plan;
  final String wardCode, wardName;
  final bool mine; // the truck of the user's own trip, as Track follows it
  final double phase; // where along its trip it was at the start of the clock, 0 to 1
  final bool noSignal; // its tracker has gone quiet: it stays where it was last seen

  Trip get trip => plan.trip;
  String get id => trip.id;
}

/// Where a truck of the fleet is now.
typedef FleetPoint = ({FleetTruck truck, LatLng position, double progress, bool live, String road});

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
      ),
  ];
  for (final ward in wards) {
    for (final trip in await trips.fleetOfWard(ward.code, shift)) {
      final roads = trip.roadIds.where((id) => !taken.contains(id)).toList();
      if (roads.isEmpty) continue;
      taken.addAll(roads);
      final plan = await trips.planTrip(Trip(id: trip.id, vehicle: trip.vehicle, roadIds: roads), ward.code);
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
        ),
      );
    }
  }
  return fleet;
});

/// Where [truck] is at [now], driving its trip round and round at [speedMps]. The user's own
/// truck is where Track has it ([mineAt]), or at the start of its trip before the first fix.
FleetPoint fleetPointAt(FleetTruck truck, DateTime now, double speedMps, {TruckFix? mineAt, bool mineStale = false}) {
  final plan = truck.plan, length = plan.lengthM;
  if (truck.mine) {
    final m = (mineAt?.progress ?? 0) * length;
    return (
      truck: truck,
      position: mineAt?.position ?? plan.positionAt(0),
      progress: mineAt?.progress ?? 0,
      live: mineAt != null && !mineStale,
      road: plan.roads[plan.roadIndexAt(m)].route.name,
    );
  }
  final start = truck.phase * length;
  final m = truck.noSignal ? start : (start + now.millisecondsSinceEpoch / 1000 * speedMps) % length;
  return (
    truck: truck,
    position: plan.positionAt(m),
    progress: m / length,
    live: !truck.noSignal,
    road: plan.roads[plan.roadIndexAt(m)].route.name,
  );
}
