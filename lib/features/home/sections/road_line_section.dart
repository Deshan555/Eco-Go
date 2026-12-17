import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../theme/tokens.dart';
import '../../../ui/app_card.dart';
import '../../../widgets/road_line.dart';
import '../providers.dart';
import '../status.dart';
import '../road_line_model.dart';

/// All roads of the trip with times, rebuilt on each truck fix.
final roadLineProvider = Provider<List<RoadLineItem>>((ref) {
  final setup = ref.watch(tripSetupProvider).value;
  if (setup == null) return const [];
  final speed = ref.watch(truckSpeedProvider) * ref.watch(simSettingsProvider.select((s) => s.speedFactor));
  return buildRoadLine(setup: setup, fix: ref.watch(truckTrackProvider.select((t) => t.fix)), speedMps: speed);
});

/// The short road line on Home: where the truck is and how far your road is.
class RoadLineSection extends ConsumerWidget {
  const RoadLineSection({super.key, required this.before, required this.after});
  final int before, after;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roads = shortRoadLine(ref.watch(roadLineProvider), before: before, after: after);
    if (roads.isEmpty) return const SizedBox.shrink();
    // Estimates are shown only while the truck is live and on time; otherwise the line reads "planned".
    final live = ref.watch(
      collectionStatusProvider.select((s) => (s.value?.live ?? false) && s.value?.state != CollectionState.delayed),
    );
    final eta = ref.watch(collectionStatusProvider.select((s) => s.value?.etaMin));
    return AppCard(
      padding: const EdgeInsets.all(AppSpace.s8),
      child: RoadLine(roads: roads, live: live, etaMin: eta),
    );
  }
}
