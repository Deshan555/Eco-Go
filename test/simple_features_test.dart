import 'package:dumpster/app/startup.dart';
import 'package:dumpster/data/app_settings.dart';
import 'package:dumpster/data/dialer.dart';
import 'package:dumpster/data/providers.dart';
import 'package:dumpster/data/simulated_truck_source.dart';
import 'package:dumpster/data/speaker.dart';
import 'package:dumpster/data/stores/stores.dart';
import 'package:dumpster/features/auth/splash_screen.dart';
import 'package:dumpster/features/home/near_alert_screen.dart';
import 'package:dumpster/features/home/providers.dart';
import 'package:dumpster/features/report/photo_report_screen.dart';
import 'package:dumpster/i18n/strings.dart';
import 'package:dumpster/main.dart';
import 'package:dumpster/widgets/capsule_tab_bar.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeSpeaker implements Speaker {
  final said = <(String, String)>[];
  bool hasVoice = true;
  VoidCallback? done;
  @override
  Future<bool> speak(String text, String code, {required VoidCallback onDone}) async {
    said.add((text, code));
    done = onDone;
    return hasVoice;
  }

  @override
  Future<void> stop() async => done?.call();
}

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  for (final code in Strings.supported) {
    testWidgets('Simple mode reads aloud, calls, alerts and reports with a photo ($code, narrow, largest text)', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(960, 6000); // 320 wide; tall, so every row is built
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      rootBundle.clear();
      final speaker = FakeSpeaker(), dialled = <String>[];
      String? photo;
      late ProviderContainer base, c;
      await tester.runAsync(() async {
        base = await bootstrap();
        await Strings.load(code);
        c = ProviderContainer(
          overrides: [
            configProvider.overrideWithValue(base.read(configProvider)),
            prefsProvider.overrideWithValue(base.read(prefsProvider)),
            routesRepositoryProvider.overrideWithValue(base.read(routesRepositoryProvider)),
            speakerProvider.overrideWithValue(speaker),
            dialerProvider.overrideWithValue((n) async {
              dialled.add(n);
              return true;
            }),
            photoPickerProvider.overrideWithValue((_) async => photo),
          ],
        );
        await c.read(tripSetupProvider.future);
        await c.read(todayPlanProvider.future);
      });
      String t(String key, [Map<String, Object> p = const {}]) => Strings.instance.t(key, p);
      c.read(sessionProvider.notifier)
        ..signIn()
        ..finishTour();
      void play(SimScenario s) =>
          c.read(simSettingsProvider.notifier).set(SimSettings(scenario: s, run: c.read(simSettingsProvider).run + 1));
      play(SimScenario.cancelled);
      c.read(settingsProvider.notifier).set(const AppSettings(textScale: 1.5, simpleMode: true));
      await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const App()));
      await settle(tester);
      await tester.pump(SplashScreen.hold);
      await settle(tester);
      expect(tester.takeException(), isNull);
      final router = GoRouter.of(tester.element(find.byType(BottomTabs)));

      Future<void> tap(String label) async {
        await tester.ensureVisible(find.text(label).last);
        await tester.pump();
        await tester.tap(find.text(label).last);
        await settle(tester);
        expect(tester.takeException(), isNull, reason: label);
      }

      // Read aloud: in the app's language, the state in plain words; again stops it.
      await tap(t('simple.read'));
      expect(speaker.said.single.$1, startsWith(t('simple.card.cancelled')));
      expect(speaker.said.single.$1, isNot(contains('–')));
      expect(speaker.said.single.$2, code);
      expect(c.read(readAloudProvider), isTrue);
      await tap(t('simple.read.stop'));
      expect(c.read(readAloudProvider), isFalse);
      speaker.hasVoice = false;
      await tap(t('simple.read'));
      expect(find.text(t('simple.read.none')), findsOneWidget);
      expect(c.read(readAloudProvider), isFalse);

      // Call: the dialer, once there is a number.
      await tap(t('simple.call'));
      final number = c.read(configProvider).callNumber;
      expect(dialled, number.isEmpty ? isEmpty : [number]);
      if (number.isEmpty) expect(find.text(t('simple.call.none')), findsOneWidget);

      // A photo report: nothing to send without a photo; then one page and Send.
      final before = c.read(reportsProvider).length;
      await tap(t('simple.photo'));
      expect(router.state.uri.path, '/report/photo');
      expect(find.text(t('report.next.2')), findsNothing);
      photo = '/nowhere/photo.jpg';
      await tap(t('report.photo.camera'));
      await tap(t('topic.dumping'));
      await tap(t('report.next.2'));
      final report = c.read(reportsProvider).first;
      expect(c.read(reportsProvider), hasLength(before + 1));
      expect((report.topicId, report.photoPath, report.place), ('dumping', photo, 'Church Rd'));
      await tap(t('report.next.3'));
      expect(router.state.uri.path, '/home');

      // The truck comes near: the whole screen says so, on a phone-high screen too, and closes when it has been.
      tester.view.physicalSize = const Size(960, 1900);
      play(SimScenario.approaching);
      router.push('/profile/simple'); // also over another page
      await settle(tester);
      expect(find.byType(NearAlertScreen), findsNothing);
      for (var i = 0; i < 60 && find.byType(NearAlertScreen).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(seconds: 4));
      }
      await settle(tester);
      expect(find.byType(NearAlertScreen), findsOneWidget);
      expect(find.text(t('simple.near.ok')), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'near');
      for (var i = 0; i < 200 && find.text(t('simple.card.here')).evaluate().isEmpty; i++) {
        await tester.pump(const Duration(seconds: 4));
      }
      expect(find.text(t('simple.card.here')), findsOneWidget);
      play(SimScenario.completed);
      await settle(tester);
      await tester.pump(const Duration(seconds: 5));
      await settle(tester);
      expect(find.byType(NearAlertScreen), findsNothing);
      expect(router.state.uri.path, '/profile/simple');
      router.pop();
      await settle(tester);

      // The full app has no such screen.
      c.read(settingsProvider.notifier).set(const AppSettings());
      c.read(nearAlertProvider.notifier).fire(DateTime(2026));
      await settle(tester);
      expect(find.byType(NearAlertScreen), findsNothing);
      tester.takeException();

      await tester.pumpWidget(const SizedBox());
      c.dispose();
      base.dispose();
      await tester.pump(const Duration(seconds: 10));
      await tester.runAsync(() => Strings.load('en'));
    });
  }
}
