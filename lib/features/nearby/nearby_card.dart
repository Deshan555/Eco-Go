import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../config/categories.dart';
import '../../data/models.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_card.dart';
import '../../ui/app_chip.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_text.dart';
import '../../ui/controls.dart';
import '../../ui/motion.dart';
import '../../ui/states.dart';
import '../../ui/toast.dart';
import '../home/providers.dart';
import 'providers.dart';

/// "Nearest to you": the ward and collection route closest to the phone, how far it is,
/// when it is next collected, and a way to make it the service address.
class NearbyCard extends ConsumerWidget {
  const NearbyCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nearby = ref.watch(nearbyProvider);
    final roadId = ref.watch(profileProvider.select((p) => p.roadId));
    final today = ref.watch(todayProvider);
    void locate() => ref.read(nearbyProvider.notifier).locate();

    final Widget body = switch (nearby.phase) {
      NearbyPhase.locating when nearby.routes.isEmpty => Column(
        key: const ValueKey('loading'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppText(context.t('nearby.locating'), style: AppType.support, color: AppColors.muted),
          const SizedBox(height: AppSpace.s12),
          const Skeleton(height: 88, radius: AppRadius.row),
        ],
      ),
      NearbyPhase.found || NearbyPhase.outside || NearbyPhase.locating => _Found(
        key: const ValueKey('found'),
        nearby: nearby,
        today: today,
        currentRoadId: roadId,
        onRefresh: locate,
        onUse: (n) {
          ref.read(profileProvider.notifier).setAddress(wardCode: n.ward.code, roadId: n.route.id);
          ToastHost.of(context).show(context.t('address.changed', {'road': n.route.name}));
        },
      ),
      _ => _Prompt(
        key: ValueKey(nearby.phase),
        body: context.t(switch (nearby.phase) {
          NearbyPhase.denied => 'nearby.denied',
          NearbyPhase.off => 'nearby.off',
          NearbyPhase.failed => 'nearby.failed',
          _ => 'nearby.prompt',
        }),
        action: context.t(nearby.phase == NearbyPhase.idle ? 'nearby.use' : 'state.retry'),
        onTap: locate,
      ),
    };
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const IconTile('locate'),
              const SizedBox(width: AppSpace.s12),
              Expanded(
                child: Semantics(header: true, child: AppText(context.t('nearby.title'), style: AppType.rowTitle)),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.s12),
          Semantics(liveRegion: true, child: FluidSwitcher(child: body)),
        ],
      ),
    );
  }
}

class _Prompt extends StatelessWidget {
  const _Prompt({super.key, required this.body, required this.action, required this.onTap});
  final String body, action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      AppText(body, style: AppType.support, color: AppColors.muted),
      const SizedBox(height: AppSpace.s12),
      AppButton(label: action, icon: 'locate', variant: ButtonVariant.soft, height: AppSize.segHeight, onTap: onTap),
    ],
  );
}

class _Found extends StatelessWidget {
  const _Found({
    super.key,
    required this.nearby,
    required this.today,
    required this.currentRoadId,
    required this.onUse,
    required this.onRefresh,
  });
  final Nearby nearby;
  final DateTime today;
  final String currentRoadId;
  final ValueChanged<NearestRoute> onUse;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final n = nearby.nearest!, next = nearby.next;
    final outside = nearby.phase == NearbyPhase.outside;
    final yours = n.route.id == currentRoadId;
    final nextLine = next == null
        ? context.t('nearby.next.none')
        : context.t('nearby.next', {
            'day': sameDay(next.date, today) ? context.t('schedule.today') : formatDayShort(next.date),
            'category': context.t(categories[next.category]!.labelKey),
            'window': formatWindow(next.window.start, next.window.end),
          });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(AppSpace.s14),
          decoration: BoxDecoration(
            color: outside ? AppColors.chip : AppColors.accentSoft,
            borderRadius: BorderRadius.circular(AppRadius.row),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: AppText(n.route.name, style: AppType.rowTitleLive, maxLines: 2)),
                  const SizedBox(width: AppSpace.s8),
                  StatusChip(label: formatDistance(n.distanceM), tone: Tone.onHero),
                ],
              ),
              const SizedBox(height: AppSpace.s2),
              AppText(context.t('nearby.ward', {'ward': n.ward.name}), style: AppType.support, color: AppColors.muted),
              const SizedBox(height: AppSpace.s8),
              AppText(outside ? context.t('nearby.outside') : nextLine, style: AppType.support),
            ],
          ),
        ),
        if (nearby.routes.length > 1) ...[
          const SizedBox(height: AppSpace.s10),
          AppText(
            context.t('nearby.also', {
              'roads': [for (final r in nearby.routes.skip(1)) '${r.route.name} · ${formatDistance(r.distanceM)}']
                  .join(', '),
            }),
            style: AppType.caption,
            color: AppColors.muted,
          ),
        ],
        const SizedBox(height: AppSpace.s12),
        Row(
          children: [
            Expanded(
              child: yours
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: StatusChip(
                        label: context.t('nearby.yours'),
                        tone: Tone.positive,
                        leading: const AppIcon('check', size: 12),
                      ),
                    )
                  : AppButton(
                      label: context.t('nearby.set'),
                      variant: ButtonVariant.soft,
                      height: AppSize.segHeight,
                      onTap: outside ? null : () => onUse(n),
                    ),
            ),
            const SizedBox(width: AppSpace.s10),
            CircleButton(
              label: context.t('nearby.refresh'),
              color: AppColors.chip,
              onTap: nearby.phase == NearbyPhase.locating ? null : onRefresh,
              child: const AppIcon('refresh'),
            ),
          ],
        ),
      ],
    );
  }
}
