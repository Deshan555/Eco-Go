import 'package:dumpster/app/startup.dart';
import 'package:dumpster/features/auth/onboarding_screen.dart';
import 'package:dumpster/features/auth/splash_screen.dart';
import 'package:dumpster/main.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_test.dart' show settle;

void main() {
  // Small and large phones, in logical pixels: every page fits, with its illustration and chip.
  for (final size in const [Size(320, 568), Size(360, 640), Size(390, 844), Size(430, 932)]) {
    testWidgets('the onboarding fits a ${size.width.toInt()}x${size.height.toInt()} screen', (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = size * 3;
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);

      late ProviderContainer container;
      await tester.runAsync(() async => container = await bootstrap());
      await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const App()));
      await settle(tester);
      await tester.pump(SplashScreen.hold);
      await settle(tester);
      expect(find.byType(OnboardingScreen), findsOneWidget); // the first thing after a fresh install

      for (var i = 0; i < onboardingPages.length; i++) {
        final (n, image) = onboardingPages[i];
        final picture = find.byWidgetPredicate((w) => w is Image && (w.image as AssetImage).assetName == image);
        expect(picture, findsOneWidget, reason: 'page $n shows its illustration');
        final box = tester.getSize(picture);
        expect(box.width / box.height, closeTo(4 / 5, 0.01), reason: 'page $n keeps the 4:5 area');
        expect(tester.takeException(), isNull, reason: 'page $n lays out without overflow');
        if (i < onboardingPages.length - 1) {
          await tester.drag(find.byType(PageView), Offset(-size.width, 0));
          await settle(tester);
        }
      }
    });
  }
}
