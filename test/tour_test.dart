import 'dart:convert';

import 'package:dumpster/app/startup.dart';
import 'package:dumpster/data/stores/stores.dart';
import 'package:dumpster/features/tour/app_tour.dart';
import 'package:flutter/material.dart' show MaterialApp;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A stand-in for the tab shell: three tab items along the bottom and the tour over them. The real
/// shell's Track tab draws a MapLibre map, which does not run in widget tests.
class _Shell extends StatelessWidget {
  const _Shell({required this.keys, required this.shown});
  final Map<String, GlobalKey> keys;
  final List<int> shown; // every branch the tour opened, in order

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      Align(
        alignment: Alignment.bottomCenter,
        child: SizedBox(
          height: 64,
          child: Row(
            children: [for (final k in keys.values) Expanded(child: SizedBox.expand(key: k))],
          ),
        ),
      ),
      AppTour(
        start: 2,
        show: shown.add,
        steps: [
          const TourStep(id: 'welcome', branch: 0),
          TourStep(id: 'home', branch: 0, target: keys['home']),
          TourStep(id: 'schedule', branch: 1, target: keys['schedule']),
          TourStep(id: 'profile', branch: 2, target: keys['profile']),
        ],
      ),
    ],
  );
}

void main() {
  testWidgets('the app tour: a welcome, a card per tab, Next, Back, a tap on the lit tab, Done', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    late ProviderContainer container;
    await tester.runAsync(() async => container = await bootstrap());
    container.read(sessionProvider.notifier).startTour();
    container.read(profileProvider.notifier).setIdentity(name: 'Kamala Silva', phone: '+94 71 234 5678');
    final keys = {
      for (final id in ['home', 'schedule', 'profile']) id: GlobalKey(),
    };
    final shown = <int>[];
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: _Shell(keys: keys, shown: shown),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The welcome, in the middle of the screen, with the citizen's first name.
    expect(find.text("Hi Kamala, let's show you around"), findsOneWidget);
    expect(find.text('Skip tour'), findsNothing);
    await tester.tap(find.text('Show me around'));
    await tester.pumpAndSettle();

    // One card per tab, counted, each opening its tab.
    expect(find.text('Home: your day at a glance'), findsOneWidget);
    expect(find.text('1 of 3'), findsOneWidget);
    expect(shown.last, 0);
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Schedule: your collection week'), findsOneWidget);
    expect(find.text('2 of 3'), findsOneWidget);
    expect(shown.last, 1);

    // Back steps back; a tap on the lit tab item is Next.
    await tester.tap(find.text('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Home: your day at a glance'), findsOneWidget);
    await tester.tapAt(tester.getCenter(find.byKey(keys['home']!)));
    await tester.pumpAndSettle();
    expect(find.text('Schedule: your collection week'), findsOneWidget);

    // The last card has Done, which ends the tour on the tab it started from.
    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    expect(find.text('Profile: your account and settings'), findsOneWidget);
    expect(find.text('Next'), findsNothing);
    await tester.tap(find.text('Done'));
    await tester.pump();
    expect(container.read(sessionProvider).tourPending, isFalse);
    expect(shown.last, 2);

    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 1)); // lets the stores' pending writes finish
  });

  testWidgets('Skip ends the tour from any card', (tester) async {
    SharedPreferences.setMockInitialValues({});
    late ProviderContainer container;
    await tester.runAsync(() async => container = await bootstrap());
    container.read(sessionProvider.notifier).startTour();
    final keys = {
      for (final id in ['home', 'schedule', 'profile']) id: GlobalKey(),
    };
    final shown = <int>[];
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: _Shell(keys: keys, shown: shown),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show me around'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Skip tour'));
    await tester.pump();
    expect(container.read(sessionProvider).tourPending, isFalse);
    expect(shown.last, 2);

    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 1)); // lets the stores' pending writes finish
  });

  test('the tour shows the first time anyone reaches the tabs on this phone, then not again', () async {
    SharedPreferences.setMockInitialValues({});
    final container = await bootstrap();
    final session = container.read(sessionProvider.notifier);
    expect(container.read(sessionProvider).tourPending, isFalse); // not signed in yet

    session.signIn(); // Sign in or the demo: the same here
    expect(container.read(sessionProvider).tourPending, isTrue);
    session.finishTour(); // Done, Skip or Not now
    expect(container.read(sessionProvider).toured, isTrue);

    session.signOut();
    session.signIn();
    expect(container.read(sessionProvider).tourPending, isFalse); // seen on this phone already
    session.startTour(); // App tour, in Help
    expect(container.read(sessionProvider).tourPending, isTrue);
    container.dispose();
  });

  test('someone signed in before the tour existed gets it on their next visit', () async {
    SharedPreferences.setMockInitialValues({
      SessionStore.key: jsonEncode({
        'v': 1,
        'data': {'signedIn': true, 'tourPending': false},
      }),
    });
    final container = await bootstrap();
    expect(container.read(sessionProvider).tourPending, isTrue);
    container.read(sessionProvider.notifier).finishTour();
    container.dispose();

    final saved = (await SharedPreferences.getInstance()).getString(SessionStore.key)!;
    expect((jsonDecode(saved) as Map)['data'], containsPair('toured', true));
    expect((jsonDecode(saved) as Map)['data'], containsPair('introSeen', true)); // not a fresh install
  });
}
