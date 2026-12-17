import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/location.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../home/providers.dart';

enum NearbyPhase { idle, locating, found, outside, denied, off, failed }

/// The collection routes nearest to the phone, and when the nearest one is next collected.
class Nearby {
  const Nearby(this.phase, {this.routes = const [], this.next});
  final NearbyPhase phase;
  final List<NearestRoute> routes; // nearest first; empty unless found or outside
  final DayPlan? next; // next collection day in the nearest route's ward
  NearestRoute? get nearest => routes.firstOrNull;
}

/// Starts idle. If the app already has the location permission it looks once on its own;
/// otherwise it waits for the citizen to tap "Use my location".
class NearbyController extends Notifier<Nearby> {
  @override
  Nearby build() {
    Future.microtask(() async {
      if (await ref.read(locationServiceProvider).allowed()) await locate(ask: false);
    });
    return const Nearby(NearbyPhase.idle);
  }

  Future<void> locate({bool ask = true}) async {
    if (state.phase == NearbyPhase.locating) return;
    final before = state;
    state = Nearby(NearbyPhase.locating, routes: before.routes, next: before.next);
    final result = await ref.read(locationServiceProvider).current(ask: ask);
    if (!ref.mounted) return;
    if (result.status != LocationStatus.ok) {
      // A silent look that fails leaves the card as it was; an asked one explains why.
      state = !ask
          ? before
          : Nearby(switch (result.status) {
              LocationStatus.denied => NearbyPhase.denied,
              LocationStatus.off => NearbyPhase.off,
              _ => NearbyPhase.failed,
            });
      return;
    }
    try {
      final repo = ref.read(routesRepositoryProvider), here = result.position!;
      // Only a position inside a ward's outer bound counts as covered.
      final covered = (await repo.covering(here)).isNotEmpty;
      // Outside, only the single closest route is named; inside, routes in covered wards only.
      final all = await repo.nearest(here, limit: covered ? 6 : 1);
      final inside = all.where((n) => n.covered).take(3).toList();
      final routes = covered && inside.isNotEmpty ? inside : all.take(covered ? 3 : 1).toList();
      if (!ref.mounted) return;
      if (routes.isEmpty) {
        state = const Nearby(NearbyPhase.failed);
        return;
      }
      final schedule = ref.read(scheduleRepositoryProvider), today = ref.read(todayProvider);
      DayPlan? next;
      for (var i = 0; i <= 14 && next == null; i++) {
        final d = await schedule.day(routes.first.ward.code, today.add(Duration(days: i)));
        if (d.category != null) next = d;
      }
      if (!ref.mounted) return;
      state = Nearby(covered ? NearbyPhase.found : NearbyPhase.outside, routes: routes, next: next);
    } on Object {
      if (ref.mounted) state = const Nearby(NearbyPhase.failed);
    }
  }
}

final nearbyProvider = NotifierProvider<NearbyController, Nearby>(NearbyController.new);
