import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_card.dart';
import '../../ui/app_chip.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_scaffold.dart';
import '../../ui/app_text.dart';
import '../home/providers.dart';

/// Design-system and data check: type scale, colours, icons, buttons, wards and the live status.
class GalleryScreen extends ConsumerWidget {
  const GalleryScreen({super.key});

  static final _styles = {
    'brandTitle': AppType.brandTitle,
    'onboardingTitle': AppType.onboardingTitle,
    'pageTitle': AppType.pageTitle,
    'sheetTitle': AppType.sheetTitle,
    'sectionTitle': AppType.sectionTitle,
    'button': AppType.button,
    'rowTitle': AppType.rowTitle,
    'body': AppType.body,
    'rowValue': AppType.rowValue,
    'support': AppType.support,
    'caption': AppType.caption,
    'tag': AppType.tag,
    'micro': AppType.micro,
  };
  static List<Color> get _colors => [
    AppColors.surface,
    AppColors.raised,
    AppColors.ink,
    AppColors.muted,
    AppColors.faint,
    AppColors.line,
    AppColors.done,
    AppColors.good,
    AppColors.goodBg,
    AppColors.accentSoft,
    AppColors.accent,
    AppColors.accentLight,
    AppColors.heroStart,
    AppColors.hero,
    AppColors.heroEnd,
    AppColors.leaf,
    AppColors.danger,
    AppColors.missed,
    AppColors.truckPath,
    AppColors.pastelGreen,
    AppColors.pastelButter,
    AppColors.pastelSky,
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final wards = ref.watch(_wardsProvider).value ?? const [];
    final status = ref.watch(collectionStatusProvider).value;
    final setup = ref.watch(tripSetupProvider).value;
    return AppScaffold(
      title: context.t('demo.gallery'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.s16, 0, AppSpace.s16, AppSpace.s26),
        children: [
          for (final e in _styles.entries) AppText('${e.key} · Aa 0123', style: e.value, maxLines: 1),
          const SizedBox(height: AppSpace.s16),
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: [
              for (final c in _colors)
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.s16),
          Wrap(
            spacing: AppSpace.s12,
            runSpacing: AppSpace.s12,
            children: [for (final name in appIcons.keys) AppIcon(name, size: 24, label: name)],
          ),
          const SizedBox(height: AppSpace.s16),
          AppButton(label: 'Solid', onTap: () {}, icon: 'truck'),
          const SizedBox(height: AppSpace.s8),
          AppButton(label: 'Outline', onTap: () {}, variant: ButtonVariant.soft),
          const SizedBox(height: AppSpace.s8),
          Wrap(
            spacing: AppSpace.s8,
            children: [for (final t in Tone.values) StatusChip(label: t.name, tone: t)],
          ),
          const SizedBox(height: AppSpace.s16),
          AppCard(
            child: AppText(
              'state ${status?.state.name} · eta ${status?.etaMin} min · stale ${status?.stale}\n'
              'progress ${status?.progress.toStringAsFixed(2)} · road ${status?.currentRoadId}\n'
              'trip ${setup?.plan.trip.id} · ${setup?.plan.roads.length} roads · '
              '${setup?.plan.lengthM.round()} m',
              style: AppType.caption,
            ),
          ),
          const SizedBox(height: AppSpace.s8),
          for (final w in wards) AppText('${w.code} · ${w.name} · ${w.routeIds.length} routes', style: AppType.caption),
        ],
      ),
    );
  }
}

final _wardsProvider = FutureProvider((ref) => ref.watch(routesRepositoryProvider).wards());
