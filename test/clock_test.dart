import 'package:dumpster/app/startup.dart';
import 'package:dumpster/data/providers.dart';
import 'package:dumpster/data/simulated_truck_source.dart';
import 'package:dumpster/features/home/providers.dart';
import 'package:dumpster/features/home/status.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The app at a time of the phone's clock: the state follows from the trip's fixed start time (07:00).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer base;
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    base = await bootstrap();
  });
  tearDownAll(() => base.dispose());

  Future<(ProviderContainer, void Function(DateTime))> at(DateTime start) async {
    var now = start;
    final c = ProviderContainer(
      overrides: [
        configProvider.overrideWithValue(base.read(configProvider)),
        prefsProvider.overrideWithValue(base.read(prefsProvider)),
        routesRepositoryProvider.overrideWithValue(base.read(routesRepositoryProvider)),
        clockProvider.overrideWithValue(() => now),
      ],
    );
    addTearDown(c.dispose);
    c.listen(collectionStatusProvider, (_, _) {});
    await c.read(tripSetupProvider.future);
    await c.read(todayPlanProvider.future);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    return (c, (DateTime t) => now = t);
  }

  CollectionStatus status(ProviderContainer c) {
    c.invalidate(collectionStatusProvider);
    return c.read(collectionStatusProvider).value!;
  }

  final day = DateTime(2026, 12, 22); // a Tuesday, with a collection

  test('before its start time the truck is only planned', () async {
    final (c, _) = await at(day.add(const Duration(hours: 6, minutes: 59)));
    expect(c.read(simSettingsProvider).byClock, isTrue);
    expect(status(c).state, CollectionState.scheduled);
    expect(c.read(truckTrackProvider).fix, isNull);
  });

  test('after it, the truck is where the clock puts it', () async {
    final (c, _) = await at(day.add(const Duration(hours: 7, minutes: 2)));
    final setup = c.read(tripSetupProvider).value!, speed = c.read(truckSpeedProvider);
    final s = status(c);
    expect(s.state, CollectionState.approaching);
    expect(s.progress, closeTo(120 * speed / setup.userStartM!, 0.001));
    // It arrives when the trip's timetable says, whenever the app was opened.
    final due = setup.plan.startsOn(day).add(Duration(seconds: (setup.userStartM! / speed).round()));
    expect(s.etaAt!.difference(due).inSeconds.abs(), lessThanOrEqualTo(1));
  });

  test('opened hours later, it has been, at the time it really passed', () async {
    final (c, _) = await at(day.add(const Duration(hours: 11, minutes: 50)));
    final setup = c.read(tripSetupProvider).value!, speed = c.read(truckSpeedProvider);
    final s = status(c);
    expect((s.state, s.stale), (CollectionState.completed, false));
    final passed = setup.plan.startsOn(day).add(Duration(seconds: (setup.userEndM! / speed).round()));
    expect(s.passedAt!.difference(passed).inSeconds.abs(), lessThanOrEqualTo(1));
  });

  test('no trip on a day with no collection', () async {
    final (c, _) = await at(DateTime(2026, 12, 20, 7, 5)); // a Sunday
    expect(status(c).state, CollectionState.none);
    expect(c.read(truckTrackProvider).fix, isNull);
  });

  test('a scenario of Developer tools takes the place of the clock, on any day, until the clock is picked', () async {
    final (c, _) = await at(DateTime(2026, 12, 20, 22));
    Future<CollectionState> play(SimScenario s) async {
      c.read(simSettingsProvider.notifier).set(SimSettings(scenario: s, run: s.index));
      await Future<void>.delayed(const Duration(milliseconds: 100));
      return status(c).state;
    }

    for (final s in SimScenario.values.where((s) => s != SimScenario.clock)) {
      expect((await play(s)).name, s.name);
    }
    expect(await play(SimScenario.clock), CollectionState.none);
  });

  test('fast forward never hurries the clock', () {
    expect(const SimSettings(fast: true).speedFactor, 1);
    expect(const SimSettings(fast: true, scenario: SimScenario.approaching).speedFactor, 8);
  });
}
