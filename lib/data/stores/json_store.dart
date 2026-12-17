import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// One JSON value per key. Each value is wrapped as {"v": 1, "data": ...} so it can be migrated.
class JsonStore {
  const JsonStore(this._prefs);
  final SharedPreferences _prefs;

  Object? read(String key, {int version = 1}) {
    final raw = _prefs.getString(key);
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      return j['v'] == version ? j['data'] : null;
    } on Object {
      return null; // unreadable value: fall back to defaults
    }
  }

  Future<void> write(String key, Object? data, {int version = 1}) =>
      _prefs.setString(key, jsonEncode({'v': version, 'data': data}));

  Future<void> clearAll() => _prefs.clear();
}
