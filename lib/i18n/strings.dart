import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:intl/intl.dart' show Intl;

/// A flat key -> text table with {name} placeholders, in one of [supported] languages
/// (assets/i18n/<code>.json). English is the base: a key missing from another language shows in English.
class Strings {
  Strings(this._table, {this.locale = 'en'});
  final Map<String, String> _table;

  /// The language code of this table: en, si or ta.
  final String locale;

  /// English, Sinhala and Tamil, as offered in Profile → Language (assets/config/profile.json).
  static const supported = ['en', 'si', 'ta'];

  static Strings instance = Strings(const {});

  /// Loads [locale] (an unknown code means English) and makes it [instance]. Dates and times
  /// (`DateFormat`) follow it too: month and day names, and AM/PM.
  static Future<Strings> load(String locale, {AssetBundle? bundle}) async {
    final code = supported.contains(locale) ? locale : 'en';
    final b = bundle ?? rootBundle;
    Future<Map<String, String>> read(String c) async =>
        Map<String, String>.from(jsonDecode(await b.loadString('assets/i18n/$c.json')) as Map<String, dynamic>);
    final table = await read('en');
    if (code != 'en') table.addAll(await read(code));
    await initializeDateFormatting(code);
    Intl.defaultLocale = code;
    return instance = Strings(table, locale: code);
  }

  bool has(String key) => _table.containsKey(key);

  String t(String key, [Map<String, Object?> params = const {}]) {
    var text = _table[key];
    assert(text != null, 'Missing string "$key"');
    text ??= key;
    params.forEach((k, v) => text = text!.replaceAll('{$k}', '$v'));
    return text!;
  }
}

extension StringsX on BuildContext {
  String t(String key, [Map<String, Object?> params = const {}]) => Strings.instance.t(key, params);
}
