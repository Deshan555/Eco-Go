import 'package:dumpster/app/startup.dart';
import 'package:dumpster/data/providers.dart';
import 'package:dumpster/data/simulated_truck_source.dart';
import 'package:dumpster/data/stores/stores.dart';
import 'package:dumpster/features/auth/splash_screen.dart';
import 'package:dumpster/features/home/providers.dart';
import 'package:dumpster/i18n/strings.dart';
import 'package:dumpster/main.dart';
import 'package:dumpster/ui/progress_bar.dart';
import 'package:dumpster/widgets/capsule_tab_bar.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Lets asset-backed futures finish in real time, then plays the transition out.
Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

// The state is picked while another tab is open. Home, back on screen, must show the new state, not
// the last truck position of the state before.
void main() {
  testWidgets('Home shows the state picked while it was off screen, whichever came before', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    late ProviderContainer c;
    await tester.runAsync(() async {
      c = await bootstrap();
      await c.read(tripSetupProvider.future);
      await c.read(todayPlanProvider.future);
    });
    c.read(sessionProvider.notifier)
      ..signIn()
      ..finishTour();
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const App()));
    await settle(tester);
    await tester.pump(SplashScreen.hold);
    await settle(tester);
    await settle(tester);

    const order = [
      SimScenario.approaching,
      SimScenario.scheduled,
      SimScenario.completed,
      SimScenario.approaching,
      SimScenario.cancelled,
      SimScenario.completed,
      SimScenario.delayed,
      SimScenario.scheduled,
      SimScenario.none,
      SimScenario.approaching,
    ];
    final seen = <String>[];
    for (final s in order) {
      await tester.tap(find.bySemanticsLabel('Profile').last);
      await settle(tester);
      // Developer tools covers the tabs, so nothing there listens while the state changes.
      final router = GoRouter.of(tester.element(find.bySemanticsLabel('Profile').last));
      router.push('/profile/developer');
      await settle(tester);
      await tester.pump(const Duration(seconds: 5));
      await tester.tap(find.text(Strings.instance.t('demo.scenario.${s.name}')));
      await settle(tester);
      router.pop();
      await settle(tester);
      await tester.tap(find.bySemanticsLabel('Home').last);
      await settle(tester);
      await tester.pump(const Duration(seconds: 5)); // and it stays so once the truck reports again
      seen.add(c.read(collectionStatusProvider).value!.state.name);
      // Track is on the navigation bar only with a truck to follow.
      final track = find.descendant(of: find.byType(BottomTabs), matching: find.bySemanticsLabel('Track'));
      final truckOut = s == SimScenario.approaching || s == SimScenario.delayed;
      expect(track, truckOut ? findsWidgets : findsNothing, reason: s.name);
      // The bar is there while the truck is live or late, with the delay marked on it only when late.
      expect(find.byType(TripBar), truckOut ? findsOneWidget : findsNothing, reason: s.name);
      if (truckOut) {
        final bar = tester.widget<TripBar>(find.byType(TripBar));
        expect(bar.delay, s == SimScenario.delayed ? greaterThan(0) : 0, reason: s.name);
        expect(bar.value + bar.delay, lessThan(1), reason: s.name);
      }
    }
    expect(seen, [for (final s in order) s.name]);

    await tester.pumpWidget(const SizedBox());
    c.dispose();
    await tester.pump(const Duration(seconds: 1));
  });
}
