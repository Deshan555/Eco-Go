import 'package:dumpster/app/startup.dart';
import 'package:dumpster/data/app_settings.dart';
import 'package:dumpster/data/providers.dart';
import 'package:dumpster/data/simulated_truck_source.dart';
import 'package:dumpster/data/stores/stores.dart';
import 'package:dumpster/features/auth/splash_screen.dart';
import 'package:dumpster/features/debug/dev_bubble.dart';
import 'package:dumpster/features/home/providers.dart';
import 'package:dumpster/features/home/status.dart';
import 'package:dumpster/main.dart';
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
  test('the circle is off until it is turned on, and the choice is kept', () {
    expect(const AppSettings().devBubble, isFalse);
    expect(AppSettings.fromJson(const AppSettings().copyWith(devBubble: true).toJson()).devBubble, isTrue);
  });

  testWidgets('the circle floats over the app, can be dragged, and changes the state on Home', (tester) async {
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

    final circle = find.bySemanticsLabel(RegExp('^Developer tools, '));
    expect(circle, findsNothing);
    c.read(settingsProvider.notifier).set(const AppSettings(devBubble: true));
    await settle(tester);
    expect(circle, findsOneWidget);

    // Dragged across the middle, it settles against the left edge; dragged off the screen, it stays on it.
    final screen = tester.getSize(find.byType(DevBubble));
    expect(tester.getCenter(circle).dx, greaterThan(screen.width / 2));
    await tester.drag(circle, Offset(-screen.width * 0.6, -100));
    await settle(tester);
    expect(tester.getTopLeft(circle).dx, 8);
    await tester.drag(circle, const Offset(0, 3000));
    await settle(tester);
    expect(tester.getBottomLeft(circle).dy, lessThanOrEqualTo(screen.height));

    // A tap opens the controls over Home, and the circle steps aside for them.
    await tester.tap(circle);
    await settle(tester);
    expect(circle, findsNothing);
    await tester.tap(find.text('Cancelled'));
    await settle(tester);
    expect(c.read(simSettingsProvider).scenario, SimScenario.cancelled);
    expect(c.read(collectionStatusProvider).value!.state, CollectionState.cancelled);
    await tester.tapAt(const Offset(20, 60)); // outside the sheet
    await settle(tester);
    expect(find.bySemanticsLabel('Developer tools, Cancelled'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    c.dispose();
    await tester.pump(const Duration(seconds: 1));
  });
}
