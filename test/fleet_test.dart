import 'package:dumpster/app/startup.dart';
import 'package:dumpster/data/providers.dart';
import 'package:dumpster/features/fleet/fleet.dart';
import 'package:dumpster/lib_util/geo.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the fleet: the user\'s truck first, every road driven by one truck, trucks moving along their roads', () async {
    SharedPreferences.setMockInitialValues({});
    final container = await bootstrap();
    addTearDown(container.dispose);
    final fleet = await container.read(fleetProvider.future);
    final mine = await container.read(tripSetupProvider.future);

    // Enough trucks to need grouping on the map, the user's own one first and only once.
    expect(fleet.length, greaterThan(20));
    expect(fleet.first.mine, isTrue);
    expect(fleet.first.trip.id, mine!.plan.trip.id);
    expect(fleet.where((t) => t.mine), hasLength(1));
    expect(fleet.map((t) => t.id).toSet(), hasLength(fleet.length));

    // No road is driven by two trucks.
    final roads = [for (final t in fleet) ...t.plan.roads.map((r) => r.route.id)];
    expect(roads.toSet(), hasLength(roads.length));

    // A few trucks have no signal, always the same ones.
    expect(fleet.where((t) => t.noSignal), isNotEmpty);
    expect(fleet.where((t) => t.noSignal).length, lessThan(fleet.length ~/ 3));
    expect(stableFraction('trip-x'), stableFraction('trip-x'));

    final t0 = DateTime(2026, 12, 14, 9), t1 = t0.add(const Duration(seconds: 30));
    for (final truck in fleet.where((t) => !t.mine)) {
      final a = fleetPointAt(truck, t0, 4), b = fleetPointAt(truck, t1, 4);
      // On its own trip's line, whatever the time.
      expect(metresBetween(a.position, truck.plan.positionAt(a.progress * truck.plan.lengthM)), lessThan(1));
      expect(truck.plan.roads.map((r) => r.route.name), contains(a.road));
      if (truck.noSignal) {
        expect(b.position, a.position);
        expect(a.live, isFalse);
      } else {
        expect(a.live, isTrue);
        // 30 s at 4 m/s, unless it has just come round to the start of its trip again.
        if (b.progress > a.progress) expect((b.progress - a.progress) * truck.plan.lengthM, closeTo(120, 1));
      }
    }

    // The user's truck is where Track has it; before the first fix it waits at the start, not live.
    final waiting = fleetPointAt(fleet.first, t0, 4);
    expect(waiting.live, isFalse);
    expect(waiting.position, fleet.first.plan.positionAt(0));
  });
}
