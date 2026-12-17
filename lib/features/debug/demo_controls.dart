import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../../data/simulated_truck_source.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_card.dart';
import '../../ui/app_chip.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_text.dart';
import '../../ui/controls.dart';
import '../../ui/list_row.dart';

/// Chooses the simulated scenario. There is no backend in v1, so this is how every state is reached.
class DemoControls extends ConsumerWidget {
  const DemoControls({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sim = ref.watch(simSettingsProvider);
    final set = ref.read(simSettingsProvider.notifier).set;
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppText(context.t('demo.scenario'), style: AppType.rowValue),
                AppText(context.t('demo.note'), style: AppType.caption, color: AppColors.muted),
                Wrap(
                  spacing: AppSpace.s8,
                  children: [
                    for (final s in SimScenario.values)
                      AppChip(
                        label: context.t('demo.scenario.${s.name}'),
                        selected: sim.scenario == s,
                        onTap: () => set(sim.copyWith(scenario: s, run: sim.run + 1)),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const RowDivider(),
          _Toggle('demo.stale', 'demo.stale.sub', 'offline', sim.stale, () => set(sim.copyWith(stale: !sim.stale))),
          const RowDivider(),
          _Toggle('demo.fast', 'demo.fast.sub', 'clock', sim.fast, () => set(sim.copyWith(fast: !sim.fast))),
          const RowDivider(),
          ListRow(
            title: context.t('demo.restart'),
            subtitle: context.t('demo.restart.sub'),
            leading: const IconTile('refresh', iconSize: 18),
            showChevron: false,
            onTap: () => set(sim.copyWith(run: sim.run + 1)),
          ),
          const RowDivider(),
          ListRow(
            title: context.t('demo.gallery'),
            subtitle: context.t('demo.gallery.sub'),
            leading: const IconTile('bug', iconSize: 18),
            onTap: () => context.push('/profile/gallery'),
          ),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  const _Toggle(this.titleKey, this.subKey, this.icon, this.value, this.onTap);
  final String titleKey, subKey, icon;
  final bool value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    toggled: value,
    child: ListRow(
      title: context.t(titleKey),
      subtitle: context.t(subKey),
      leading: IconTile(icon, iconSize: 18),
      showChevron: false,
      trailing: AppSwitch(value: value),
      onTap: onTap,
    ),
  );
}
