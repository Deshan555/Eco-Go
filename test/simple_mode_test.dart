import 'package:dumpster/app/startup.dart';
import 'package:dumpster/config/home_states.dart';
import 'package:dumpster/data/app_settings.dart';
import 'package:dumpster/data/providers.dart';
import 'package:dumpster/data/simulated_truck_source.dart';
import 'package:dumpster/data/stores/stores.dart';
import 'package:dumpster/features/auth/splash_screen.dart';
import 'package:dumpster/features/home/providers.dart';
import 'package:dumpster/features/home/sections/simple_actions_section.dart';
import 'package:dumpster/features/home/status.dart';
import 'package:dumpster/i18n/strings.dart';
import 'package:dumpster/main.dart';
import 'package:dumpster/features/report/report_screen.dart' show TopicCard;
import 'package:dumpster/features/schedule/simple_schedule.dart';
import 'package:dumpster/ui/progress_bar.dart';
import 'package:dumpster/widgets/capsule_tab_bar.dart';
import 'package:dumpster/widgets/eta_countdown.dart';
import 'package:dumpster/widgets/status_hero.dart';
import 'package:dumpster/widgets/skyline_backdrop.dart';
import 'package:dumpster/widgets/week_strip.dart';
import 'package:flutter/services.dart' show rootBundle;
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

void main() {
  test('Simple mode is off at first, is kept, and brings larger text and names on the bar', () {
    const plain = AppSettings();
    expect((plain.simpleMode, plain.appTextScale, plain.showNavLabels), (false, 1, false));
    final simple = AppSettings.fromJson(plain.copyWith(simpleMode: true).toJson());
    expect((simple.simpleMode, simple.appTextScale, simple.showNavLabels), (true, 1.15, true));
  });

  test('the rows on Home follow the day: the most useful one first', () {
    const track = AppAction.goTrack, days = AppAction.goSchedule;
    const remind = AppAction.openReminders, missed = AppAction.startMissedReport;
    const photo = AppAction.photoReport, call = AppAction.callCouncil;
    expect(simpleActionOrder(CollectionState.approaching), [track, remind, days, missed, photo, call]);
    expect(simpleActionOrder(CollectionState.delayed), [track, remind, days, missed, photo, call]);
    expect(simpleActionOrder(CollectionState.scheduled), [remind, days, missed, photo, call]);
    expect(simpleActionOrder(CollectionState.completed), [missed, photo, days, remind, call]);
    expect(simpleActionOrder(CollectionState.cancelled), [days, remind, missed, photo, call]);
    expect(simpleActionOrder(CollectionState.none), [days, remind, missed, photo, call]);
    expect(simpleActionOrder(null), [days, remind, missed, photo, call]);
  });

  for (final code in Strings.supported) {
    testWidgets('the switch gives the short Home, and gives the full one back ($code, narrow, largest text)', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(960, 6000); // 320 wide, the narrowest phone; tall, so every row is built
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      rootBundle.clear();
      late ProviderContainer c;
      await tester.runAsync(() async {
        c = await bootstrap();
        await Strings.load(code);
        await c.read(tripSetupProvider.future);
        await c.read(todayPlanProvider.future);
      });
      String t(String key) => Strings.instance.t(key);
      c.read(sessionProvider.notifier)
        ..signIn()
        ..finishTour();
      c.read(simSettingsProvider.notifier).set(const SimSettings(scenario: SimScenario.approaching));
      c.read(settingsProvider.notifier).set(const AppSettings(textScale: 1.5));
      await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const App()));
      await settle(tester);
      await tester.pump(SplashScreen.hold);
      await settle(tester);
      expect(find.byType(SimpleActionsSection), findsNothing);
      expect(find.byType(SkylineBackdrop), findsWidgets);
      expect(tester.takeException(), isNull, reason: 'the full Home');

      final router = GoRouter.of(tester.element(find.byType(BottomTabs)));
      Future<void> flip() async {
        router.push('/profile/simple');
        await settle(tester);
        await tester.ensureVisible(find.text(t('simple.switch')));
        await tester.pump();
        await tester.tap(find.text(t('simple.switch')));
        await settle(tester);
        router.pop();
        await settle(tester);
      }

      await flip();
      expect(c.read(settingsProvider).simpleMode, isTrue);
      expect(find.byType(SimpleActionsSection), findsOneWidget);
      expect(find.byType(WeekStrip), findsNothing);
      expect(tester.takeException(), isNull);

      // The truck is on its way: it is a row on Home, and not on the bar. Without one, the row goes too.
      final bar = tester.widget<BottomTabs>(find.byType(BottomTabs));
      expect(bar.items.map((i) => i.id), ['home', 'schedule', 'report', 'profile']);
      expect(find.text(t('simple.track'), skipOffstage: false), findsOneWidget);
      // The full Home's card, larger and without buttons; in every state nothing runs off it.
      StatusHero card() => tester.widget<StatusHero>(find.byType(StatusHero));
      expect((card().large, card().showActions), (true, false));
      expect(find.byType(EtaCountdown), findsOneWidget);
      expect(find.byType(TripBar), findsOneWidget);
      for (final (i, scenario) in SimScenario.values.indexed) {
        final sim = c.read(simSettingsProvider);
        c.read(simSettingsProvider.notifier).set(sim.copyWith(scenario: scenario, run: i + 1));
        await settle(tester);
        await tester.pump(const Duration(seconds: 5));
        expect((card().large, card().showActions), (true, false), reason: scenario.name);
        expect(tester.takeException(), isNull, reason: scenario.name);
      }
      // Back to a state with no truck, where the row goes too.
      final sim = c.read(simSettingsProvider);
      c.read(simSettingsProvider.notifier).set(sim.copyWith(scenario: SimScenario.cancelled, run: 99));
      await settle(tester);
      expect(find.text(t('home.chip.cancelled')), findsWidgets);
      expect(find.text(t('simple.track'), skipOffstage: false), findsNothing);

      // Report: four large rows instead of the grid.
      router.go('/report');
      await settle(tester);
      expect(find.byType(TopicCard), findsNothing);
      expect(find.text(t('topic.dumping')), findsOneWidget);
      expect(find.text(t('topic.drain')), findsNothing);
      expect(tester.takeException(), isNull, reason: 'report');
      router.go('/home');
      await settle(tester);

      await tester.ensureVisible(find.text(t('simple.schedule')));
      await tester.pump();
      await tester.tap(find.text(t('simple.schedule')));
      await settle(tester);
      expect(router.state.uri.path, '/schedule');
      // Schedule: the next collections, no calendar.
      expect(find.byType(SimpleSchedule), findsOneWidget);
      expect(find.byType(WeekStrip), findsNothing);
      expect(find.text(t('simple.remindAll'), skipOffstage: false), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'schedule');

      router.go('/home');
      await settle(tester);
      await flip();
      expect(c.read(settingsProvider).simpleMode, isFalse);
      expect(find.byType(SimpleActionsSection), findsNothing);
      tester.takeException();

      await tester.pumpWidget(const SizedBox());
      c.dispose();
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(() => Strings.load('en'));
    });
  }
}
