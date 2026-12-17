import 'dart:convert';
import 'dart:io';

import 'package:dumpster/features/home/sections/tips_section.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the same four tips all day, others the next day', () {
    final morning = tipsForDay(DateTime(2026, 12, 14, 6), 500, 4);
    expect(morning, hasLength(4));
    expect(morning.toSet(), hasLength(4));
    expect(tipsForDay(DateTime(2026, 12, 14, 23, 59), 500, 4), morning);
    expect(tipsForDay(DateTime(2026, 12, 15, 6), 500, 4), isNot(morning));
    expect(tipsForDay(DateTime(2026, 12, 14), 3, 4), hasLength(3));
  });

  test('every tip topic has a picture, and every picture is in the app', () {
    final topics = {
      for (final t in (jsonDecode(File('assets/data/tips.json').readAsStringSync()) as List).cast<Map>())
        t['topic'] as String,
    };
    expect(tipArt.keys.toSet(), containsAll(topics));
    for (final art in TipArt.all) {
      expect(File(art).existsSync(), isTrue, reason: art);
    }
    expect(tipArt.values.toSet().difference(TipArt.all.toSet()), isEmpty);
  });
}
