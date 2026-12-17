import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/simulated_truck_source.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_card.dart';
import '../../ui/app_chip.dart';
import '../../ui/app_scaffold.dart';
import '../../ui/app_sheet.dart';
import '../../ui/app_text.dart';
import '../../ui/setting_row.dart';
import '../../ui/toast.dart';

/// Developer tools, from Profile in demo builds: every developer option on one page. The collection
/// state first (there is no backend in v1, so this is how every state is reached), then sample data,
/// then the tour and the design gallery.
class DeveloperScreen extends ConsumerWidget {
  const DeveloperScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Strings.instance;
    final config = ref.watch(configProvider);
    final profile = ref.watch(profileProvider);
    final reports = ref.watch(reportsProvider);
    final sim = ref.watch(simSettingsProvider);
    final setSim = ref.read(simSettingsProvider.notifier).set;
    final toast = ToastHost.of(context);

    void addSamples() {
      final store = ref.read(reportsProvider.notifier), now = ref.read(clockProvider)();
      final prefix = config.demo['refPrefix'] as String;
      final first = int.parse(store.nextRef().substring(prefix.length));
      const places = ['Ferguson Rd', 'Aluthmawatha Rd', 'St. Mary\'s Ln', 'Church Rd', 'Madampitiya Rd'];
      store.addAll([
        for (var i = 0; i < places.length; i++)
          Report(
            ref: '$prefix${first + places.length - 1 - i}',
            topicId: config.topics[i % config.topics.length].id,
            place: places[i],
            createdAt: now.subtract(Duration(days: i, hours: i * 3)),
            status: i % config.reportSteps.length,
          ),
      ]);
      toast.show(t.t('profile.dev.added'));
    }

    // Sample citizens from demo.json: each one a different person, ward and road.
    Future<void> pickSampleProfile() async {
      final samples = [
        for (final j in (config.demo['sampleProfiles'] as List? ?? const []))
          Profile.fromJson(j as Map<String, dynamic>),
      ];
      // Road and ward names for each line; the route index is already loaded, so this is instant.
      final repo = ref.read(routesRepositoryProvider);
      final wards = {for (final w in await repo.wards()) w.code: w.name};
      final roads = {for (final p in samples) p.roadId: (await repo.route(p.roadId))?.name ?? ''};
      if (!context.mounted) return;
      final picked = await showAppSheet<Profile>(
        context,
        title: t.t('profile.dev.profiles'),
        builder: (context) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final p in samples)
              SheetRow(
                title: p.name,
                subtitle: '${p.houseNo} ${roads[p.roadId]} · ${wards[p.wardCode] ?? p.wardCode}',
                icon: 'user',
                selected: p.name == profile.name && p.roadId == profile.roadId,
                onTap: () => Navigator.of(context).pop(p),
              ),
          ],
        ),
      );
      if (picked == null) return;
      ref.read(profileProvider.notifier).load(picked);
      toast.show(t.t('profile.dev.profiles.done', {'name': picked.name}));
    }

    Future<void> deleteReports() async {
      final ok = await showConfirm(
        context,
        title: t.t('profile.dev.delete.ask', {'n': reports.length}),
        body: t.t('profile.dev.delete.body'),
        confirm: t.t('action.delete'),
        cancel: t.t('action.cancel'),
      );
      if (ok) ref.read(reportsProvider.notifier).clear();
    }

    List<Widget> section(String titleKey, List<Widget> rows) => [
      const SizedBox(height: AppSpace.sectionTop),
      SectionLabel(context.t(titleKey)),
      const SizedBox(height: AppSpace.sectionBottom),
      SettingsCard(children: rows),
    ];

    return AppScaffold(
      title: context.t('dev.title'),
      subtitle: context.t('dev.sub'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, AppSpace.s24),
        children: [
          // The collection state: which scenario the simulated truck plays, and how.
          ...section('demo.scenario', [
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
              on: sim.fast,
              onTap: () => setSim(sim.copyWith(fast: !sim.fast)),
            ),
            SettingRow(
              icon: 'refresh',
              title: context.t('demo.restart'),
              subtitle: context.t('demo.restart.sub'),
              chevron: false,
              onTap: () => setSim(sim.copyWith(run: sim.run + 1)),
            ),
          ]),
          ...section('dev.data', [
            SettingRow(
              icon: 'database',
              title: context.t('profile.dev.add'),
              subtitle: context.t('profile.dev.add.sub'),
              chevron: false,
              onTap: addSamples,
            ),
            SettingRow(
              icon: 'users',
              title: context.t('profile.dev.profiles'),
              subtitle: context.t('profile.dev.profiles.sub'),
              onTap: pickSampleProfile,
            ),
            SettingRow(
              icon: 'trash',
              title: context.t('profile.dev.delete'),
              subtitle: context.t('profile.dev.delete.sub', {'n': reports.length}),
              enabled: reports.isNotEmpty,
              chevron: false,
              onTap: deleteReports,
            ),
          ]),
          ...section('dev.screens', [
            SettingRow(
              icon: 'play',
              title: context.t('profile.dev.tour'),
              subtitle: context.t('profile.dev.tour.sub'),
              onTap: () => context.push('/onboarding'),
            ),
            SettingRow(
              icon: 'bug',
              title: context.t('demo.gallery'),
              subtitle: context.t('demo.gallery.sub'),
              onTap: () => context.push('/profile/gallery'),
            ),
          ]),
        ],
      ),
    );
  }
}
