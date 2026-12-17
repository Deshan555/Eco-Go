import 'dart:io';

import 'package:dumpster/config/ward_colors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ward path colours match the CMC stop viewer', () {
    final html = File('CMC stop viewer.html').readAsStringSync();
    final block = RegExp(r'const WARD_COLORS = \{([^}]*)\}').firstMatch(html)!.group(1)!;
    final web = {
      for (final m in RegExp(r'([A-Z]{3}):\s*"#([0-9a-fA-F]{6})"').allMatches(block))
        m.group(1)!: 0xFF000000 | int.parse(m.group(2)!, radix: 16),
    };
    expect(web, isNotEmpty);
    expect({for (final e in wardColors.entries) e.key: e.value.toARGB32()}, web);
    expect(wardColor('mtk'), wardColors['MTK']);
    expect(wardColor('XYZ'), noWardColor);
  });
}
