import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/providers.dart';
import '../../data/simulated_truck_source.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_chip.dart';
import '../../ui/app_text.dart';
import '../../ui/setting_row.dart';

/// The collection state: the phone's clock, or which scenario the simulated truck plays, and how. The rows of a
/// SettingsCard, in Developer tools and in the developer circle's sheet.
List<Widget> simControls(BuildContext context, WidgetRef ref) {
  final sim = ref.watch(simSettingsProvider);
  final setSim = ref.read(simSettingsProvider.notifier).set;
  return [
    Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.s10, AppSpace.s8, AppSpace.s10, AppSpace.s4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppText(context.t('demo.note'), style: AppType.caption, color: AppColors.muted),
          const SizedBox(height: AppSpace.s8),
          Wrap(
            spacing: AppSpace.s8,
            runSpacing: AppSpace.s8,
            children: [
              for (final s in SimScenario.values)
                AppChip(
                  label: context.t('demo.scenario.${s.name}'),
                  selected: sim.scenario == s,
                  onTap: () => setSim(sim.copyWith(scenario: s, run: sim.run + 1)),
                ),
            ],
          ),
        ],
      ),
    ),
    SettingRow(
      icon: 'offline',
      title: context.t('demo.stale'),
      subtitle: context.t('demo.stale.sub'),
      on: sim.stale,
      onTap: () => setSim(sim.copyWith(stale: !sim.stale)),
    ),
    SettingRow(
      icon: 'clock',
      title: context.t('demo.fast'),
      subtitle: context.t('demo.fast.sub'),
      on: sim.fast && !sim.byClock,
      enabled: !sim.byClock, // a scenario can be hurried and restarted; the clock cannot
      onTap: () => setSim(sim.copyWith(fast: !sim.fast)),
    ),
    SettingRow(
      icon: 'refresh',
      title: context.t('demo.restart'),
      subtitle: context.t('demo.restart.sub'),
      chevron: false,
      enabled: !sim.byClock,
      onTap: () => setSim(sim.copyWith(run: sim.run + 1)),
    ),
  ];
}
