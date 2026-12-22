import 'package:dumpster/app/startup.dart';
import 'package:dumpster/data/providers.dart';
import 'package:dumpster/data/stores/stores.dart';
import 'package:dumpster/features/auth/splash_screen.dart';
import 'package:dumpster/features/home/providers.dart';
import 'package:dumpster/features/schedule/providers.dart';
import 'package:dumpster/i18n/strings.dart';
import 'package:dumpster/main.dart';
import 'package:dumpster/widgets/capsule_tab_bar.dart';
import 'package:dumpster/widgets/status_hero.dart';
import 'package:dumpster/widgets/week_strip.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lets asset-backed futures finish in real time, then plays the transition out.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  testWidgets('Home shows this week under the status card; a day opens Schedule on it', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(960, 2532); // 320 wide: the narrowest phone
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    late ProviderContainer c;
    await tester.runAsync(() async {
      c = await bootstrap();
      await c.read(tripSetupProvider.future);
      await c.read(todayPlanProvider.future);
      await c.read(weekPlanProvider(c.read(todayProvider)).future);
    });
    c.read(sessionProvider.notifier)
      ..signIn()
      ..finishTour();
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const App()));
    await settle(tester);
    await tester.pump(SplashScreen.hold);
    await settle(tester);

    final strip = find.byType(WeekStrip);
    expect(strip, findsOneWidget);
    expect(find.byType(CategoryLegend), findsOneWidget);
    expect(tester.getTopLeft(strip).dy, greaterThan(tester.getBottomLeft(find.byType(StatusHero)).dy));
    final days = tester.widget<WeekStrip>(strip).days;
    expect(days, hasLength(7));
    for (final d in days) {
      expect(find.descendant(of: strip, matching: find.text('${d.date.day}')), findsOneWidget);
    }

    // The section links end at the right edge, in line with the strip (less the header's 4 px inset).
    for (final key in ['home.fullSchedule', 'home.places.add']) {
      final link = find.text(Strings.instance.t(key), skipOffstage: false);
      expect(tester.getTopRight(link).dx, closeTo(tester.getTopRight(strip).dx - 4, 1), reason: key);
    }

    final today = c.read(todayProvider);
    final other = days.lastWhere((d) => d.date != today).date;
    await tester.tap(find.descendant(of: strip, matching: find.text('${other.day}')));
    await settle(tester);
    expect(c.read(selectedDayProvider), other);
    expect(tester.widget<BottomTabs>(find.byType(BottomTabs)).index, greaterThan(0));

    await tester.pumpWidget(const SizedBox());
    c.dispose();
    await tester.pump(const Duration(seconds: 1));
  });
}
