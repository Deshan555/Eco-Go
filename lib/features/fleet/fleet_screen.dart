import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config/map_styles.dart';
import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_chip.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_text.dart';
import '../../ui/controls.dart';
import '../../ui/states.dart';
import '../home/providers.dart';
import 'fleet.dart';
import 'fleet_map.dart';

/// Every garbage truck on the road now, on one map that keeps up with them.
class FleetScreen extends ConsumerStatefulWidget {
  const FleetScreen({super.key});
  @override
  ConsumerState<FleetScreen> createState() => _FleetScreenState();
}

class _FleetScreenState extends ConsumerState<FleetScreen> {
  static const _tick = Duration(seconds: 1);

  final _points = ValueNotifier<List<FleetPoint>>(const []);
  Timer? _timer;
  String? _selected;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(_tick, (_) => _move());
  }

  @override
  void dispose() {
    _timer?.cancel();
    _points.dispose();
    super.dispose();
  }

  /// Works out where every truck is now. Only data changes: the map moves its points itself.
  void _move() {
    final fleet = ref.read(fleetProvider).value;
    if (fleet == null || !mounted) return;
    final now = ref.read(clockProvider)();
    final speed = ref.read(truckSpeedProvider) * ref.read(simSettingsProvider).speedFactor;
    final playing = !ref.read(simSettingsProvider).byClock;
    final fix = ref.read(truckTrackProvider).fix;
    final stale = ref.read(collectionStatusProvider).value?.stale ?? false;
    _points.value = [
      for (final t in fleet) fleetPointAt(t, now, speed, mineAt: fix, mineStale: stale, playing: playing),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final fleet = ref.watch(fleetProvider);
    final trucks = fleet.value;
    final look = map3d(ref.watch(settingsProvider.select((s) => s.mapStyle)));
    final top = MediaQuery.paddingOf(context).top;
    ref.listen(fleetProvider, (_, _) => _move());
    if (trucks != null && _points.value.length != trucks.length) _move();

    final points = _points.value;
    final live = points.where((p) => p.state == FleetState.live).length;
    final quiet = points.where((p) => p.state == FleetState.quiet).length;
    final picked = points.where((p) => p.truck.id == _selected).firstOrNull;

    return ColoredBox(
      color: AppColors.mapBackground,
      child: Stack(
        children: [
          if (trucks == null)
            Center(
              child: AppText(
                context.t(fleet.hasError ? 'fleet.error' : 'fleet.loading'),
                style: AppType.rowTitle,
                color: AppColors.onMap,
              ),
            )
          else
            Positioned.fill(
              child: RepaintBoundary(
                child: FleetMap(
                  key: ValueKey(look), // a new look is a new map, with the trucks added to its style
                  trucks: trucks,
                  points: _points,
                  look: look,
                  selected: _selected,
                  onSelect: (id) => setState(() => _selected = id),
                  topInset: top + AppSpace.s8 + AppSize.roundButton + AppSpace.s12,
                  bottomInset: 150,
                ),
              ),
            ),
          // The bar: back, the title, and how many trucks are out.
          Positioned(
            top: top + AppSpace.s8,
            left: AppSpace.page,
            right: AppSpace.page,
            child: Row(
              children: [
                CircleButton(
                  onTap: () => context.pop(),
                  color: AppColors.mapGlass,
                  shadow: AppShadows.onMap,
                  label: context.t('a11y.back'),
                  child: const AppIcon('back', color: AppColors.onMap),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    height: AppSize.roundButton,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16),
                    decoration: BoxDecoration(
                      color: AppColors.mapGlass,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      boxShadow: AppShadows.onMap,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Semantics(
                            header: true,
                            child: AppText(
                              context.t('fleet.title'),
                              style: AppType.rowTitle,
                              color: AppColors.onMap,
                              maxLines: 1,
                            ),
                          ),
                        ),
                        if (points.isNotEmpty)
                          AppText(
                            context.t(
                              live + quiet == 0
                                  ? 'fleet.sub.none'
                                  : quiet == 0
                                  ? 'fleet.sub.allLive'
                                  : 'fleet.sub',
                              {'live': live, 'quiet': quiet},
                            ),
                            style: AppType.caption,
                            color: const Color(0xFF6C6D70),
                            maxLines: 1,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: AppSpace.page,
            right: AppSpace.page,
            bottom: MediaQuery.paddingOf(context).bottom + AppSpace.s16,
            child: picked == null
                ? _Hint(loading: trucks == null)
                : _TruckCard(point: picked, onClose: () => setState(() => _selected = null)),
          ),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.loading});
  final bool loading;

  @override
  Widget build(BuildContext context) => loading
      ? const Skeleton(height: 64, radius: AppRadius.card)
      : Container(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s14),
          decoration: BoxDecoration(
            color: AppColors.mapGlass,
            borderRadius: BorderRadius.circular(AppRadius.card),
            boxShadow: AppShadows.onMap,
          ),
          child: Row(
            children: [
              const AppIcon('info', size: AppSize.iconDense, color: AppColors.onMap),
              const SizedBox(width: AppSpace.s10),
              Expanded(
                child: AppText(context.t('fleet.hint'), style: AppType.support, color: AppColors.onMap),
              ),
            ],
          ),
        );
}

/// The picked truck: which it is, where it is, how far along its trip, and whether it is live.
class _TruckCard extends StatelessWidget {
  const _TruckCard({required this.point, required this.onClose});
  final FleetPoint point;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final t = point.truck;
    final percent = (point.progress * 100).round(), live = point.state == FleetState.live;
    final start = formatPlanned(t.plan.startsOn(DateTime(2000)));
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s14, AppSpace.s8, AppSpace.s16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.card),
          boxShadow: AppShadows.onMap,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: AppSize.iconCircle,
                  height: AppSize.iconCircle,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: t.mine ? AppColors.deep : (live ? AppColors.leaf : const Color(0xFF8E9094)),
                    shape: BoxShape.circle,
                    border: t.mine ? Border.all(color: AppColors.accent, width: 3) : null,
                  ),
                  child: const AppIcon('truck', size: AppSize.iconDense, color: AppColors.onDeep),
                ),
                const SizedBox(width: AppSpace.s12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AppText(
                        t.mine ? '${t.trip.vehicle.name} · ${context.t('fleet.yours')}' : t.trip.vehicle.name,
                        style: AppType.rowTitle,
                        maxLines: 1,
                      ),
                      AppText(
                        '${t.wardName} · ${t.trip.vehicle.operator}',
                        style: AppType.support,
                        color: AppColors.muted,
                        maxLines: 1,
                      ),
                    ],
                  ),
                ),
                CircleButton(
                  onTap: onClose,
                  size: 36,
                  label: context.t('fleet.close'),
                  child: AppIcon('close', size: 18, color: AppColors.muted),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s12),
            Row(
              children: [
                StatusChip(label: context.t('fleet.${point.state.name}'), tone: live ? Tone.positive : Tone.neutral),
                const SizedBox(width: AppSpace.s10),
                Expanded(
                  child: AppText(context.t('fleet.on', {'road': point.road}), style: AppType.rowValue, maxLines: 1),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.s6),
            AppText(
              live
                  ? context.t('fleet.progress', {'percent': percent})
                  : context.t('fleet.${point.state.name}.body', {'time': start}),
              style: AppType.support,
              color: AppColors.muted,
            ),
            if (t.mine) ...[
              const SizedBox(height: AppSpace.s12),
              Padding(
                padding: const EdgeInsets.only(right: AppSpace.s8),
                child: AppButton(label: context.t('fleet.track'), icon: 'navigate', onTap: () => context.go('/track')),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
