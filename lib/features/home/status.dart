import '../../config/categories.dart';
import '../../data/models.dart';
import '../../data/truck_source.dart';

enum CollectionState {
  scheduled,
  approaching,
  completed,
  delayed,
  cancelled,
  none;

  /// Whether there is a truck out to follow: on its way, or late.
  bool get truckOut => this == approaching || this == delayed;
}

class StatusInput {
  const StatusInput({
    required this.now,
    required this.category,
    required this.window,
    required this.userRoadId,
    required this.tripRoadIds,
    this.cancelled = false,
    this.delay,
    this.delayReasonKey,
    this.fix,
    this.passedUserRoadAt,
    this.userRoadProgress,
    this.tripLengthM = 0,
    this.speedMps = 3,
  });
  final DateTime now;
  final CategoryId? category; // null = no collection today
  final TimeWindow window;
  final bool cancelled; // the council called today's collection off
  final TimeWindow? delay;
  final String? delayReasonKey;
  final TruckFix? fix; // last known fix, even if old
  final String userRoadId;
  final List<String> tripRoadIds;
  final DateTime? passedUserRoadAt;

  /// Where the user's road starts along the trip, 0..1. Null when it is not on the trip.
  final double? userRoadProgress;
  final double tripLengthM, speedMps;
}

class CollectionStatus {
  const CollectionStatus({
    required this.state,
    required this.window,
    this.category,
    this.etaMin,
    this.etaAt,
    this.stale = false,
    this.progress = 0,
    this.currentRoadId,
    this.passedAt,
    this.delay,
    this.delayReasonKey,
    this.lastFixAt,
    this.tracked = true,
  });
  final CollectionState state;
  final CategoryId? category;
  final TimeWindow window;
  final int? etaMin;
  final DateTime? etaAt;
  final bool stale; // true when the last fix is older than staleAfter
  final double progress; // 0..1 for the hero progress bar
  final String? currentRoadId;
  final DateTime? passedAt;
  final TimeWindow? delay;
  final String? delayReasonKey;
  final DateTime? lastFixAt;
  final bool tracked; // false when the user's road is not on the trip

  /// True when live positions can be shown (a fresh fix exists).
  bool get live => lastFixAt != null && !stale;
}

const staleAfter = Duration(minutes: 5);

/// Pure function. First matching rule wins:
/// no category -> none; passed -> completed; cancelled; delay -> delayed; any fix -> approaching; else scheduled.
CollectionStatus deriveStatus(StatusInput input) {
  final fix = input.fix;
  final tracked = input.userRoadProgress != null && input.tripRoadIds.contains(input.userRoadId);
  if (input.category == null) {
    return CollectionStatus(state: CollectionState.none, window: input.window, tracked: tracked);
  }
  // Once the truck has been, it no longer matters how old its last position is.
  final stale = fix != null && input.passedUserRoadAt == null && input.now.difference(fix.at) > staleAfter;

  double progress = 0;
  int? etaMin;
  DateTime? etaAt;
  if (fix != null && tracked) {
    final target = input.userRoadProgress!;
    progress = target <= 0 ? 1 : (fix.progress / target).clamp(0.0, 1.0);
    if (!stale && input.speedMps > 0) {
      final metres = ((target - fix.progress) * input.tripLengthM).clamp(0.0, double.infinity);
      final seconds = metres / input.speedMps;
      etaMin = (seconds / 60).ceil().clamp(1, 999);
      etaAt = fix.at.add(Duration(seconds: seconds.round()));
    }
  }

  CollectionStatus build(CollectionState state, {double? progressOverride, bool eta = false}) => CollectionStatus(
    state: state,
    category: input.category,
    window: input.window,
    etaMin: eta ? etaMin : null,
    etaAt: eta ? etaAt : null,
    stale: stale,
    progress: progressOverride ?? progress,
    currentRoadId: fix?.roadId,
    passedAt: input.passedUserRoadAt,
    delay: input.delay,
    delayReasonKey: input.delayReasonKey,
    lastFixAt: fix?.at,
    tracked: tracked,
  );

  if (input.passedUserRoadAt != null) return build(CollectionState.completed, progressOverride: 1);
  if (input.cancelled) return build(CollectionState.cancelled, progressOverride: 0);
  if (input.delay != null) return build(CollectionState.delayed);
  // For a road off the trip there is no passing to see: a finished trip leaves only the planned window.
  if (fix != null && (tracked || fix.progress < 1)) return build(CollectionState.approaching, eta: true);
  return build(CollectionState.scheduled, progressOverride: 0);
}
