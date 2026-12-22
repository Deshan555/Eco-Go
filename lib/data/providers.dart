import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/app_config.dart';
import 'location.dart';
import 'map_cache.dart';
import 'models.dart';
import 'notifications.dart';
import 'routes_repository.dart';
import 'schedule_repository.dart';
import 'simulated_truck_source.dart';
import 'stores/json_store.dart';
import 'stores/stores.dart';
import 'trips_repository.dart';
import 'truck_source.dart';

// ---- Loaded at startup and injected with overrides (see app/startup.dart) ----
final prefsProvider = Provider<SharedPreferences>((ref) => throw UnimplementedError('override at startup'));
final configProvider = Provider<AppConfig>((ref) => throw UnimplementedError('override at startup'));

final jsonStoreProvider = Provider<JsonStore>((ref) => JsonStore(ref.watch(prefsProvider)));

/// The clock. Override in tests; never call DateTime.now() in providers or widgets.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

// ---- Repositories: swap these for API-backed implementations later ----
final routesRepositoryProvider = Provider<RoutesRepository>((ref) => AssetRoutesRepository());

final scheduleRepositoryProvider = Provider<ScheduleRepository>(
  (ref) => ConfigScheduleRepository(ref.watch(configProvider).schedule),
);

final tripsRepositoryProvider = Provider<TripsRepository>(
  (ref) => ConfigTripsRepository(ref.watch(configProvider).trips, ref.watch(routesRepositoryProvider)),
);

/// Map tile cache settings. Resolved at startup; the default keeps tests off the file system.
final mapCacheSettingsProvider = Provider<MapCacheSettings>(
  (ref) => const MapCacheSettings(maxBytes: tileCacheMb * 1000 * 1000, freshFor: null),
);

/// Bytes of map kept on the phone. Invalidate after clearing.
final mapCacheBytesProvider = FutureProvider.autoDispose<int>((ref) async {
  final cache = ref.watch(mapCacheSettingsProvider);
  return await folderBytes(cache.tilesPath) + await fileBytes(cache.map3dPath);
});

/// The phone's location. Override in tests.
final locationServiceProvider = Provider<LocationService>((ref) => const DeviceLocationService());

final reminderSchedulerProvider = Provider<ReminderScheduler>((ref) => const NoopReminderScheduler());

// ---- Trip for the user's ward ----
final shiftProvider = Provider<Shift>((ref) => Shift.day);

final truckSpeedProvider = Provider<double>(
  (ref) => (ref.watch(configProvider).demo['truckSpeedMps'] as num).toDouble(),
);

final userRoadProvider = FutureProvider<RouteSummary?>(
  (ref) => ref.watch(routesRepositoryProvider).route(ref.watch(profileProvider.select((p) => p.roadId))),
);

/// The outer bound of each ward's covered area, for drawing on the map.
final coverageProvider = FutureProvider<List<List<LatLng>>>(
  (ref) async => [
    for (final w in await ref.watch(routesRepositoryProvider).wards())
      if (w.boundary.length >= 3) w.boundary,
  ],
);

final userWardProvider = FutureProvider<Ward?>((ref) async {
  final code = ref.watch(profileProvider.select((p) => p.wardCode));
  return (await ref.watch(routesRepositoryProvider).wards()).where((w) => w.code == code).firstOrNull;
});

/// The trip plan plus where the user's road sits on it. `userStartM` is null when
/// the user's road is not on the trip (for example an unsurveyed road).
class TripSetup {
  const TripSetup({required this.plan, this.userIndex = -1});
  final TripPlan plan;
  final int userIndex;
  bool get tracked => userIndex >= 0;
  double? get userStartM => tracked ? plan.roads[userIndex].startM : null;
  double? get userEndM => tracked ? plan.roads[userIndex].endM : null;
}

final tripSetupProvider = FutureProvider<TripSetup?>((ref) async {
  final (ward, road) = ref.watch(profileProvider.select((p) => (p.wardCode, p.roadId)));
  final plan = await ref.watch(tripsRepositoryProvider).plan(ward, ref.watch(shiftProvider), roadId: road);
  return plan == null ? null : TripSetup(plan: plan, userIndex: plan.indexOfRoad(road));
});

// ---- Truck positions ----
class SimSettingsNotifier extends Notifier<SimSettings> {
  @override
  SimSettings build() => const SimSettings();
  void set(SimSettings s) {
    if (!demoControls) return; // only Developer tools may take the place of the clock
    state = s;
    ref.read(simListenableProvider).value = s;
  }
}

final simSettingsProvider = NotifierProvider<SimSettingsNotifier, SimSettings>(SimSettingsNotifier.new);
final simListenableProvider = Provider<ValueNotifier<SimSettings>>((ref) {
  final n = ValueNotifier(const SimSettings());
  ref.onDispose(n.dispose);
  return n;
});

/// Worked out from the trips' start times and the phone's clock in v1. Replace with a live feed by returning another [TruckSource].
final truckSourceProvider = Provider<TruckSource>((ref) {
  final demo = ref.watch(configProvider).demo;
  return SimulatedTruckSource(
    settings: ref.watch(simListenableProvider),
    speedMps: ref.watch(truckSpeedProvider),
    startMinutesAway: demo['startMinutesAway'] as int,
    staleMinutes: demo['staleMinutes'] as int,
    clock: ref.watch(clockProvider),
    collectsOn: (day) async =>
        (await ref.read(scheduleRepositoryProvider).day(ref.read(profileProvider).wardCode, day)).category != null,
    resolve: (tripId) async {
      final setup = await ref.read(tripSetupProvider.future);
      if (setup == null || setup.plan.trip.id != tripId) return null;
      return SimSetup(
        plan: setup.plan,
        userStartM: setup.userStartM ?? setup.plan.lengthM,
        userEndM: setup.userEndM ?? setup.plan.lengthM,
      );
    },
  );
});

/// A new scenario is a new trip, so its positions start afresh too; until the first one, this is loading.
final truckFixProvider = StreamProvider<TruckFix?>((ref) async* {
  ref.watch(simSettingsProvider.select((s) => (s.scenario, s.run)));
  final setup = await ref.watch(tripSetupProvider.future);
  if (setup == null) return;
  yield* ref.watch(truckSourceProvider).watch(setup.plan.trip.id);
});
