import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/categories.dart';
import '../../data/providers.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_text.dart';
import '../../ui/pressable.dart';
import '../../ui/states.dart';
import '../home/providers.dart';
import '../home/status.dart';
import '../../ui/progress_bar.dart';
import 'markers.dart';
import 'trip_sheet.dart' show tripBarLabel, tripDelayShare, tripStepsReached;

/// The trip at a glance, floating over the map: where the truck is now and the citizen's address,
/// when it arrives, the trip's steps, and which truck it is. Tapping it
/// opens the trip sheet.
class TripCard extends ConsumerWidget {
  const TripCard({super.key, required this.moving, required this.onOpen});
  final ValueListenable<bool> moving; // the truck is driving now, not standing still
  final VoidCallback onOpen;

  /// A road's name as written on the map: an area in the survey ("Aluthmawatha (area)") by its name alone.
  static String _road(String name) => name.replaceFirst(RegExp(r'\s*\(area\)$'), '');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(collectionStatusProvider).value;
    final setup = ref.watch(tripSetupProvider).value;
    final address = ref.watch(addressLineProvider);
    final ward = ref.watch(userWardProvider).value?.name ?? '';

    final card = BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.card),
      boxShadow: AppShadows.onMap,
    );
    if (status == null || setup == null) {
      return Container(
        height: 196,
        decoration: card,
        child: const Skeleton(height: 196, radius: AppRadius.card),
      );
    }

    final roads = setup.plan.roads;
    final current = roads.where((r) => r.route.id == status.currentRoadId).firstOrNull;
    final yours = setup.tracked ? _road(roads[setup.userIndex].route.name) : address;
    final reached = tripStepsReached(status, setup);
    final done = status.state == CollectionState.completed;
    final onWay = status.state == CollectionState.approaching && !status.stale && status.etaAt != null;
    final vehicle = setup.plan.trip.vehicle;
    final cat = status.category == null ? null : categories[status.category]!;

    final planned = status.delay ?? status.window;
    // At the bottom left: when it arrives, when it came, or the planned window.
    final (String whenLabel, String whenValue) = onWay
        ? (context.t('track.card.eta'), formatTime(status.etaAt!))
        : done && status.passedAt != null
        ? (context.t('track.card.done'), formatTime(status.passedAt!))
        : status.state == CollectionState.cancelled
        ? (context.t('home.over.none'), context.t('home.chip.cancelled'))
        : (context.t('track.card.planned'), formatWindow(planned.start, planned.end));

    return Pressable(
      onTap: onOpen,
      semanticLabel: context.t('track.card.open'),
      child: Container(
        padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s14, AppSpace.s16, AppSpace.s12),
        decoration: card,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Where the truck is now, and the citizen's address.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _End(
                    label: context.t('track.card.from'),
                    value: current == null ? context.t('track.card.depot') : _road(current.route.name),
                    sub: ward,
                  ),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: _End(label: context.t('track.yourRoad'), value: yours, sub: address, end: true),
                ),
              ],
            ),
            // How far it is on its way, as on the sheet.
            if (reached != null) ...[
              const SizedBox(height: AppSpace.s16),
              TripBar(
                value: status.progress,
                step: reached,
                delay: tripDelayShare(status),
                label: tripBarLabel(context, status, reached),
                onSurface: true,
              ),
            ],
            const SizedBox(height: AppSpace.s12),
            // When it arrives, and which truck it is.
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(whenLabel, style: AppType.caption, color: AppColors.muted),
                      AppText(whenValue, style: AppType.sectionTitle, maxLines: 1, tabular: true),
                      AppText(
                        [
                          cat == null
                              ? context.t('track.title.none')
                              : context.t('track.title', {'category': context.t(cat.labelKey)}),
                          vehicle.operator,
                        ].where((s) => s.isNotEmpty).join(' · '),
                        style: AppType.caption,
                        color: AppColors.muted,
                        maxLines: 1,
                      ),
                    ],
                  ),
                ),
                ExcludeSemantics(
                  child: ValueListenableBuilder(
                    valueListenable: moving,
                    builder: (context, moving, _) => TruckPicture(size: 72, grey: status.stale, moving: moving),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One end of the trip: a small label, the road in large type, and a line under it.
class _End extends StatelessWidget {
  const _End({required this.label, required this.value, required this.sub, this.end = false});
  final String label, value, sub;
  final bool end;

  @override
  Widget build(BuildContext context) {
    final align = end ? TextAlign.right : TextAlign.left;
    return Column(
      crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        AppText(label, style: AppType.caption, color: AppColors.muted, align: align),
        AppText(value, style: AppType.rowTitle, maxLines: 1, align: align),
        if (sub.isNotEmpty) AppText(sub, style: AppType.caption, color: AppColors.muted, maxLines: 1, align: align),
      ],
    );
  }
}
