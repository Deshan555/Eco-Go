import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../config/categories.dart';
import '../../../config/map_styles.dart';
import '../../../data/models.dart';
import '../../../data/providers.dart';
import '../../../data/stores/stores.dart';
import '../../../i18n/strings.dart';
import '../../../lib_util/format.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../ui/app_icon.dart';
import '../../../ui/app_text.dart';
import '../../../ui/controls.dart';
import '../../../ui/pressable.dart';
import '../../../widgets/eta_countdown.dart';
import '../../schedule/providers.dart';
import '../../track/map_preview.dart';
import '../providers.dart';
import '../status.dart';

/// The map card: a still map around the citizen's address with the address on a pill, and the next
/// collections as small cards over it. The map opens Track.
class MapCardSection extends ConsumerWidget {
  const MapCardSection({super.key});

  static const _mapHeight = 224.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final address = ref.watch(addressLineProvider);
    final setup = ref.watch(tripSetupProvider).value;
    final plan = setup?.plan;
    final home = setup != null && setup.tracked
        ? plan!.positionAt((setup.userStartM! + setup.userEndM!) / 2)
        : plan?.path.firstOrNull;
    final tiles = mapTiles(ref.watch(settingsProvider.select((s) => s.mapStyle)));
    final cache = ref.watch(mapCacheSettingsProvider);
    // Without app storage (widget tests) the map package cannot open its tile cache: show the plain background.
    final tileUrl = cache.directory == null && !kIsWeb ? '' : tiles.url;
    final upcoming = ref.watch(upcomingCollectionsProvider).value ?? const <DayPlan>[];
    final status = ref.watch(collectionStatusProvider).value;
    final today = ref.watch(todayProvider);
    final live = status != null && status.state == CollectionState.approaching && status.tracked && !status.stale;

    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.card),
      child: ColoredBox(
        color: AppColors.mapBackground,
        child: Stack(
          children: [
            if (home != null)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: _mapHeight,
                child: Pressable(
                  onTap: () => context.go('/track'),
                  semanticLabel: context.t('home.map.open'),
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: MapPreview(point: home, tileUrl: tileUrl, cache: cache, zoom: 15.5, pin: const _HomeDot()),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(AppSpace.s10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            boxShadow: AppShadows.marker,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const AppIcon('pin', size: 16),
                              const SizedBox(width: AppSpace.s6),
                              Flexible(
                                child: AppText(
                                  address.isEmpty ? context.t('home.map.noAddress') : address,
                                  style: AppType.rowValue,
                                  maxLines: 1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Spacer(),
                      CircleButton(
                        onTap: () => context.go('/track'),
                        label: context.t('home.map.open'),
                        size: 40,
                        shadow: AppShadows.marker,
                        child: const AppIcon('truck', size: 18),
                      ),
                    ],
                  ),
                  // The gap where the map and the address dot show through.
                  IgnorePointer(child: SizedBox(height: home == null ? AppSpace.s12 : 78)),
                  if (upcoming.isNotEmpty)
                    IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (i, day) in upcoming.indexed) ...[
                            if (i > 0) const SizedBox(width: AppSpace.s8),
                            Expanded(
                              child: _CollectionCard(
                                day: day,
                                today: today,
                                live: live && sameDay(day.date, today),
                                etaAt: status?.etaAt,
                                plate: sameDay(day.date, today) ? plan?.trip.vehicle.plate : null,
                                onTap: () {
                                  if (live && sameDay(day.date, today)) return context.go('/track');
                                  ref.read(selectedDayProvider.notifier).select(day.date);
                                  context.go('/schedule');
                                },
                              ),
                            ),
                          ],
                          // Fewer than three: keep the cards the same width.
                          for (var i = upcoming.length; i < upcomingCount; i++) ...[
                            const SizedBox(width: AppSpace.s8),
                            const Spacer(),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeDot extends StatelessWidget {
  const _HomeDot();
  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        color: AppColors.good,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.raised, width: 3),
        boxShadow: AppShadows.pin,
      ),
    ),
  );
}

/// One coming collection: its category, when, and the planned window (or the truck, when it is on its way).
class _CollectionCard extends StatelessWidget {
  const _CollectionCard({
    required this.day,
    required this.today,
    required this.live,
    required this.etaAt,
    required this.plate,
    required this.onTap,
  });
  final DayPlan day;
  final DateTime today;
  final bool live;
  final DateTime? etaAt;
  final String? plate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cat = categories[day.category]!;
    final isToday = sameDay(day.date, today);
    final when = isToday ? context.t('schedule.today') : formatWeekday(day.date);
    final detail = isToday ? formatWindow(day.window.start, day.window.end) : formatDate(day.date);
    final foot = isToday && (plate ?? '').isNotEmpty ? plate! : formatWindow(day.window.start, day.window.end);
    return Pressable(
      onTap: onTap,
      semanticLabel: '${context.t(cat.labelKey)}, $when, $detail',
      child: Container(
        padding: const EdgeInsets.all(AppSpace.s10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.row),
          boxShadow: AppShadows.marker,
        ),
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
                        decoration: BoxDecoration(color: cat.bg, borderRadius: BorderRadius.circular(AppSpace.s6)),
                        child: AppText(context.t(cat.labelKey), style: AppType.micro, color: cat.fg, maxLines: 1),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpace.s4),
                  if (live) ...[
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(color: AppColors.good, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: AppSpace.s4),
                    AppText(context.t('home.map.live'), style: AppType.micro),
                  ] else
                    AppIcon('clock', size: 13, color: AppColors.muted),
                ],
              ),
              const SizedBox(height: AppSpace.s6),
              if (live && etaAt != null)
                // The truck is on its way: count down to it.
                EtaCountdown(
                  until: etaAt!,
                  builder: (context, min, sec) => AppText(
                    context.t('home.hero.countdown.short', {'min': min, 'sec': sec.toString().padLeft(2, '0')}),
                    style: AppType.sectionTitle,
                    maxLines: 1,
                    tabular: true,
                  ),
                )
              else
                AppText(when, style: AppType.sectionTitle, maxLines: 1),
              AppText(detail, style: AppType.caption, color: AppColors.muted, maxLines: 1),
              const SizedBox(height: AppSpace.s6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppSpace.s6),
                  border: Border.all(color: AppColors.line),
                ),
                child: AppText(foot, style: AppType.micro, color: AppColors.muted, maxLines: 1),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
