// A tour of every screen, state and popup, in light and dark and each language, for the screens board.
//
// It opens each screen in turn and asks tool/screens_capture.py, which runs on the computer, for a picture of
// the phone's screen (adb screencap, so maps, which are platform views, are in it too), and waits for the
// answer. Run it with tool/screens.sh.
//
// The app's clock is set for every state (clockProvider), so a collection day looks the same in every
// language: the truck is on its way at the same minute, whatever the time is outside.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dumpster/app/router.dart' show rootKey;
import 'package:dumpster/app/startup.dart' show bootstrap;
import 'package:dumpster/data/app_settings.dart';
import 'package:dumpster/data/models.dart';
import 'package:dumpster/data/providers.dart';
import 'package:dumpster/data/simulated_truck_source.dart' show SimScenario, SimSettings;
import 'package:dumpster/data/stores/stores.dart';
import 'package:dumpster/features/auth/auth_service.dart' show signupProvider;
import 'package:dumpster/features/auth/onboarding_screen.dart' show onboardingPages;
import 'package:dumpster/features/home/handover_sheet.dart';
import 'package:dumpster/features/profile/picture_sheet.dart';
import 'package:dumpster/features/reminders/reminders_sheet.dart';
import 'package:dumpster/features/report/photo_report_screen.dart' show photoPickerProvider;
import 'package:dumpster/features/track/trip_card.dart' show TripCard;
import 'package:dumpster/features/track/trip_sheet.dart' show TripSheetContent;
import 'package:dumpster/i18n/strings.dart';
import 'package:dumpster/main.dart' show App;
import 'package:flutter/services.dart' show SystemChannels, rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

Future<void> wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

/// Only these shots, comma separated (names without the theme), e.g. --dart-define=ONLY=intro-1,track;
/// empty: every shot.
const only = String.fromEnvironment('ONLY');
final _only = only.split(',').toSet();

/// Pictures an earlier run already took, by their full names (tool/screens.sh fills this in), so a run that
/// was cut short goes on from there.
const skip = String.fromEnvironment('SKIP');
final _skip = skip.split(',').toSet();

var lang = 'en', theme = 'light';
String fileName(String name) => lang == 'en' ? '$theme-$name' : '$lang-$theme-$name';
bool want(String name) => (only.isEmpty || _only.contains(name)) && !_skip.contains(fileName(name));

/// The app languages to go through. English shots are named `theme-screen`; the others `language-theme-screen`.
const langs = String.fromEnvironment('LANGS', defaultValue: 'en,si,ta');

/// Extra seconds before each map picture (`--dart-define=MAPWAIT=30`), for a slow connection.
const mapWait = int.fromEnvironment('MAPWAIT');

/// The day of the board: a Tuesday with an organic collection.
final day = DateTime(2026, 12, 22);

/// Where tool/screens_capture.py listens (adb reverse).
const port = 9911;

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('screens tour', (tester) async {
    // The app's clock: [clockAt] when it was last set, running on from there.
    var clockAt = day.add(const Duration(hours: 7, minutes: 10));
    final since = Stopwatch()..start();
    DateTime now() => clockAt.add(since.elapsed);
    void setClock(DateTime at) {
      clockAt = at;
      since.reset();
    }

    String? photo; // what the camera "takes": nothing, or a sample picture
    final container = await bootstrap(
      overrides: [clockProvider.overrideWithValue(now), photoPickerProvider.overrideWithValue((_) async => photo)],
    );
    runApp(UncontrolledProviderScope(container: container, child: const App()));
    await wait(8000); // splash, then the first page
    BuildContext ctx() => rootKey.currentContext!;

    final sample = File('${Directory.systemTemp.path}/sample.webp');
    final bytes = await rootBundle.load('assets/images/report/illustrations/three_bins.webp');
    await sample.writeAsBytes(bytes.buffer.asUint8List());

    // A signed-in citizen with a picture, two places and reports in every state.
    final session = container.read(sessionProvider.notifier)
      ..finishIntro()
      ..signIn()
      ..addressChosen()
      ..finishTour();
    container.read(profileProvider.notifier).setPicture('avatar:12');
    final config = container.read(configProvider);
    const places = ['Ferguson Rd', 'Aluthmawatha Rd', "St. Mary's Ln", 'Church Rd', 'Madampitiya Rd'];
    final seeded = container.read(reportsProvider); // the first-run report, which an alert is about
    final reports = [
      for (final (i, place) in places.indexed)
        Report(
          ref: 'CMC-D1-${24121 - i}',
          topicId: config.topics[i % config.topics.length].id,
          place: place,
          createdAt: day.add(const Duration(hours: 7)).subtract(Duration(days: i, hours: i * 3)),
          status: i,
        ),
    ];
    // The "truck is here" sheet opens by itself once a day; here it has its own shot.
    container.read(handoverProvider.notifier).markPrompted('2026-12-22');
    void resetReports() {
      final store = container.read(reportsProvider.notifier);
      store.clear();
      store.addAll([...reports, ...seeded]);
    }

    // The minutes that matter for the citizen's road, from the trip's own start time and speed.
    final setup = (await container.read(tripSetupProvider.future))!;
    final speed = container.read(truckSpeedProvider);
    DateTime reaches(double m) => setup.plan.startsOn(day).add(Duration(seconds: (m / speed).round()));
    final arrives = reaches(setup.userStartM!), leaves = reaches(setup.userEndM!);
    final onWay = arrives.subtract(const Duration(minutes: 11, seconds: 30));
    final near = arrives.subtract(const Duration(minutes: 3, seconds: 30));
    final here = arrives.add(leaves.difference(arrives) ~/ 3);
    final passed = leaves.add(const Duration(minutes: 12));
    final early = day.add(const Duration(hours: 6, minutes: 20));

    var run = 0;

    /// The app's clock at [at], and a fresh trip: by the clock, or as [scenario] of Developer tools has it.
    Future<void> state(DateTime at, {SimScenario scenario = SimScenario.clock, bool stale = false}) async {
      setClock(at);
      container.read(simSettingsProvider.notifier).set(SimSettings(scenario: scenario, stale: stale, run: ++run));
      await wait(500);
    }

    // The states of a collection day: when, and how the simulator plays it.
    final states = <String, Future<void> Function()>{
      'scheduled': () => state(early),
      'near': () => state(near),
      'here': () => state(here),
      'passed': () => state(passed),
      'delayed': () => state(onWay, scenario: SimScenario.delayed),
      'stale': () => state(onWay, stale: true),
      'cancelled': () => state(onWay, scenario: SimScenario.cancelled),
      'none': () => state(onWay, scenario: SimScenario.none),
    };

    /// Asks the computer for a picture ([kind] SHOT, SHADE or LOCK) and waits until it has it. A cable that
    /// drops for a moment is waited for.
    Future<void> capture(String kind, String name) async {
      final t = now();
      final time = '${'${t.hour}'.padLeft(2, '0')}${'${t.minute}'.padLeft(2, '0')}';
      for (var tries = 0; ; tries++) {
        try {
          final socket = await Socket.connect('127.0.0.1', port);
          socket.writeln('$kind ${fileName(name)} $time');
          await socket.flush();
          final answer = await utf8.decoder.bind(socket).join().timeout(const Duration(seconds: 40));
          socket.destroy();
          if (answer.trim() == 'ok') return;
        } on Object {
          if (tries >= 150) rethrow;
        }
        await wait(2000);
      }
    }

    Future<void> shot(String name, {int settle = 1500}) async {
      if (!want(name)) return;
      await wait(settle + (settle >= 4500 ? mapWait * 1000 : 0));
      await capture('SHOT', name);
    }

    Future<void> go(String path) async => GoRouter.of(ctx()).go(path);

    /// A group of shots: skipped when none of [names] is wanted; a failure is reported and the run goes on.
    Future<void> part(List<String> names, Future<void> Function() body) async {
      if (!names.any(want)) return;
      try {
        await body();
      } on Object catch (e) {
        // ignore: avoid_print
        print('SHOT-FAILED $lang $theme ${names.first}: ${'$e'.split('\n').first}');
        while (Navigator.of(ctx()).canPop()) {
          Navigator.of(ctx()).pop();
          await wait(500);
        }
      }
    }

    Future<void> page(String path, String name, {int settle = 1500}) => part([name], () async {
      await go(path);
      await shot(name, settle: settle);
    });

    Finder list() =>
        find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down).hitTestable();
    Future<void> scrollDown({double by = 900}) async {
      if (list().evaluate().isNotEmpty) await tester.drag(list().first, Offset(0, -by));
      await wait(900);
    }

    /// The page that is open, back at its top: tabs keep their place.
    Future<void> toTop() async {
      final at = list().evaluate().map((e) => (e as StatefulElement).state).whereType<ScrollableState>();
      for (final s in at) {
        s.position.jumpTo(0);
      }
      await wait(400);
    }

    Future<void> tapOn(Finder f, {int ms = 5000}) async {
      for (var t = 0; t < ms && f.hitTestable().evaluate().isEmpty; t += 250) {
        await wait(250);
      }
      await tester.tap(f.hitTestable().last);
    }

    Finder label(String key) => find.text(Strings.instance.t(key));

    /// A button with only an icon, by what a screen reader calls it. (Release builds have no semantics finder.)
    Finder button(String key) =>
        find.byWidgetPredicate((w) => w is Semantics && w.properties.label == Strings.instance.t(key));

    /// Opens the popup behind the row [key] of the page that is open, takes it, and closes it.
    Future<void> popup(String key, String name) => part([name], () async {
      final row = label(key);
      for (var i = 0; i < 14 && row.hitTestable().evaluate().isEmpty; i++) {
        await tester.drag(list().first, const Offset(0, -260));
        await wait(500);
      }
      await Scrollable.ensureVisible(row.evaluate().last, alignment: 0.4);
      await wait(500);
      await tapOn(row);
      await shot(name, settle: 1200);
      Navigator.of(ctx()).pop();
      await wait(600);
    });

    void look(AppSettings Function(AppSettings) change) =>
        container.read(settingsProvider.notifier).set(change(container.read(settingsProvider)));

    for (final l in langs.split(',')) {
      lang = l;
      container.read(profileProvider.notifier).setLocale(l);
      await wait(2000); // the language's strings load and every screen rebuilds
      final t = Strings.instance;
      container
          .read(addressesProvider.notifier)
          .put(
            SavedAddress(
              id: 'work',
              label: t.t('addr.quick.work'),
              address: '',
              houseNo: '18',
              wardCode: 'ALM',
              roadId: 'RD0020',
            ),
          );
      for (final dark in [false, true]) {
        theme = dark ? 'dark' : 'light';
        look((_) => AppSettings(appearance: dark ? Appearance.dark : Appearance.light));
        resetReports();
        await state(onWay);
        await wait(800);

        // ---- Getting started ----
        await page('/splash', 'splash', settle: 1800); // it moves on by itself after 5 s
        await part([for (var i = 1; i <= onboardingPages.length; i++) 'intro-$i'], () async {
          await go('/home'); // leave first, so the pages open fresh on page 1
          await wait(600);
          await go('/onboarding');
          await wait(1200);
          for (var k = 0; k < onboardingPages.length; k++) {
            await tester.drag(find.byType(PageView).hitTestable().first, const Offset(260, 0));
            await wait(450);
          }
          for (var i = 1; i <= onboardingPages.length; i++) {
            if (i > 1) {
              await tester.drag(find.byType(PageView).hitTestable().first, const Offset(-260, 0));
              await wait(500);
            }
            await shot('intro-$i', settle: 1200);
          }
        });
        await page('/welcome', 'welcome', settle: 2000);
        await page('/login', 'login', settle: 1800);
        await part(['login-more'], () async {
          await go('/login');
          await wait(1500);
          await tapOn(button('auth.more'));
          await shot('login-more', settle: 1200);
          Navigator.of(ctx()).pop();
          await wait(600);
        });
        await part(['otp'], () async {
          container.read(signupProvider.notifier).start('771234567'); // the code page needs a number
          await go('/otp');
          await wait(1500);
          await SystemChannels.textInput.invokeMethod<void>('TextInput.hide'); // the whole page, not the keyboard
          await shot('otp', settle: 900);
          await go('/home');
          await wait(600);
          container.read(signupProvider.notifier).clear();
        });
        await page('/signup', 'signup', settle: 1800);
        await page('/signup/terms', 'signup-terms', settle: 1800);
        await part(['address-first'], () async {
          await go('/home'); // a fresh screen: the same route only changing its link would be reused
          await wait(600);
          await go('/profile/address?first=1'); // as a new account first sees it
          await shot('address-first');
        });

        // ---- The App tour: the welcome, then one stop per tab ----
        const stops = ['home', 'track', 'schedule', 'report', 'profile'];
        await part(
          [
            for (final s in ['welcome', ...stops]) 'apptour-$s',
          ],
          () async {
            await state(onWay);
            await go('/home');
            await wait(1500);
            session.startTour();
            await wait(1000);
            await shot('apptour-welcome', settle: 1200);
            await tapOn(label('tour.start'));
            for (var i = 0; i <= stops.length; i++) {
              await wait(1100);
              final id = stops.where((s) => label('tour.$s.title').evaluate().isNotEmpty).firstOrNull;
              if (id == null) break;
              await shot('apptour-$id', settle: id == 'track' ? 4500 : 900);
              final done = label('tour.done').hitTestable();
              if (done.evaluate().isNotEmpty) {
                await tester.tap(done.last);
                break;
              }
              await tapOn(label('tour.next'));
            }
            await wait(1000);
          },
        );
        if (container.read(sessionProvider).tourPending) session.finishTour();

        // ---- Home, the truck on its way, then every other state ----
        await part(['home', 'home-more'], () async {
          await state(onWay);
          await go('/home');
          await wait(700);
          await toTop();
          await shot('home', settle: 1500);
          if (want('home-more')) {
            await wait(1200);
            await scrollDown();
            await shot('home-more', settle: 900);
          }
        });
        for (final MapEntry(key: s, value: play) in states.entries) {
          await part(['home-$s'], () async {
            await play();
            await go('/home');
            await wait(700);
            await toTop();
            await shot('home-$s', settle: 1600);
          });
        }
        await part(['reminders'], () async {
          await go('/home');
          await wait(900);
          unawaited(showRemindersSheet(ctx()));
          await shot('reminders');
          Navigator.of(ctx()).pop();
          await wait(600);
        });
        await part(['handover'], () async {
          await state(here);
          await go('/home');
          await wait(700);
          await toTop();
          unawaited(showHandoverSheet(ctx(), category: t.t('cat.org')));
          await shot('handover');
          Navigator.of(ctx()).pop();
          await wait(600);
        });

        // ---- Track, in every state ----
        await part(['track', 'track-sheet', 'track-sheet-full'], () async {
          await state(onWay);
          await go('/track');
          await shot('track', settle: 6500);
          if (!want('track-sheet') && !want('track-sheet-full')) return;
          await tapOn(find.byType(TripCard));
          await shot('track-sheet', settle: 1500); // the card opens into the sheet, half way up
          await tester.drag(find.byType(TripSheetContent).hitTestable().first, const Offset(0, -900));
          await shot('track-sheet-full', settle: 1400);
          await tester.drag(find.byType(TripSheetContent).hitTestable().first, const Offset(0, 2200));
          await wait(1000);
        });
        // Without a truck that day (cancelled, no collection) Track is not on the bar.
        for (final s in ['scheduled', 'near', 'here', 'passed', 'delayed', 'stale']) {
          await part(['track-$s'], () async {
            await states[s]!();
            await go('/track');
            await shot('track-$s', settle: 4500);
          });
        }
        await state(onWay);
        await page('/fleet', 'fleet', settle: 6000);

        // ---- Schedule: the week, the month, and other states ----
        await page('/schedule', 'schedule', settle: 1800);
        await part(['schedule-month'], () async {
          look((s) => s.copyWith(monthSchedule: true));
          await go('/home');
          await wait(500);
          await go('/schedule');
          await shot('schedule-month', settle: 1800);
          look((s) => s.copyWith(monthSchedule: false));
        });
        for (final s in ['passed', 'delayed', 'cancelled', 'none']) {
          await part(['schedule-$s'], () async {
            await go('/home');
            await states[s]!();
            await go('/schedule');
            await shot('schedule-$s', settle: 1800);
          });
        }
        await state(onWay);

        // ---- Report: the list, a new report from start to end, and one report in each state ----
        await page('/report', 'report', settle: 1800);
        await part(['report-new', 'report-photo', 'report-road', 'report-review', 'report-sent'], () async {
          await go('/report/new?topic=missed');
          await shot('report-new', settle: 4500);
          if (want('report-photo')) {
            await wait(800);
            await tapOn(label('report.photo.add'));
            await shot('report-photo', settle: 1200);
            Navigator.of(ctx()).pop();
            await wait(600);
          }
          if (want('report-road')) {
            await wait(800);
            await Scrollable.ensureVisible(label('report.location.fromAddress').evaluate().last, alignment: 0.6);
            await wait(500);
            await tapOn(label('report.location.fromAddress'));
            await shot('report-road', settle: 1400);
            Navigator.of(ctx()).pop();
            await wait(600);
          }
          if (!want('report-review') && !want('report-sent')) return;
          await wait(800);
          await tapOn(label('report.next.1'));
          await shot('report-review');
          await wait(600);
          await tapOn(label('report.next.2'));
          await shot('report-sent', settle: 2200);
          resetReports();
        });
        await part(['report-other'], () async {
          await go('/report');
          await wait(600);
          await go('/report/new?topic=roadside');
          await shot('report-other', settle: 4000);
        });
        for (final (i, id) in ['submitted', 'received', 'assigned', 'progress', 'view'].indexed) {
          await part(['report-$id'], () async {
            await go('/report'); // a fresh page for each report
            await wait(500);
            await go('/report/view?ref=${Uri.encodeQueryComponent(reports[i].ref)}');
            await shot('report-$id', settle: 1800);
          });
        }

        // ---- Alerts ----
        await part(['alerts', 'alert-settings'], () async {
          // Later that morning, after the day's sample alerts, and without the reports sent above.
          container.read(jsonStoreProvider).write(LocalAlertsStore.key, const <Object>[]);
          container.invalidate(localAlertsProvider);
          await state(day.add(const Duration(hours: 8, minutes: 30)));
        });
        await page('/alerts', 'alerts');
        await page('/profile/alerts', 'alert-settings');
        await state(onWay);

        // ---- Profile, its pages and its popups ----
        await part(['profile', 'profile-app', 'profile-more'], () async {
          await go('/home');
          await wait(500);
          await go('/profile');
          await shot('profile', settle: 1800);
          if (want('profile-app')) {
            await wait(800);
            await scrollDown(by: 620);
            await shot('profile-app', settle: 700);
          }
          if (want('profile-more')) {
            await wait(800);
            await scrollDown(by: 4000); // to the end: Developer options and the version
            await shot('profile-more', settle: 900);
          }
        });
        const popups = {
          'profile.row.language': 'pop-language',
          'profile.row.appearance': 'pop-appearance',
          'profile.row.colour': 'pop-colour',
          'profile.row.font': 'pop-font',
          'profile.row.mapStyle': 'pop-map-style',
          'profile.row.privacy': 'pop-privacy',
          'profile.help': 'pop-help',
        };
        if (popups.values.any(want)) {
          await go('/profile');
          await wait(1200);
          for (final MapEntry(:key, :value) in popups.entries) {
            await popup(key, value);
          }
        }
        await part(['pop-logout'], () async {
          await go('/profile');
          await wait(1200);
          await tapOn(button('profile.signOut'));
          await shot('pop-logout', settle: 1200);
          Navigator.of(ctx()).pop();
          await wait(600);
        });
        await part(['avatar'], () async {
          await go('/profile');
          await wait(1000);
          unawaited(showPictureSheet(ctx()));
          await shot('avatar');
          Navigator.of(ctx()).pop();
          await wait(600);
        });
        await page('/profile/details', 'details');
        await page('/profile/accessibility', 'accessibility');
        await page('/profile/developer', 'developer');
        await page('/profile/address', 'address-search');
        await page('/profile/addresses/edit', 'place-new', settle: 2000);
        await go('/home'); // a fresh screen, as above
        await wait(500);
        await page('/profile/addresses/edit?id=work', 'place-edit', settle: 4000);
        await page('/profile/routes', 'wards', settle: 4000);
        await page('/profile/routes/RD0020?ward=ALM', 'route', settle: 4500);

        // ---- Colour style: pastel ----
        await part(['pastel-home', 'pastel-report', 'pastel-schedule'], () async {
          look((s) => s.copyWith(colourStyle: ColourStyle.pastel));
          await state(onWay);
          await wait(500);
          await page('/home', 'pastel-home', settle: 2200);
          await page('/schedule', 'pastel-schedule', settle: 1800);
          await page('/report', 'pastel-report', settle: 1800);
          look((s) => s.copyWith(colourStyle: ColourStyle.mono));
        });

        // ---- Simple mode ----
        look((s) => s.copyWith(simpleMode: true));
        await wait(600);
        await page('/profile/simple', 'simple-settings', settle: 1800);
        await part(['simple-home', 'simple-home-more'], () async {
          await state(onWay);
          await go('/home');
          await wait(700);
          await toTop();
          await shot('simple-home', settle: 1500);
          if (want('simple-home-more')) {
            await wait(800);
            await scrollDown(by: 1600);
            await shot('simple-home-more', settle: 900);
          }
        });
        for (final MapEntry(key: s, value: play) in states.entries) {
          await part(['simple-$s'], () async {
            await play();
            await go('/home');
            await wait(700);
            await toTop();
            await shot('simple-$s', settle: 1600);
          });
        }
        await part(['simple-near-alert'], () async {
          await state(arrives.subtract(const Duration(minutes: 9, seconds: 30)));
          await go('/home');
          await wait(1200);
          unawaited(GoRouter.of(ctx()).push<void>('/near'));
          await shot('simple-near-alert', settle: 2200);
          Navigator.of(ctx()).pop();
          await wait(600);
        });
        await state(onWay);
        await part(['simple-schedule', 'simple-schedule-more'], () async {
          await go('/schedule');
          await shot('simple-schedule', settle: 1800);
          if (want('simple-schedule-more')) {
            await wait(600);
            await scrollDown();
            await shot('simple-schedule-more', settle: 900);
          }
        });
        await page('/report', 'simple-report', settle: 1800);
        await part(['simple-photo', 'simple-photo-taken', 'simple-photo-sent'], () async {
          photo = null;
          await go('/report/photo');
          await shot('simple-photo', settle: 1800);
          await wait(600);
          photo = sample.path;
          await tapOn(label('report.photo.camera'));
          await shot('simple-photo-taken', settle: 1800);
          await wait(600);
          await tapOn(label('report.next.2'));
          await shot('simple-photo-sent', settle: 2200);
          photo = null;
          resetReports();
        });
        await page('/track', 'simple-track', settle: 5500);
        await page('/profile', 'simple-profile', settle: 1800);
        look((s) => s.copyWith(simpleMode: false));
        await wait(500);

        // ---- Maps, once (English, light app): every style, straight above, and the camera's modes ----
        const styles = [MapStyle.light, MapStyle.dark, MapStyle.streets, MapStyle.outdoors, MapStyle.satellite];
        if (!dark && lang == 'en') {
          for (final st in styles) {
            await part(['map-${st.name}', 'fleet-${st.name}', 'route-${st.name}'], () async {
              look((s) => s.copyWith(mapStyle: st, map3d: true));
              await state(onWay);
              await page('/track', 'map-${st.name}', settle: 8000);
              await page('/fleet', 'fleet-${st.name}', settle: 7000);
              await page('/profile/routes/RD0020?ward=ALM', 'route-${st.name}', settle: 8000);
            });
          }
          await part(['map-2d'], () async {
            look((s) => s.copyWith(mapStyle: MapStyle.light, map3d: false));
            await state(onWay);
            await page('/track', 'map-2d', settle: 7000);
          });
          await part(['map-camera-sheet', for (final c in AutoCamera.values) 'map-cam-${c.name}'], () async {
            look((s) => s.copyWith(mapStyle: MapStyle.light, map3d: true));
            await state(onWay);
            await go('/track');
            await wait(6000);
            for (final (i, c) in AutoCamera.values.indexed) {
              await tapOn(button('track.camera'));
              if (i == 0) await shot('map-camera-sheet', settle: 1200);
              await wait(900);
              await tapOn(label('track.camera.${c.name}'));
              await shot('map-cam-${c.name}', settle: 6500); // the camera settles on the truck
            }
          });
          look((_) => const AppSettings(appearance: Appearance.light));
        }

        // ---- The live trip card in the notification shade and on the lock screen, once per language. Only when
        // asked for with ONLY: other apps' notifications are in the picture too. ----
        if (!dark && only.isNotEmpty) {
          await part(['notif-shade', 'notif-lock'], () async {
            await go('/home');
            await state(onWay);
            await wait(6000); // the card appears
            if (want('notif-shade')) await capture('SHADE', 'notif-shade');
            if (want('notif-lock')) await capture('LOCK', 'notif-lock');
            await wait(1500);
          });
        }
        // ignore: avoid_print
        print('SHOTS $lang $theme done');
      }
    }
    // ignore: avoid_print
    print('SHOTS-DONE');
  }, timeout: const Timeout(Duration(minutes: 90)));
}
