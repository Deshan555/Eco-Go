import 'package:dumpster/app/startup.dart';
import 'package:dumpster/data/providers.dart';
import 'package:dumpster/features/home/providers.dart';
import 'package:dumpster/features/reminders/reminders_sheet.dart';
import 'package:dumpster/features/auth/splash_screen.dart';
import 'package:dumpster/data/stores/stores.dart';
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
  testWidgets('starts on Home, switches tabs, opens the reminders sheet', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    late ProviderContainer container;
    await tester.runAsync(() async {
      container = await bootstrap();
      await container.read(tripSetupProvider.future);
      await container.read(todayPlanProvider.future);
      await container.read(userRoadProvider.future);
    });
    container.read(sessionProvider.notifier)
      ..signIn() // a returning, logged-in citizen, who has seen the tour
      ..finishTour();
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const App()));
    await settle(tester);
    // The splash screen holds, then hands over to Home.
    expect(find.text('Waste collection, on time'), findsOneWidget);
    await tester.pump(SplashScreen.hold);
    await settle(tester);

    // Home: the greeting, the address from real route data, and the bell at the top with the unread badge.
    expect(find.textContaining('Nimal'), findsOneWidget);
    expect(find.text('42 Church Rd'), findsOneWidget);
    expect(find.bySemanticsLabel('Alerts, 2 unread'), findsWidgets);

    // The navigation bar is icons only; its items are found by their spoken labels.
    await tester.tap(find.bySemanticsLabel('Schedule').last);
    await settle(tester);
    expect(find.text('Schedule'), findsWidgets);
    expect(find.text('Mon'), findsWidgets); // the strip of the week's days

    // Report is a tab: its topics and the user's reports.
    await tester.tap(find.bySemanticsLabel('Report').last);
    await settle(tester);
    expect(find.text('Report a problem'), findsWidgets);
    expect(find.text('My reports'), findsWidgets);

    // Alerts is not a tab: it opens from the bell at the top of Home.
    await tester.tap(find.bySemanticsLabel('Home').last);
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Alerts, 2 unread').last);
    await settle(tester);
    expect(find.text('Alerts'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Mark all read'));
    await settle(tester);
    expect(container.read(prefsProvider).getString('alerts.read.v1'), contains('a1'));

    await tester.tap(find.text('Your reminders'));
    await settle(tester);
    expect(find.text('Alert me'), findsOneWidget);
    final chip = find.descendant(of: find.byType(RemindersSheet), matching: find.text('8:00 PM'));
    expect(chip, findsOneWidget);
    // Turning "evening" off hides its chips.
    await tester.tap(find.text('The evening before'));
    await settle(tester);
    expect(chip, findsNothing);

    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  });
}
