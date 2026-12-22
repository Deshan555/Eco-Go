import 'dart:io';

import 'package:dumpster/config/app_config.dart';
import 'package:dumpster/config/categories.dart';
import 'package:dumpster/config/home_states.dart';
import 'package:dumpster/data/models.dart';
import 'package:dumpster/data/routes_repository.dart';
import 'package:dumpster/features/home/home_screen.dart';
import 'package:dumpster/features/home/status.dart';
import 'package:dumpster/i18n/strings.dart';
import 'package:dumpster/ui/app_icon.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support.dart';

void main() {
  final bundle = FileAssetBundle();
  late AppConfig config;
  late Strings strings;
  setUpAll(() async {
    config = await AppConfig.load(bundle: bundle);
    strings = await Strings.load('en', bundle: bundle);
  });

  test('every string key named in config exists in en.json', () {
    final keys = <String>{
      for (final t in config.tabs) t.labelKey,
      for (final t in config.tabs) ...['tour.${t.id}.title', 'tour.${t.id}.body'], // a card in the app tour
      for (final t in config.topics) ...[t.labelKey, t.shortKey, t.subKey],
      for (final s in [...config.reportSteps, ...config.contactOptions]) ...[s.labelKey, ?s.subKey],
      for (final r in config.reminders) ...[
        r.titleKey,
        r.subKey,
        'rem.${r.id}.summary',
        for (final o in r.options) o.labelKey,
      ],
      for (final r in config.helpRows) ...[r.labelKey, r.subKey],
      for (final l in config.languages) l.nameKey,
      for (final a in config.alerts) ...[a['titleKey'] as String, a['bodyKey'] as String],
      for (final e in config.schedule['exceptions'] as List) (e as Map)['titleKey'] as String,
      for (final c in categories.values) ...[c.labelKey, c.whatKey],
      for (final h in homeStates.values) ...[h.chipKey, h.overKey, h.leadKey, h.subKey, h.primaryKey, h.secondaryKey],
    };
    expect(keys.where((k) => !strings.has(k)), isEmpty);
  });

  test('every string key used in code exists in en.json', () {
    final used = <String>{};
    final call = RegExp(r"""\bt\(\s*'([A-Za-z0-9._]+)'""");
    final literal = RegExp(
      r"""'((?:a11y|auth|onboard|splash|access|action|addr|address|alert|alerts|alertset|cat|picture|privacy|details|contact|delay|demo|handover|home|lang|nearby|notice|profile|rem|report|road|schedule|simple|state|tab|topic|tour|track)\.[A-Za-z0-9._]+)'""",
    );
    for (final f in Directory(
      'lib',
    ).listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'))) {
      final src = f.readAsStringSync();
      used
        ..addAll(call.allMatches(src).map((m) => m[1]!))
        ..addAll(literal.allMatches(src).map((m) => m[1]!));
    }
    // Keys built at run time ('report.step$_step', 'demo.scenario.${s.name}') end with a dot here.
    used.removeWhere((k) => k.endsWith('.') || k.endsWith('.v1')); // .v1 = storage keys, not strings
    expect(used, isNotEmpty);
    expect(used.where((k) => !strings.has(k)), isEmpty);
    for (final k in ['report.step2', 'report.step3', 'report.next.1', 'report.next.2', 'report.next.3']) {
      expect(strings.has(k), isTrue, reason: k);
    }
  });

  test('every icon named in config is registered', () {
    final icons = <String>{
      for (final t in config.tabs) t.icon,
      for (final t in config.topics) t.icon,
      for (final r in config.reminders) r.icon,
      for (final r in config.helpRows) r.icon,
      for (final a in config.alerts) a['icon'] as String,
      for (final h in homeStates.values) h.primaryIcon,
    };
    expect(icons.where((i) => !appIcons.containsKey(i)), isEmpty);
  });

  test('home sections are registered and their states exist', () {
    expect([...config.home, ...config.homeSimple].where((s) => !sectionRegistry.containsKey(s.type)), isEmpty);
    final names = CollectionState.values.map((s) => s.name).toSet();
    expect(config.home.expand((s) => s.when ?? const <String>[]).where((n) => !names.contains(n)), isEmpty);
    expect(homeStates.keys.toSet(), CollectionState.values.toSet());
  });

  test('trip roads, the demo address and the seed report exist in the route index', () async {
    final routes = AssetRoutesRepository(bundle: bundle);
    final ids = <String>[
      (config.demo['user'] as Map)['roadId'] as String,
      for (final p in config.demo['sampleProfiles'] as List) (p as Map)['roadId'] as String,
      (config.demo['seedReport'] as Map)['roadId'] as String,
      for (final ward in config.trips.entries.where(
        (e) => e.value is Map && !const {'defaultVehicle', 'startTimes'}.contains(e.key),
      ))
        for (final shift in (ward.value as Map).values)
          for (final trip in shift as List) ...((trip as Map)['roadIds'] as List).cast<String>(),
    ];
    for (final id in ids) {
      expect(await routes.route(id), isNotNull, reason: id);
    }
  });

  test('every sample profile lives on a road of its own ward', () async {
    final routes = AssetRoutesRepository(bundle: bundle);
    final samples = config.demo['sampleProfiles'] as List;
    expect(samples, isNotEmpty);
    expect(Profile.fromJson((samples.first as Map).cast()).name, (config.demo['user'] as Map)['name']);
    for (final p in samples.cast<Map>()) {
      final road = await routes.route(p['roadId'] as String);
      expect(road?.wards, contains(p['wardCode']), reason: '${p['name']}');
    }
  });

  test('missing keys fall back to the key and placeholders are filled', () {
    expect(strings.t('home.hero.eta', {'min': 12}), '~12 min');
    expect(() => strings.t('no.such.key'), throwsA(isA<AssertionError>()));
  });
}
