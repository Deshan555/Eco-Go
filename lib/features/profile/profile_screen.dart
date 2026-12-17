import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../auth/auth_widgets.dart';

import '../../config/app_config.dart';
import '../../data/app_settings.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_card.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_scaffold.dart';
import '../../ui/app_sheet.dart';
import '../../ui/app_text.dart';
import '../../ui/controls.dart';
import '../../ui/motion.dart';
import '../../ui/pressable.dart';
import '../../ui/setting_row.dart';
import '../../ui/toast.dart';
import '../../widgets/avatar.dart';
import '../debug/demo_controls.dart';
import '../home/providers.dart';
import '../home/sections/places_section.dart';
import '../track/map_preview.dart';
import '../track/route_map.dart';
import 'picture_sheet.dart';

/// Names of the choices shown as a row's value and in its sheet.
Map<Appearance, String> appearanceNames(Strings t) => {
  Appearance.system: t.t('profile.appearance.system'),
  Appearance.light: t.t('profile.appearance.light'),
  Appearance.dark: t.t('profile.appearance.dark'),
};
Map<ColourStyle, String> colourNames(Strings t) => {
  ColourStyle.mono: t.t('profile.colour.mono'),
  ColourStyle.pastel: t.t('profile.colour.pastel'),
};
Map<MapStyle, String> mapStyleNames(Strings t) => {
  MapStyle.standard: t.t('profile.map.standard'),
  MapStyle.light: t.t('profile.map.light'),
  MapStyle.dark: t.t('profile.map.dark'),
  MapStyle.streets: t.t('profile.map.streets'),
  MapStyle.outdoors: t.t('profile.map.outdoors'),
  MapStyle.satellite: t.t('profile.map.satellite'),
};

/// The language sheet: Sinhala, Tamil, English, with a check on the current one.
Future<void> pickLanguage(BuildContext context, WidgetRef ref) async {
  final config = ref.read(configProvider), toast = ToastHost.of(context);
  final code = await showOptionSheet<String>(
    context,
    title: context.t('profile.row.language'),
    options: {for (final l in config.languages) l.code: l.label},
    current: ref.read(profileProvider).locale,
  );
  if (code == null) return;
  // The new language's strings first, so the whole app (and this message) changes at once.
  await Strings.load(code);
  ref.read(profileProvider.notifier).setLocale(code);
  final lang = config.languages.firstWhere((l) => l.code == code);
  toast.show(Strings.instance.t('profile.language.toast', {'name': Strings.instance.t(lang.nameKey)}));
}

/// Profile, the last tab: the picture and name, then every setting on one page in titled cards.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Strings.instance;
    final profile = ref.watch(profileProvider);
    final config = ref.watch(configProvider);
    final settings = ref.watch(settingsProvider);
    final reports = ref.watch(reportsProvider);
    final reminders = ref.watch(remindersProvider);
    final address = ref.watch(addressLineProvider);
    final open = reports.where((r) => r.status < config.reportSteps.length - 1).length;
    final toast = ToastHost.of(context);
    final language = config.languages.where((l) => l.code == profile.locale).firstOrNull;
    void set(AppSettings s) => ref.read(settingsProvider.notifier).set(s);

    Future<void> clearMap() async {
      await MapTileCache.clear(ref.read(mapCacheSettingsProvider));
      await Map3dCache.clear();
      ref.invalidate(mapCacheBytesProvider);
      toast.show(t.t('profile.row.map.cleared'));
    }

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
      title: context.t('profile.title'),
      subtitle: context.t('profile.sub'),
      // Edit profile: a round button in the header's top-right corner, where Home has its bell. The
      // avatar is changed by tapping the picture (the camera badge).
      action: CircleButton(
        onTap: () => context.push('/profile/details'),
        label: context.t('profile.edit'),
        child: const AppIcon('pencil'),
      ),
      // The skyline behind the title, as on Schedule. The picture, name and the ways to edit them stay at
      // the top; the settings scroll under them.
      skyline: true,
      below: Reveal(
        child: Row(
          children: [
            Pressable(
              onTap: () => showPictureSheet(context),
              semanticLabel: context.t('a11y.picture'),
              child: Stack(
                children: [
                  // A new picture cross-fades in and grows into place.
                  AnimatedSwitcher(
                    duration: MediaQuery.disableAnimationsOf(context) ? AppMotion.reduced : AppMotion.screen,
                    switchInCurve: AppMotion.curve,
                    switchOutCurve: AppMotion.curve,
                    transitionBuilder: (child, a) => FadeTransition(
                      opacity: a,
                      child: ScaleTransition(scale: Tween(begin: 0.85, end: 1.0).animate(a), child: child),
                    ),
                    child: ProfilePicture(key: ValueKey(profile.picture), picture: profile.picture, size: 88),
                  ),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.ink,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.bg, width: 3),
                      ),
                      child: AppIcon('camera', size: 15, color: AppColors.onInk),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.s16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppText(profile.name.isEmpty ? '–' : profile.name, style: AppType.sheetTitle, maxLines: 2),
                  AppText(profile.phone, style: AppType.rowValue, color: AppColors.muted, maxLines: 1),
                ],
              ),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, AppSpace.navClearance),
        children: staggered([
          ...section('profile.account', [
            SettingRow(
              icon: 'user',
              title: context.t('profile.row.details'),
              subtitle: context.t('profile.row.details.sub'),
              onTap: () => context.push('/profile/details'),
            ),
            SettingRow(
              icon: 'flag',
              title: context.t('profile.row.reports'),
              subtitle: context.t('profile.row.reports.sub', {'count': reports.length, 'open': open}),
              onTap: () => context.go('/report'),
            ),
          ]),
          // My places as a standard section: the collection addresses, the one in use (green dot) first, and
          // the way to add another. The place in use is the address the app uses everywhere.
          const SizedBox(height: AppSpace.sectionTop),
          const PlacesSection(asList: true),
          ...section('profile.collection', [
            SettingRow(
              icon: 'bell',
              title: context.t('alertset.near'),
              subtitle: context.t(address.isEmpty ? 'alertset.near.needs' : 'alertset.near.sub'),
              on: address.isNotEmpty && reminders.isOn('near'),
              enabled: address.isNotEmpty,
              onTap: () => ref.read(remindersProvider.notifier).save(reminders.toggle('near')),
            ),
            SettingRow(
              icon: 'route',
              title: context.t('profile.row.routes'),
              subtitle: context.t('profile.row.routes.sub'),
              onTap: () => context.push('/profile/routes'),
            ),
            SettingRow(
              icon: 'truck',
              title: context.t('profile.row.fleet'),
              subtitle: context.t('profile.row.fleet.sub'),
              onTap: () => context.push('/fleet'),
            ),
            SettingRow(
              icon: 'sliders',
              title: context.t('profile.row.reminders'),
              subtitle: context.t('profile.row.alerts.sub'),
              onTap: () => context.push('/profile/alerts'),
            ),
          ]),
          ...section('profile.app', [
            SettingRow(
              icon: 'globe',
              title: context.t('profile.row.language'),
              subtitle: context.t('profile.row.language.sub'),
              value: language?.label,
              onTap: () => pickLanguage(context, ref),
            ),
            SettingRow(
              icon: 'sunMoon',
              title: context.t('profile.row.appearance'),
              subtitle: context.t('profile.row.appearance.sub'),
              value: appearanceNames(t)[settings.appearance],
              onTap: () async {
                final v = await showOptionSheet(
                  context,
                  title: t.t('profile.row.appearance'),
                  options: appearanceNames(t),
                  icons: const {Appearance.system: 'phone', Appearance.light: 'sun', Appearance.dark: 'moon'},
                  current: settings.appearance,
                );
                if (v != null) set(settings.copyWith(appearance: v));
              },
            ),
            SettingRow(
              icon: 'palette',
              title: context.t('profile.row.colour'),
              subtitle: context.t('profile.row.colour.sub'),
              value: colourNames(t)[settings.colourStyle],
              onTap: () async {
                final v = await showOptionSheet(
                  context,
                  title: t.t('profile.row.colour'),
                  options: colourNames(t),
                  icons: const {ColourStyle.mono: 'contrast', ColourStyle.pastel: 'palette'},
                  current: settings.colourStyle,
                );
                if (v != null) set(settings.copyWith(colourStyle: v));
              },
            ),
            SettingRow(
              icon: 'type',
              title: context.t('profile.row.font'),
              subtitle: context.t('profile.row.font.sub'),
              value: settings.font.label,
              onTap: () async {
                final v = await _pickFont(context, settings.font);
                if (v != null) set(settings.copyWith(font: v));
              },
            ),
            SettingRow(
              icon: 'layers',
              title: context.t('profile.row.mapStyle'),
              subtitle: context.t('profile.row.mapStyle.sub'),
              value: mapStyleNames(t)[settings.mapStyle],
              onTap: () async {
                final v = await _pickMapStyle(context, settings.mapStyle);
                if (v != null) set(settings.copyWith(mapStyle: v));
              },
            ),
            SettingRow(
              icon: 'map',
              title: context.t('profile.row.map'),
              subtitle: context.t('profile.row.map.sub', {
                'mapSize': formatMegabytes(ref.watch(mapCacheBytesProvider).value ?? 0),
              }),
              chevron: false,
              onTap: clearMap,
            ),
            SettingRow(
              icon: 'accessibility',
              title: context.t('access.title'),
              subtitle: context.t('profile.row.access.sub'),
              onTap: () => context.push('/profile/accessibility'),
            ),
            SettingRow(
              icon: 'shield',
              title: context.t('profile.row.privacy'),
              subtitle: context.t('privacy.line2'),
              onTap: () => showTextSheet(
                context,
                title: t.t('profile.row.privacy'),
                body: '${t.t('privacy.line1')}\n\n${t.t('privacy.line2')}',
              ),
            ),
            SettingRow(
              icon: 'help',
              title: context.t('profile.help'),
              subtitle: context.t('profile.help.sub'),
              onTap: () => showAppSheet<void>(
                context,
                title: t.t('profile.help'),
                builder: (context) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SheetRow(
                      icon: 'play',
                      title: t.t('tour.replay'),
                      subtitle: t.t('tour.replay.sub'),
                      onTap: () {
                        Navigator.of(context).pop();
                        ref.read(sessionProvider.notifier).startTour();
                      },
                    ),
                    for (final r in config.helpRows)
                      SheetRow(
                        icon: r.icon,
                        title: t.t(r.labelKey),
                        subtitle: t.t(r.subKey),
                        onTap: () {
                          Navigator.of(context).pop();
                          toast.show(t.t('profile.soon'));
                        },
                      ),
                  ],
                ),
              ),
            ),
          ]),
          if (demoControls) ...[
            ...section('profile.dev', [
              SettingRow(
                icon: 'database',
                title: context.t('profile.dev.add'),
                subtitle: context.t('profile.dev.add.sub'),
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
                onTap: deleteReports,
              ),
              SettingRow(
                icon: 'refresh',
                title: context.t('profile.dev.tour'),
                subtitle: context.t('profile.dev.tour.sub'),
                onTap: () => context.push('/onboarding'),
              ),
            ]),
            const SizedBox(height: AppSpace.cardGap),
            const DemoControls(),
          ],
          const SizedBox(height: AppSpace.s26),
          Center(
            child: Pressable(
              onTap: () => logOut(context, ref),
              semanticLabel: context.t('profile.signOut'),
              child: Container(
                constraints: const BoxConstraints(minWidth: 160, minHeight: 42),
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s20),
                decoration: BoxDecoration(color: AppColors.glass, borderRadius: BorderRadius.circular(AppRadius.pill)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const AppIcon('signOut', size: 18),
                    const SizedBox(width: AppSpace.s8),
                    AppText(context.t('profile.signOut'), style: AppType.button),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AppSpace.s12),
          AppText(
            context.t('profile.version'),
            style: AppType.caption,
            color: AppColors.muted,
            align: TextAlign.center,
          ),
        ], start: 1),
      ),
    );
  }
}

/// The map style sheet: six tiles, three per row, the current one ringed in ink. Automatic follows the
/// app's light or dark mode; the others keep their look.
/// The font sheet: each font's name drawn in that font. SF Pro is shown everywhere but can be
/// chosen only on Apple devices, the only ones its licence allows.
Future<AppFont?> _pickFont(BuildContext context, AppFont current) => showAppSheet<AppFont>(
  context,
  title: context.t('profile.row.font'),
  builder: (context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final f in AppFont.values)
        Opacity(
          opacity: f.available ? 1 : 0.45,
          child: SheetRow(
            title: f.label,
            titleStyle: AppType.button.copyWith(fontFamily: f.family),
            subtitle: !f.available
                ? context.t('profile.font.appleOnly')
                : f == AppFont.poppins
                ? context.t('profile.font.default')
                : null,
            selected: f == current,
            onTap: f.available ? () => Navigator.of(context).pop(f) : null,
          ),
        ),
    ],
  ),
);

Future<MapStyle?> _pickMapStyle(BuildContext context, MapStyle current) => showAppSheet<MapStyle>(
  context,
  title: context.t('profile.row.mapStyle'),
  builder: (context) {
    final names = mapStyleNames(Strings.instance);
    Widget tile(MapStyle s) => Expanded(
      child: Pressable(
        onTap: () => Navigator.of(context).pop(s),
        selected: s == current,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 92,
              decoration: BoxDecoration(
                color: AppColors.chip,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: s == current ? AppColors.ink : AppColors.line, width: s == current ? 2.5 : 1),
              ),
              alignment: Alignment.center,
              child: AppIcon(
                switch (s) {
                  MapStyle.standard => 'phone',
                  MapStyle.light => 'sun',
                  MapStyle.dark => 'moon',
                  MapStyle.streets => 'route',
                  MapStyle.outdoors => 'pin',
                  MapStyle.satellite => 'layers',
                },
                size: AppSize.iconAlone,
                color: AppColors.muted,
              ),
            ),
            const SizedBox(height: AppSpace.s8),
            // The ring marks the current one; three to a row leaves no room for a check as well.
            AppText(names[s]!, style: AppType.rowValue, maxLines: 1),
          ],
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s4, AppSpace.page, AppSpace.s8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              tile(MapStyle.standard),
              const SizedBox(width: AppSpace.s12),
              tile(MapStyle.light),
              const SizedBox(width: AppSpace.s12),
              tile(MapStyle.dark),
            ],
          ),
          const SizedBox(height: AppSpace.s16),
          Row(
            children: [
              tile(MapStyle.streets),
              const SizedBox(width: AppSpace.s12),
              tile(MapStyle.outdoors),
              const SizedBox(width: AppSpace.s12),
              tile(MapStyle.satellite),
            ],
          ),
        ],
      ),
    );
  },
);
