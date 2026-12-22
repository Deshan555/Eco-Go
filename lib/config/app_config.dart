import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

/// Map tile URL. Supplied with --dart-define=TILE_URL=...; never committed.
const tileUrl = String.fromEnvironment('TILE_URL');

/// Shows the demo controls in Profile. On by default while there is no backend.
const demoControls = bool.fromEnvironment('DEMO_CONTROLS', defaultValue: true);

class HomeSectionSpec {
  const HomeSectionSpec({required this.id, required this.type, this.props = const {}, this.when, this.pinned = false});
  final String id, type;
  final Map<String, dynamic> props;
  final List<String>? when; // CollectionState names; null = always
  final bool pinned; // stays at the top of Home once scrolled there; the first one shown wins
  factory HomeSectionSpec.fromJson(Map<String, dynamic> j) => HomeSectionSpec(
    id: j['id'] as String,
    type: j['type'] as String,
    props: (j['props'] as Map<String, dynamic>?) ?? const {},
    when: (j['when'] as List?)?.cast<String>(),
    pinned: j['pinned'] as bool? ?? false,
  );
}

class TabSpec {
  const TabSpec({required this.id, required this.path, required this.icon, required this.labelKey});
  final String id, path, icon, labelKey;
  factory TabSpec.fromJson(Map<String, dynamic> j) => TabSpec(
    id: j['id'] as String,
    path: j['path'] as String,
    icon: j['icon'] as String,
    labelKey: j['labelKey'] as String,
  );
}

class TopicSpec {
  const TopicSpec({
    required this.id,
    required this.labelKey,
    required this.shortKey,
    required this.subKey,
    required this.icon,
    this.accent = false,
  });
  final String id, labelKey, shortKey, subKey, icon;
  final bool accent;
  factory TopicSpec.fromJson(Map<String, dynamic> j) => TopicSpec(
    id: j['id'] as String,
    labelKey: j['labelKey'] as String,
    shortKey: j['shortKey'] as String,
    subKey: j['subKey'] as String,
    icon: j['icon'] as String,
    accent: j['accent'] as bool? ?? false,
  );
}

class OptionSpec {
  const OptionSpec({required this.id, required this.labelKey, this.subKey});
  final String id, labelKey;
  final String? subKey;
  factory OptionSpec.fromJson(Map<String, dynamic> j) =>
      OptionSpec(id: '${j['id']}', labelKey: j['labelKey'] as String, subKey: j['subKey'] as String?);
}

class ReminderSpec {
  const ReminderSpec({
    required this.id,
    required this.titleKey,
    required this.subKey,
    required this.icon,
    required this.options,
    required this.defaultOn,
    this.defaultOption,
  });
  final String id, titleKey, subKey, icon;
  final List<OptionSpec> options;
  final bool defaultOn;
  final String? defaultOption;
  factory ReminderSpec.fromJson(Map<String, dynamic> j) => ReminderSpec(
    id: j['id'] as String,
    titleKey: j['titleKey'] as String,
    subKey: j['subKey'] as String,
    icon: j['icon'] as String,
    options: [for (final o in j['options'] as List? ?? const []) OptionSpec.fromJson(o as Map<String, dynamic>)],
    defaultOn: j['defaultOn'] as bool? ?? false,
    defaultOption: j['defaultOption'] as String?,
  );
}

class RowSpec {
  const RowSpec({required this.id, required this.labelKey, required this.subKey, required this.icon, this.action});
  final String id, labelKey, subKey, icon;
  final String? action;
  factory RowSpec.fromJson(Map<String, dynamic> j) => RowSpec(
    id: j['id'] as String,
    labelKey: j['labelKey'] as String,
    subKey: j['subKey'] as String,
    icon: j['icon'] as String,
    action: j['action'] as String?,
  );
}

class LanguageSpec {
  const LanguageSpec({required this.code, required this.label, required this.nameKey});
  final String code, label, nameKey;
  factory LanguageSpec.fromJson(Map<String, dynamic> j) =>
      LanguageSpec(code: j['code'] as String, label: j['label'] as String, nameKey: j['nameKey'] as String);
}

/// Everything in assets/config, loaded once at startup.
class AppConfig {
  const AppConfig({
    required this.home,
    required this.homeSimple,
    required this.tabs,
    required this.topics,
    required this.reportSteps,
    required this.contactOptions,
    required this.reminders,
    required this.helpRows,
    required this.languages,
    required this.schedule,
    required this.trips,
    required this.alerts,
    required this.demo,
    this.callNumber = '',
  });

  final List<HomeSectionSpec> home, homeSimple; // homeSimple: Home in Simple mode
  final List<TabSpec> tabs;
  final List<TopicSpec> topics;
  final List<OptionSpec> reportSteps, contactOptions;
  final List<ReminderSpec> reminders;
  final List<RowSpec> helpRows;
  final List<LanguageSpec> languages;
  final Map<String, dynamic> schedule, trips, demo;
  final List<Map<String, dynamic>> alerts;
  final String callNumber; // the council's phone number, for Simple mode's call row; empty until it is known

  static const files = [
    'home', 'home_simple', 'tabs', 'report_topics', 'report_steps', 'contact_options', //
    'reminders', 'profile', 'schedule', 'trips', 'alerts', 'demo',
  ];

  static Future<AppConfig> load({AssetBundle? bundle}) async {
    final b = bundle ?? rootBundle;
    final raw = await Future.wait([for (final f in files) b.loadString('assets/config/$f.json')]);
    final j = {for (var i = 0; i < files.length; i++) files[i]: jsonDecode(raw[i])};
    List<T> list<T>(String file, T Function(Map<String, dynamic>) f, [String? key]) => [
      for (final e in (key == null ? j[file] : (j[file] as Map)[key]) as List) f(e as Map<String, dynamic>),
    ];
    return AppConfig(
      home: list('home', HomeSectionSpec.fromJson),
      homeSimple: list('home_simple', HomeSectionSpec.fromJson),
      tabs: list('tabs', TabSpec.fromJson),
      topics: list('report_topics', TopicSpec.fromJson),
      reportSteps: list('report_steps', OptionSpec.fromJson),
      contactOptions: list('contact_options', OptionSpec.fromJson),
      reminders: list('reminders', ReminderSpec.fromJson),
      helpRows: list('profile', RowSpec.fromJson, 'help'),
      languages: list('profile', LanguageSpec.fromJson, 'languages'),
      schedule: j['schedule'] as Map<String, dynamic>,
      trips: j['trips'] as Map<String, dynamic>,
      alerts: (j['alerts'] as List).cast<Map<String, dynamic>>(),
      demo: j['demo'] as Map<String, dynamic>,
      callNumber: (j['profile'] as Map)['callNumber'] as String? ?? '',
    );
  }
}

/// Public OpenStreetMap tiles: acceptable during development only.
const devTileUrl = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

/// Attribution shown on the map. Change it together with TILE_URL.
const tileAttribution = String.fromEnvironment('TILE_ATTRIBUTION', defaultValue: '© OpenStreetMap contributors');

/// Largest size of the saved map on the phone, in MB. --dart-define=TILE_CACHE_MB=...
const tileCacheMb = int.fromEnvironment('TILE_CACHE_MB', defaultValue: 200);

/// Days a saved tile is shown without asking the server again; 0 = follow the server's headers.
/// Check the tile provider's terms before raising it. --dart-define=TILE_CACHE_DAYS=...
const tileCacheDays = int.fromEnvironment('TILE_CACHE_DAYS', defaultValue: 14);
