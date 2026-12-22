import 'package:dumpster/app/startup.dart';
import 'package:dumpster/data/app_settings.dart';
import 'package:dumpster/data/providers.dart';
import 'package:dumpster/data/stores/stores.dart';
import 'package:dumpster/features/auth/splash_screen.dart';
import 'package:dumpster/features/home/providers.dart';
import 'package:dumpster/features/schedule/day_card.dart';
import 'package:dumpster/features/schedule/providers.dart';
import 'package:dumpster/features/schedule/schedule_screen.dart';
import 'package:dumpster/i18n/strings.dart';
import 'package:dumpster/lib_util/format.dart';
import 'package:dumpster/main.dart';
import 'package:dumpster/widgets/capsule_tab_bar.dart';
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
  for (final code in Strings.supported) {
    testWidgets('Schedule shows the whole month; the arrows and the days work ($code, narrow, largest text)', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(960, 6000); // 320 wide; tall, so everything is built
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
      c.read(sessionProvider.notifier)
        ..signIn()
        ..finishTour();
      c.read(settingsProvider.notifier).set(const AppSettings(textScale: 1.5));
      await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const App()));
      await settle(tester);
      await tester.pump(SplashScreen.hold);
      await settle(tester);
      final router = GoRouter.of(tester.element(find.byType(BottomTabs)));
      router.go('/schedule');
      await settle(tester);
      final strip = find.descendant(of: find.byType(ScheduleScreen), matching: find.byType(WeekStrip));
      // The week at first; Profile has the switch to the month.
      expect(strip, findsOneWidget);
      expect(find.byType(MonthGrid), findsNothing);
      expect(tester.takeException(), isNull, reason: 'week');
      final row = find.text(Strings.instance.t('profile.row.month'));
      Future<void> flip() async {
        router.go('/profile');
        await settle(tester);
        await tester.ensureVisible(row);
        await tester.pump();
        await tester.tap(row);
        await settle(tester);
        router.go('/schedule');
        await settle(tester);
      }

      await flip();
      expect(AppSettings.fromJson(c.read(settingsProvider).toJson()).monthSchedule, isTrue);
      expect(strip, findsNothing);

      final grid = find.byType(MonthGrid);
      Finder day(int d) => find.descendant(of: grid, matching: find.text('$d'));
      // Every day of the month once, and none of the months beside it.
      void whole(DateTime month) {
        final last = DateTime(month.year, month.month + 1, 0).day;
        for (var d = 1; d <= last; d++) {
          expect(day(d), findsOneWidget, reason: '$month: $d');
        }
        expect(day(last + 1), findsNothing);
        expect(find.text(formatMonth(month)), findsOneWidget);
        expect(tester.takeException(), isNull, reason: '$month');
      }

      final today = c.read(todayProvider);
      whole(today);
      expect(tester.widget<DayCard>(find.byType(DayCard)).day.date, today);

      final next = DateTime(today.year, today.month + 1);
      await tester.tap(find.bySemanticsLabel(Strings.instance.t('schedule.month.next')));
      await settle(tester);
      whole(next);
      await tester.tap(day(15));
      await settle(tester);
      expect(tester.widget<DayCard>(find.byType(DayCard)).day.date, DateTime(next.year, next.month, 15));

      // Back to this month: today again, and then the one before.
      final prev = find.bySemanticsLabel(Strings.instance.t('schedule.month.prev'));
      await tester.tap(prev);
      await settle(tester);
      expect(c.read(selectedDayProvider), isNull);
      whole(today);
      await tester.tap(prev);
      await settle(tester);
      whole(DateTime(today.year, today.month - 1));

      // Off again: this week, not the month left open.
      await flip();
      expect(find.byType(MonthGrid), findsNothing);
      expect(tester.widget<WeekStrip>(strip).days.map((d) => d.date), contains(today));

      await tester.pumpWidget(const SizedBox());
      c.dispose();
      await tester.pump(const Duration(seconds: 1));
      await tester.runAsync(() => Strings.load('en'));
    });
  }
}
