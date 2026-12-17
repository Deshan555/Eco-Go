import 'dart:io';

import 'package:dumpster/config/ward_colors.dart';
import 'package:flutter_test/flutter_test.dart';

// The council's stop viewer is a local reference file, not in the repository (.gitignore), so the
// comparison runs only where it is present: on a developer's machine, not in CI.
const _viewer = 'CMC stop viewer.html';

void main() {
  test(
    'ward path colours match the CMC stop viewer',
    () {
      final html = File(_viewer).readAsStringSync();
      final block = RegExp(r'const WARD_COLORS = \{([^}]*)\}').firstMatch(html)!.group(1)!;
      final web = {
        for (final m in RegExp(r'([A-Z]{3}):\s*"#([0-9a-fA-F]{6})"').allMatches(block))
          m.group(1)!: 0xFF000000 | int.parse(m.group(2)!, radix: 16),
      };
      expect(web, isNotEmpty);
      expect({for (final e in wardColors.entries) e.key: e.value.toARGB32()}, web);
    },
    skip: File(_viewer).existsSync() ? false : '$_viewer is a local reference file, not in the repository',
  );

  test('ward colours are looked up in any case, with a fallback', () {
    expect(wardColors, isNotEmpty);
    expect(wardColor('mtk'), wardColors['MTK']);
    expect(wardColor('XYZ'), noWardColor);
  });
}
