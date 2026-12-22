import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/app_config.dart';
import '../../config/categories.dart';
import '../../data/live_trip.dart';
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

/// The month of [anyDay] in full weeks, Monday to Sunday: the first and last hold days of the months beside it.
final monthPlanProvider = FutureProvider.family<List<List<DayPlan>>, DateTime>((ref, anyDay) async {
  final ward = ref.watch(profileProvider.select((p) => p.wardCode));
  final repo = ref.watch(scheduleRepositoryProvider);
  final first = DateTime(anyDay.year, anyDay.month), next = DateTime(anyDay.year, anyDay.month + 1);
  return [
    for (var d = mondayOf(first); d.isBefore(next); d = DateTime(d.year, d.month, d.day + 7)) await repo.week(ward, d),
  ];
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

/// When the last "truck is near" alert went out. Simple mode shows it on the whole screen (main.dart).
class NearAlert extends Notifier<DateTime?> {
  @override
  DateTime? build() => null;
  void fire(DateTime at) => state = at;
}

final nearAlertProvider = NotifierProvider<NearAlert, DateTime?>(NearAlert.new);

class TruckTracker extends Notifier<TruckTrack> {
  int? _lastEta;

  @override
  TruckTrack build() {
    // A new day, scenario or address starts a fresh trip.
    ref.watch(todayProvider);
    ref.watch(simSettingsProvider.select((s) => (s.scenario, s.run)));
    ref.watch(profileProvider.select((p) => (p.wardCode, p.roadId)));
    _lastEta = null;
    ref.listen(truckFixProvider, (_, next) {
      // While it loads it still holds the last trip's position, which says nothing about this one.
      final fix = next.isLoading ? null : next.value;
      if (fix != null) _onFix(fix);
    });
    return const TruckTrack();
  }

  void _onFix(TruckFix fix) {
    final setup = ref.read(tripSetupProvider).value;
    var passedAt = state.passedAt;
    final fresh = ref.read(clockProvider)().difference(fix.at) <= staleAfter;
    if (setup != null && setup.tracked) {
      final speed = ref.read(truckSpeedProvider) * ref.read(simSettingsProvider).speedFactor;
      final at = fix.progress * setup.plan.lengthM;
      if (passedAt == null && at >= setup.userEndM!) {
        final hadEarlierFix = state.fix != null;
        passedAt = fix.at.subtract(Duration(seconds: ((at - setup.userEndM!) / speed).round()));
        if (hadEarlierFix && fresh) {
          _event('passed', 'alert.passed.title', 'alert.passed.body', {'time': formatTime(passedAt)});
        }
      }
      final eta = at >= setup.userStartM! ? 0 : ((setup.userStartM! - at) / speed / 60).ceil();
      final near = int.tryParse(ref.read(remindersProvider).option['near'] ?? '') ?? 10;
      if (fresh && _lastEta != null && _lastEta! > near && eta <= near && eta > 0) {
        _event('near', 'alert.near.title', 'alert.near.body.short', {'min': '$eta'});
      }
      if (fresh) _lastEta = eta;
    }
    state = TruckTrack(fix: fix, passedAt: passedAt);
  }

  /// Live reminders are fired on the device by the simulator in v1.
  void _event(String reminderId, String titleKey, String bodyKey, Map<String, String> params) {
    if (!ref.read(remindersProvider).isOn(reminderId)) return;
    final now = ref.read(clockProvider)();
    if (reminderId == 'near') ref.read(nearAlertProvider.notifier).fire(now);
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
    unawaited(
      ref
          .read(reminderSchedulerProvider)
          .showNow(
            title: s.t(titleKey, params),
            body: s.t(bodyKey, params),
            route: reminderId == 'passed' ? '/home' : '/track', // after the truck has been: Home's report-missed
          ),
    );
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
        // A scenario shows its state on any day, also one with no collection.
        category: sim.byClock
            ? day.category
            : sim.scenario == SimScenario.none
            ? null
            : day.category ?? CategoryId.org,
        window: day.window,
        cancelled: sim.scenario == SimScenario.cancelled,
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

/// The live trip card on the lock screen and in the notification shade while the truck is on its way
/// to the citizen's address: Track's trip card, in the same words. For half an hour after the truck
/// has been, it says when; otherwise there is none. Off when the "Live trip on lock screen" reminder is off.
final liveTripCardProvider = Provider<LiveTripCard?>((ref) {
  if (!ref.watch(remindersProvider.select((r) => r.isOn('live')))) return null;
  return liveTripCard(
    ref.watch(collectionStatusProvider).value,
    ref.watch(tripSetupProvider).value,
    address: ref.watch(addressLineProvider),
    ward: ref.watch(userWardProvider).value?.name ?? '',
    now: ref.watch(clockProvider)(),
    t: Strings.instance,
  );
});

/// A road's name as written on the trip card: an area in the survey ("Aluthmawatha (area)") by its name alone.
String _roadName(String name) => name.replaceFirst(RegExp(r'\s*\(area\)$'), '');

/// The card for status [s] on the trip [setup], for the citizen at [address] in [ward], in the words
/// of [t]; null when there is none to show.
LiveTripCard? liveTripCard(
  CollectionStatus? s,
  TripSetup? setup, {
  required String address,
  required String ward,
  required DateTime now,
  required Strings t,
}) {
  if (s == null || setup == null || !s.tracked || !setup.tracked) return null;
  final approaching = s.state == CollectionState.approaching;
  final done =
      s.state == CollectionState.completed &&
      s.passedAt != null &&
      now.difference(s.passedAt!) < const Duration(minutes: 30);
  if (!approaching && !done) return null;

  // Where the truck is, relative to the citizen's road: as on Track's trip card and Home.
  final roads = setup.plan.roads;
  final current = roads.indexWhere((r) => r.route.id == s.currentRoadId);
  final gap = current < 0 ? null : setup.userIndex - current;
  final onWay = approaching && !s.stale && s.etaAt != null;
  final here = gap != null && gap <= 0;
  final reached = done
      ? 4
      : !onWay
      ? 0
      : here
      ? 3
      : gap == 1
      ? 2
      : 1;
  final category = s.category == null ? '' : t.t(categories[s.category]!.labelKey);
  final truck = [
    category.isEmpty ? t.t('track.title.none') : t.t('track.title', {'category': category}),
    setup.plan.trip.vehicle.operator,
  ].where((x) => x.isNotEmpty).join(' · ');
  final (whenLabel, whenValue) = onWay
      ? (t.t('track.card.eta'), formatTime(s.etaAt!))
      : done
      ? (t.t('track.card.done'), formatTime(s.passedAt!))
      : (t.t('track.card.planned'), formatWindow(s.window.start, s.window.end));

  // The plain title and text, for watches, screen readers and anywhere the card itself isn't drawn.
  final headline = done
      ? t.t('notif.live.done.title')
      : s.stale
      ? t.t('home.hero.stale')
      : here
      ? t.t('notif.live.here')
      : s.etaMin == null
      ? t.t('track.title.none')
      : t.t('home.hero.eta', {'min': s.etaMin});
  final params = {
    'road': current < 0 ? '' : roads[current].route.name,
    'roads': gap ?? 0,
    'time': s.etaAt == null ? '' : formatTime(s.etaAt!),
    'seen': s.lastFixAt == null ? '' : formatTime(s.lastFixAt!),
  };
  final detail = done
      ? t.t('notif.live.done.lead')
      : t.t(
          s.stale
              ? 'home.sub.stale'
              : gap == 1
              ? 'home.sub.approaching.before'
              : gap != null && gap >= 2 && s.etaAt != null
              ? 'home.sub.approaching.far'
              : here
              ? 'home.sub.approaching.yours'
              : 'home.sub.approaching',
          params,
        );

  return LiveTripCard(
    title: [headline, category].where((x) => x.isNotEmpty).join(' · '),
    detail: detail,
    fromLabel: t.t('track.card.from'),
    fromRoad: current < 0 ? t.t('track.card.depot') : _roadName(roads[current].route.name),
    fromSub: ward,
    toLabel: t.t('track.yourRoad'),
    toRoad: _roadName(roads[setup.userIndex].route.name),
    toSub: address,
    steps: [
      for (final k in ['route', 'near', 'here', 'done']) t.t('home.step.$k'),
    ],
    reached: reached,
    whenLabel: whenLabel,
    when: whenValue,
    truckLine: truck,
    channelName: t.t('notif.live.channel'),
    channelDescription: t.t('notif.live.channel.sub'),
    stale: s.stale,
    ongoing: !done,
    timeout: done ? const Duration(minutes: 30) - now.difference(s.passedAt!) : const Duration(minutes: 15),
  );
}

/// Keeps the lock-screen card in step with [liveTripCardProvider]: shown, updated or cleared as it
/// changes, from the moment something watches this (the tabs, once someone is signed in).
final liveTripSyncProvider = Provider<void>((ref) {
  final notifier = ref.watch(liveTripNotifierProvider);
  ref.listen(
    liveTripCardProvider,
    (_, card) => card == null ? notifier.clear() : notifier.show(card),
    fireImmediately: true,
  );
});
