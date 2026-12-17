import '../../data/providers.dart';
import '../../data/truck_source.dart';

enum RoadPhase { passed, now, ahead }

class RoadLineItem {
  const RoadLineItem({required this.name, required this.phase, required this.yours, this.at});
  final String name;
  final RoadPhase phase;
  final bool yours;
  final DateTime? at; // passed: when; ahead: estimate; now: time of the last fix
}

/// Pure: turns a trip and the last fix into the "Roads on this trip" rows.
/// Without a fix every road is ahead and has no time.
List<RoadLineItem> buildRoadLine({required TripSetup setup, required TruckFix? fix, required double speedMps}) {
  final plan = setup.plan;
  final at = fix == null ? null : fix.progress * plan.lengthM;
  final current = at == null ? -1 : plan.roadIndexAt(at);
  Duration travel(double metres) => Duration(seconds: speedMps <= 0 ? 0 : (metres / speedMps).round());
  return [
    for (var i = 0; i < plan.roads.length; i++)
      RoadLineItem(
        name: plan.roads[i].route.name,
        yours: i == setup.userIndex,
        phase: at == null || i > current
            ? RoadPhase.ahead
            : i == current
            ? RoadPhase.now
            : RoadPhase.passed,
        at: fix == null
            ? null
            : i < current
            ? fix.at.subtract(travel(at! - plan.roads[i].endM))
            : i == current
            ? fix.at
            : fix.at.add(travel(plan.roads[i].startM - at!)),
      ),
  ];
}

/// The short version for Home: [before] roads before the truck, the truck's road, and what follows
/// up to [after] roads past the user's road.
List<RoadLineItem> shortRoadLine(List<RoadLineItem> all, {int before = 1, int after = 2}) {
  if (all.isEmpty) return all;
  final now = all.indexWhere((r) => r.phase == RoadPhase.now);
  final yours = all.indexWhere((r) => r.yours);
  final from = ((now < 0 ? 0 : now) - before).clamp(0, all.length - 1);
  final to = ((yours < 0 ? (now < 0 ? 0 : now) : yours) + after).clamp(from, all.length - 1);
  return all.sublist(from, to + 1);
}
