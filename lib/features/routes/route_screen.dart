import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config/map_styles.dart';
import '../../config/ward_colors.dart';
import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_chip.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_scaffold.dart';
import '../../ui/app_text.dart';
import '../../ui/setting_row.dart';
import '../../ui/states.dart';
import '../../ui/toast.dart';
import '../track/map_preview.dart';
import 'providers.dart';
import 'wards_screen.dart' show shiftLine;

/// One road: its route on a map to move and zoom, what is known about it, and a button to make
/// it the user's collection road.
class RouteScreen extends ConsumerWidget {
  const RouteScreen({super.key, required this.wardCode, required this.routeId});
  final String wardCode, routeId;

  static const _mapHeight = 300.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final detail = ref.watch(routeDetailProvider((wardCode, routeId)));
    final d = detail.value;
    final myRoad = ref.watch(profileProvider.select((p) => p.roadId));
    final tiles = mapTiles(ref.watch(settingsProvider.select((s) => s.mapStyle)));
    final cache = ref.watch(mapCacheSettingsProvider);
    // Without app storage (widget tests) the map package cannot open its tile cache: plain background.
    final tileUrl = cache.directory == null && !kIsWeb ? '' : tiles.url;

    if (d == null) {
      return AppScaffold(
        title: context.t('routes.title'),
        body: detail.isLoading
            ? const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpace.page),
                child: Column(
                  children: [
                    Skeleton(height: _mapHeight),
                    SizedBox(height: AppSpace.cardGap),
                    Skeleton(height: 180),
                  ],
                ),
              )
            : Padding(
                padding: const EdgeInsets.all(AppSpace.page),
                child: AppText(context.t('routes.missing'), style: AppType.body, color: AppColors.muted),
              ),
      );
    }

    final r = d.route, geo = d.geometry;
    final mine = r.id == myRoad;
    return AppScaffold(
      title: r.name,
      subtitle: '${d.ward.name} · ${r.id}',
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s4, AppSpace.page, AppSpace.s24),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.card),
            child: SizedBox(
              height: _mapHeight,
              child: geo == null || geo.path.length < 2
                  ? ColoredBox(
                      color: AppColors.mapBackground,
                      child: Center(
                        child: Padding(
                          padding: const EdgeInsets.all(AppSpace.page),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              AppIcon('map', color: AppColors.muted),
                              const SizedBox(height: AppSpace.s8),
                              AppText(
                                context.t('routes.noMap'),
                                style: AppType.support,
                                color: AppColors.muted,
                                align: TextAlign.center,
                              ),
                            ],
                          ),
                        ),
                      ),
                    )
                  : Semantics(
                      label: context.t('routes.mapLabel', {'road': r.name}),
                      child: RoutePreview(
                        path: geo.path,
                        stops: [for (final s in geo.stops) s.position],
                        tileUrl: tileUrl,
                        cache: cache,
                        color: wardColor(wardCode),
                      ),
                    ),
            ),
          ),
          if (geo != null && geo.path.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: AppSpace.s6),
              child: AppText(tiles.credit, style: AppType.micro, color: AppColors.muted, align: TextAlign.right),
            ),
          const SizedBox(height: AppSpace.s16),
          if (mine) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: StatusChip(label: context.t('routes.isYours'), tone: Tone.accent),
            ),
            const SizedBox(height: AppSpace.s12),
          ],
          SettingsCard(
            children: [
              SettingRow(
                icon: 'clock',
                title: context.t('routes.detail.shift'),
                value: r.surveyed ? shiftLine(context, r) : '—',
                chevron: false,
              ),
              SettingRow(
                icon: 'pin',
                title: context.t('routes.detail.stops'),
                value: r.surveyed ? '${geo?.stops.length ?? r.stopCount}' : '—',
                chevron: false,
              ),
              SettingRow(
                icon: 'route',
                title: context.t('routes.detail.length'),
                value: r.surveyed ? formatDistance(r.distanceM.toDouble()) : '—',
                chevron: false,
              ),
              SettingRow(
                icon: 'map',
                title: context.t(d.wardNames.length == 1 ? 'routes.detail.ward' : 'routes.detail.wards'),
                subtitle: d.wardNames.join(', '),
                chevron: false,
              ),
            ],
          ),
          if (!r.surveyed) ...[
            const SizedBox(height: AppSpace.s12),
            AppText(context.t('routes.notSurveyed.body'), style: AppType.support, color: AppColors.muted),
          ],
          if (!mine) ...[
            const SizedBox(height: AppSpace.s20),
            AppButton(
              label: context.t('routes.use'),
              icon: 'pin',
              onTap: () {
                ref.read(profileProvider.notifier).setAddress(wardCode: d.ward.code, roadId: r.id);
                ToastHost.of(context).show(context.t('address.changed', {'road': r.name}));
                context.pop();
              },
            ),
          ],
        ],
      ),
    );
  }
}
