import 'dart:convert';
import 'dart:io';

import 'package:dumpster/i18n/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';

import 'support.dart';

// English, Sinhala and Tamil: every language has every string, with the same {placeholders}.
void main() {
  Map<String, String> table(String code) =>
      Map<String, String>.from(jsonDecode(File('assets/i18n/$code.json').readAsStringSync()) as Map);
  List<String> holes(String s) => RegExp(r'\{[a-zA-Z]+\}').allMatches(s).map((m) => m[0]!).toList()..sort();

  final en = table('en');
  for (final code in Strings.supported.where((c) => c != 'en')) {
    test('$code.json has every English key, translated, with the same placeholders', () {
      final other = table(code);
      expect(other.keys.toSet().difference(en.keys.toSet()), isEmpty, reason: 'keys English does not have');
      expect(en.keys.toSet().difference(other.keys.toSet()), isEmpty, reason: 'keys missing');
      for (final k in en.keys) {
        expect(other[k]!.trim(), isNotEmpty, reason: k);
        expect(holes(other[k]!), holes(en[k]!), reason: k);
      }
      // Translated, not copied: the tab names are in the language's own script.
      for (final k in ['tab.home', 'tab.schedule', 'tab.report', 'tab.profile']) {
        expect(other[k], isNot(en[k]), reason: k);
      }
    });
  }

  test('loading a language switches the strings and the dates; English fills any gap', () async {
    final bundle = FileAssetBundle();
    final si = await Strings.load('si', bundle: bundle);
    expect(si.locale, 'si');
    expect(si.t('tab.home'), table('si')['tab.home']);
    expect(Intl.defaultLocale, 'si');
    expect(DateFormat('MMMM').format(DateTime(2026, 1, 5)), isNot('January'));

    final unknown = await Strings.load('fr', bundle: bundle); // not offered: English
    expect(unknown.locale, 'en');
    expect(unknown.t('tab.home'), en['tab.home']);
    expect(DateFormat('MMMM').format(DateTime(2026, 1, 5)), 'January');
  });
}
