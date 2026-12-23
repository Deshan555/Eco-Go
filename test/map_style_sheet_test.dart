import 'package:dumpster/data/app_settings.dart';
import 'package:dumpster/features/profile/profile_screen.dart';
import 'package:dumpster/i18n/strings.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final code in Strings.supported) {
    testWidgets('the map style menu fits a narrow screen with large text in $code, and a tap picks', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.runAsync(() => Strings.load(code));
      MapStyle? picked;
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async => picked = await pickMapStyle(context, MapStyle.standard),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      final names = mapStyleNames(Strings.instance);
      expect(find.byType(Image), findsNWidgets(MapStyle.values.length));
      for (final name in names.values) {
        expect(find.text(name), findsOneWidget);
      }
      await tester.tap(find.text(names[MapStyle.satellite]!));
      await tester.pumpAndSettle();
      expect(picked, MapStyle.satellite);
    });
  }
}
