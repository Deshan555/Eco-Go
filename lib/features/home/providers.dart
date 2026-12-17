import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_config.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/simulated_truck_source.dart';
import '../../data/stores/stores.dart';
import '../../data/truck_source.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import 'status.dart';

/// Today's date (midnight). Screens that stay open across midnight refresh with the minute tick.
final todayProvider = Provider<DateTime>((ref) {
  ref.watch(minuteTickProvider);
  return dateOnly(ref.watch(clockProvider)());
});

/// Fires every 30 s so time-based values (stale GPS, "today") stay current.
final minuteTickProvider = StreamProvider<int>((ref) => Stream.periodic(const Duration(seconds: 30), (i) => i));

final weekPlanProvider = FutureProvider.family<List<DayPlan>, DateTime>((ref, anyDay) {
  final ward = ref.watch(profileProvider.select((p) => p.wardCode));
  return ref.watch(scheduleRepositoryProvider).week(ward, anyDay);
});

final todayPlanProvider = FutureProvider<DayPlan>((ref) {
  final ward = ref.watch(profileProvider.select((p) => p.wardCode));
  return ref.watch(scheduleRepositoryProvider).day(ward, ref.watch(todayProvider));
});

/// The next day with a collection after today, within two weeks.
final nextCollectionProvider = FutureProvider<DayPlan?>((ref) async {
  final ward = ref.watch(profileProvider.select((p) => p.wardCode));
  final repo = ref.watch(scheduleRepositoryProvider), today = ref.watch(todayProvider);
  for (var i = 1; i <= 14; i++) {
    final d = await repo.day(ward, today.add(Duration(days: i)));
    if (d.category != null) return d;
  }
  return null;
});

/// The next [upcomingCount] days with a collection, today included, within two weeks.
const upcomingCount = 3;
final upcomingCollectionsProvider = FutureProvider<List<DayPlan>>((ref) async {
  final ward = ref.watch(profileProvider.select((p) => p.wardCode));
  final repo = ref.watch(scheduleRepositoryProvider), today = ref.watch(todayProvider);
  final out = <DayPlan>[];
  for (var i = 0; i <= 14 && out.length < upcomingCount; i++) {
    final d = await repo.day(ward, today.add(Duration(days: i)));
    if (d.category != null) out.add(d);
  }
  return out;
});

final holidayChangesProvider = FutureProvider<List<ScheduleException>>(
  (ref) => ref.watch(scheduleRepositoryProvider).exceptions(from: ref.watch(todayProvider)),
);

/// Last known truck fix and when the truck passed the user's road.
class TruckTrack {
  const TruckTrack({this.fix, this.passedAt});
  final TruckFix? fix;
  final DateTime? passedAt;
}

class TruckTracker extends Notifier<TruckTrack> {
  int? _lastEta;

  @override
  TruckTrack build() {
    // A new scenario or address starts a fresh trip.
    ref.watch(simSettingsProvider.select((s) => (s.scenario, s.run)));
    ref.watch(profileProvider.select((p) => (p.wardCode, p.roadId)));
    _lastEta = null;
    ref.listen(truckFixProvider, (_, next) {
      final fix = next.value;
      if (fix != null) _onFix(fix);
    });
    return const TruckTrack();
  }

  void _onFix(TruckFix fix) {
    final setup = ref.read(tripSetupProvider).value;
    var passedAt = state.passedAt;
    final fresh = ref.read(clockProvider)().difference(fix.at) <= staleAfter;
    if (setup != null && setup.tracked && fresh) {
      final speed = ref.read(truckSpeedProvider) * ref.read(simSettingsProvider).speedFactor;
      final at = fix.progress * setup.plan.lengthM;
      if (passedAt == null && at >= setup.userEndM!) {
        final hadEarlierFix = state.fix != null;
        passedAt = fix.at.subtract(Duration(seconds: ((at - setup.userEndM!) / speed).round()));
        if (hadEarlierFix) _event('passed', 'alert.passed.title', 'alert.passed.body', {'time': formatTime(passedAt)});
      }
      final eta = at >= setup.userStartM! ? 0 : ((setup.userStartM! - at) / speed / 60).ceil();
      final near = int.tryParse(ref.read(remindersProvider).option['near'] ?? '') ?? 10;
      if (_lastEta != null && _lastEta! > near && eta <= near && eta > 0) {
        _event('near', 'alert.near.title', 'alert.near.body.short', {'min': '$eta'});
      }
      _lastEta = eta;
    }
    state = TruckTrack(fix: fix, passedAt: passedAt);
  }

  /// Live reminders are fired on the device by the simulator in v1.
  void _event(String reminderId, String titleKey, String bodyKey, Map<String, String> params) {
    if (!ref.read(remindersProvider).isOn(reminderId)) return;
    final now = ref.read(clockProvider)();
    ref
        .read(localAlertsProvider.notifier)
        .add(
          AlertItem(
            id: 'live-$reminderId-${now.millisecondsSinceEpoch}',
            at: now,
            titleKey: titleKey,
            bodyKey: bodyKey,
            params: params,
            icon: reminderId == 'passed' ? 'checkCircle' : 'truck',
            tone: reminderId == 'passed' ? 'positive' : 'accent',
            target: '/track',
          ),
        );
    final s = Strings.instance;
    unawaited(ref.read(reminderSchedulerProvider).showNow(title: s.t(titleKey, params), body: s.t(bodyKey, params)));
  }
}

final truckTrackProvider = NotifierProvider<TruckTracker, TruckTrack>(TruckTracker.new);

/// The single answer the whole app agrees on: what is happening with today's collection.
final collectionStatusProvider = Provider<AsyncValue<CollectionStatus>>((ref) {
  ref.watch(minuteTickProvider);
  final plan = ref.watch(todayPlanProvider), setup = ref.watch(tripSetupProvider);
  if (plan.hasError) return AsyncError(plan.error!, plan.stackTrace!);
  if (setup.hasError) return AsyncError(setup.error!, setup.stackTrace!);
  if (!plan.hasValue || !setup.hasValue) return const AsyncLoading();

  final sim = ref.watch(simSettingsProvider);
  final track = ref.watch(truckTrackProvider);
  final profile = ref.watch(profileProvider);
  final day = plan.value!, trip = setup.value;
  final AppConfig config = ref.watch(configProvider);
  final delayed = sim.scenario == SimScenario.delayed;
  final delayStart = day.window.end;

  return AsyncData(
    deriveStatus(
      StatusInput(
        now: ref.watch(clockProvider)(),
        category: sim.scenario == SimScenario.none ? null : day.category,
        window: day.window,
        userRoadId: profile.roadId,
        tripRoadIds: trip?.plan.trip.roadIds ?? const [],
        delay: delayed
            ? (start: delayStart, end: delayStart.add(Duration(hours: config.demo['delayHours'] as int)))
            : null,
        delayReasonKey: delayed ? 'delay.repair' : null,
        fix: track.fix,
        passedUserRoadAt: track.passedAt,
        userRoadProgress: trip == null || !trip.tracked || trip.plan.lengthM == 0
            ? null
            : trip.userStartM! / trip.plan.lengthM,
        tripLengthM: trip?.plan.lengthM ?? 0,
        speedMps: ref.watch(truckSpeedProvider) * sim.speedFactor,
      ),
    ),
  );
});

/// "42 Church Rd": the service address as shown in headers.
final addressLineProvider = Provider<String>((ref) {
  final road = ref.watch(userRoadProvider).value;
  final house = ref.watch(profileProvider.select((p) => p.houseNo));
  return [house, road?.name ?? ''].where((s) => s.isNotEmpty).join(' ');
});
