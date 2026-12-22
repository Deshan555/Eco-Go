import 'package:dumpster/config/categories.dart';
import 'package:dumpster/data/truck_source.dart';
import 'package:dumpster/features/home/status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';

void main() {
  final now = DateTime(2026, 12, 8, 8, 12);
  final window = (start: DateTime(2026, 12, 8, 7), end: DateTime(2026, 12, 8, 10));
  const roads = ['A', 'B', 'C'];

  TruckFix fix({double progress = 0.25, Duration age = Duration.zero}) =>
      TruckFix(at: now.subtract(age), position: const LatLng(6.97, 79.87), roadId: 'A', progress: progress);

  StatusInput input({
    CategoryId? category = CategoryId.org,
    TruckFix? fix,
    DateTime? passedAt,
    TimeWindowOrNull delay,
    bool cancelled = false,
    double? userRoadProgress = 0.5,
    String userRoadId = 'B',
  }) => StatusInput(
    now: now,
    category: category,
    window: window,
    userRoadId: userRoadId,
    tripRoadIds: roads,
    fix: fix,
    passedUserRoadAt: passedAt,
    cancelled: cancelled,
    delay: delay,
    delayReasonKey: delay == null ? null : 'delay.repair',
    userRoadProgress: userRoadProgress,
    tripLengthM: 3600,
    speedMps: 3,
  );

  test('no category means no collection today', () {
    final s = deriveStatus(input(category: null, fix: fix()));
    expect(s.state, CollectionState.none);
    expect(s.etaMin, isNull);
  });

  test('no fix yet is scheduled', () {
    final s = deriveStatus(input());
    expect(s.state, CollectionState.scheduled);
    expect(s.progress, 0);
    expect(s.live, isFalse);
  });

  test('a fresh fix is approaching, with ETA and progress', () {
    final s = deriveStatus(input(fix: fix(progress: 0.25)));
    expect(s.state, CollectionState.approaching);
    // 25% of 3600 m left to the user's road at 3 m/s = 300 s.
    expect(s.etaMin, 5);
    expect(s.etaAt, now.add(const Duration(seconds: 300)));
    expect(s.progress, closeTo(0.5, 1e-9));
    expect(s.stale, isFalse);
    expect(s.live, isTrue);
    expect(s.currentRoadId, 'A');
  });

  test('ETA never shows less than one minute', () {
    expect(deriveStatus(input(fix: fix(progress: 0.499))).etaMin, 1);
  });

  test('a fix older than five minutes is stale and has no ETA', () {
    final s = deriveStatus(input(fix: fix(age: const Duration(minutes: 14))));
    expect(s.state, CollectionState.approaching);
    expect(s.stale, isTrue);
    expect(s.etaMin, isNull);
    expect(s.live, isFalse);
    expect(s.lastFixAt, now.subtract(const Duration(minutes: 14)));
  });

  test('a fix exactly at the threshold is still live', () {
    expect(deriveStatus(input(fix: fix(age: staleAfter))).stale, isFalse);
    expect(deriveStatus(input(fix: fix(age: staleAfter + const Duration(seconds: 1)))).stale, isTrue);
  });

  test('passed the user road is completed, whatever else is set', () {
    final passed = now.subtract(const Duration(minutes: 3));
    final s = deriveStatus(input(fix: fix(progress: 0.7), passedAt: passed, delay: (start: now, end: now)));
    expect(s.state, CollectionState.completed);
    expect(s.passedAt, passed);
    expect(s.progress, 1);
    expect(s.etaMin, isNull);
  });

  test('a delay wins over a fix and keeps the new window', () {
    final delay = (start: DateTime(2026, 12, 8, 10), end: DateTime(2026, 12, 8, 13));
    final s = deriveStatus(input(fix: fix(progress: 0.11), delay: delay));
    expect(s.state, CollectionState.delayed);
    expect(s.delay, delay);
    expect(s.delayReasonKey, 'delay.repair');
    expect(s.etaMin, isNull);
    expect(s.progress, closeTo(0.22, 1e-9));
  });

  test('cancelled wins over a delay and a fix, but not over a truck that has been', () {
    final s = deriveStatus(input(cancelled: true, fix: fix(), delay: (start: now, end: now)));
    expect(s.state, CollectionState.cancelled);
    expect(s.etaMin, isNull);
    expect(s.progress, 0);
    expect(deriveStatus(input(cancelled: true, passedAt: now)).state, CollectionState.completed);
    expect(deriveStatus(input(cancelled: true, category: null)).state, CollectionState.none);
  });

  test('a delay without any fix is still delayed', () {
    final s = deriveStatus(input(delay: (start: now, end: now)));
    expect(s.state, CollectionState.delayed);
    expect(s.progress, 0);
  });

  test('a road that is not on the trip is untracked: no ETA, no progress', () {
    final s = deriveStatus(input(fix: fix(), userRoadProgress: null, userRoadId: 'Z'));
    expect(s.tracked, isFalse);
    expect(s.state, CollectionState.approaching);
    expect(s.etaMin, isNull);
    expect(s.progress, 0);
  });
}

typedef TimeWindowOrNull = ({DateTime start, DateTime end})?;
