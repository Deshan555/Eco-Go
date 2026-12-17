import 'dart:async';

import 'package:flutter/foundation.dart';

import 'trips_repository.dart';
import 'truck_source.dart';

enum SimScenario { approaching, scheduled, completed, delayed, none }

@immutable
class SimSettings {
  const SimSettings({this.scenario = SimScenario.approaching, this.stale = false, this.fast = false, this.run = 0});
  final SimScenario scenario;
  final bool stale; // GPS frozen: the last fix is back-dated and no new ones arrive
  final bool fast; // 8x speed, for demos
  final int run; // bump to restart the scenario

  double get speedFactor => fast ? 8 : 1;

  SimSettings copyWith({SimScenario? scenario, bool? stale, bool? fast, int? run}) => SimSettings(
    scenario: scenario ?? this.scenario,
    stale: stale ?? this.stale,
    fast: fast ?? this.fast,
    run: run ?? this.run,
  );
}

/// What the simulator needs to know about a trip.
class SimSetup {
  const SimSetup({required this.plan, required this.userStartM, required this.userEndM});
  final TripPlan plan;
  final double userStartM, userEndM;
}

/// Walks the trip path at a steady speed and emits a fix every [tick].
/// Replace with a live feed by implementing [TruckSource].
class SimulatedTruckSource implements TruckSource {
  SimulatedTruckSource({
    required this.resolve,
    required this.settings,
    required this.speedMps,
    this.startMinutesAway = 12,
    this.staleMinutes = 14,
    this.tick = const Duration(seconds: 4),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Future<SimSetup?> Function(String tripId) resolve;
  final ValueListenable<SimSettings> settings;
  final double speedMps;
  final int startMinutesAway, staleMinutes;
  final Duration tick;
  final DateTime Function() _clock;

  @override
  Stream<TruckFix?> watch(String tripId) {
    late final StreamController<TruckFix?> out;
    Timer? timer;
    SimSetup? setup;
    SimSettings? applied;
    var distance = 0.0;
    var staleSent = false;

    TruckFix fixAt(DateTime at) {
      final plan = setup!.plan;
      final d = distance.clamp(0.0, plan.lengthM);
      return TruckFix(
        at: at,
        position: plan.positionAt(d),
        roadId: plan.roads[plan.roadIndexAt(d)].route.id,
        progress: plan.lengthM == 0 ? 0 : d / plan.lengthM,
      );
    }

    void step({required bool advance}) {
      final s = settings.value, su = setup;
      if (su == null || out.isClosed) return;
      if (applied?.scenario != s.scenario || applied?.run != s.run) {
        distance = switch (s.scenario) {
          SimScenario.approaching => (su.userStartM - startMinutesAway * 60 * speedMps).clamp(0.0, su.userStartM),
          SimScenario.completed => (su.userEndM + 15 * 60 * speedMps).clamp(0.0, su.plan.lengthM),
          SimScenario.delayed => su.userStartM * 0.22,
          _ => 0,
        };
        staleSent = false;
        advance = false;
      }
      applied = s;
      if (s.scenario == SimScenario.scheduled || s.scenario == SimScenario.none) return;
      if (s.stale) {
        if (!staleSent) {
          staleSent = true;
          out.add(fixAt(_clock().subtract(Duration(minutes: staleMinutes))));
          out.add(null);
        }
        return;
      }
      staleSent = false;
      if (advance && s.scenario != SimScenario.delayed) {
        distance += speedMps * s.speedFactor * tick.inMilliseconds / 1000;
      }
      out.add(fixAt(_clock()));
    }

    void onSettings() => step(advance: false);

    out = StreamController<TruckFix?>(
      onListen: () async {
        setup = await resolve(tripId);
        if (out.isClosed) return;
        settings.addListener(onSettings);
        step(advance: false);
        timer = Timer.periodic(tick, (_) => step(advance: true));
      },
      onCancel: () {
        timer?.cancel();
        settings.removeListener(onSettings);
      },
    );
    return out.stream;
  }
}
