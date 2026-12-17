// A tour of every screen, in light and dark, for the screens board.
//
// It opens each screen in turn and prints `SHOT:<theme>-<name>` once the screen has settled; the
// script that runs it takes a screenshot of the phone at that moment (with `adb screencap`, so maps,
// which are platform views, are in the picture too). Run it with tool/screens.sh.
import 'package:dumpster/app/router.dart' show rootKey;
import 'package:dumpster/data/app_settings.dart';
import 'package:dumpster/data/providers.dart' show prefsProvider, simSettingsProvider;
import 'package:dumpster/data/simulated_truck_source.dart' show SimScenario;
import 'package:dumpster/features/auth/onboarding_screen.dart' show onboardingPages;
import 'package:dumpster/data/stores/stores.dart';
import 'package:dumpster/features/profile/picture_sheet.dart';
import 'package:dumpster/features/reminders/reminders_sheet.dart';
import 'package:dumpster/i18n/strings.dart';
import 'package:dumpster/features/track/trip_card.dart' show TripCard;
import 'package:dumpster/features/track/trip_sheet.dart' show TripSheetContent;
import 'package:dumpster/main.dart' as app;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

Future<void> wait(int ms) => Future<void>.delayed(Duration(milliseconds: ms));

/// Only these shots, comma separated (names without the theme), e.g. --dart-define=ONLY=tour-1,track;
/// empty: every shot.
const only = String.fromEnvironment('ONLY');
bool want(String name) => only.isEmpty || only.split(',').contains(name);

/// The app languages to go through, comma separated, e.g. --dart-define=LANGS=en,si,ta. English shots are
/// named `theme-screen`; the others `language-theme-screen`.
const langs = String.fromEnvironment('LANGS', defaultValue: 'en');
// The profile picture shown in every capture: a built-in avatar, the same one on every screen of the board.
const avatar = String.fromEnvironment('AVATAR', defaultValue: 'avatar:12');

/// Waits until [finder] finds something on screen (up to [ms]); whether it did.
Future<bool> waitFor(Finder finder, {int ms = 8000}) async {
  for (var t = 0; t < ms; t += 250) {
    if (finder.hitTestable().evaluate().isNotEmpty) return true;
    await wait(250);
  }
  return false;
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('screens tour', (tester) async {
    app.main();
    await wait(9000); // splash, then Home
    BuildContext ctx() => rootKey.currentContext!;
    final container = ProviderScope.containerOf(ctx(), listen: false);
    final before = container.read(settingsProvider);
    final reportRef = container.read(reportsProvider).firstOrNull?.ref ?? '';
    final placeId = container.read(addressesProvider).firstOrNull?.id ?? '';
    final localeBefore = container.read(profileProvider).locale;
    final pictureBefore = container.read(profileProvider).picture;
    // An avatar on the profile before any shot, so a fresh install does not show the blank picture.
    container.read(profileProvider.notifier).setPicture(avatar);

    // The screens need someone signed in. Keep the phone's session exactly as it is, sign in for
    // the run (without the address step or the tour in the way), and put it back at the end.
    final prefs = container.read(prefsProvider);
    final sessionBefore = prefs.getString(SessionStore.key);
    final session = container.read(sessionProvider.notifier);
    if (!container.read(sessionProvider).signedIn) session.signIn();
    session.addressChosen();
    if (container.read(sessionProvider).tourPending) session.finishTour();
    await wait(1500);
    var lang = 'en';

    Future<void> shot(String name, {int settle = 2500}) async {
      if (!want(name.substring(name.indexOf('-') + 1))) return;
      await wait(settle);
      // ignore: avoid_print
      print('SHOT:${lang == 'en' ? name : '$lang-$name'}');
      await wait(1800); // the screenshot is taken now
    }

    Future<void> go(String path) async {
      GoRouter.of(ctx()).go(path);
    }

    Future<void> scrollDown({double by = 900}) async {
      final list = find
          .byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.down)
          .hitTestable();
      if (list.evaluate().isEmpty) return;
      await tester.drag(list.first, Offset(0, -by));
    }

    for (final l in langs.split(',')) {
      lang = l;
      container.read(profileProvider.notifier).setLocale(l);
      await wait(2500); // the language's strings load and every screen rebuilds
      for (final dark in [false, true]) {
        final theme = dark ? 'dark' : 'light';
        container
            .read(settingsProvider.notifier)
            .set(before.copyWith(appearance: dark ? Appearance.dark : Appearance.light));
        await wait(1200);

        Future<void> page(String path, String name, {int settle = 2500}) async {
          if (!want(name)) return;
          await go(path);
          await shot('$theme-$name', settle: settle);
        }

        await page('/splash', 'splash', settle: 2000); // it moves on by itself after 5 s
        if (List.generate(onboardingPages.length, (i) => 'intro-${i + 1}').any(want)) {
          await go('/home'); // leave first, so the pages open fresh on page 1, not where the last pass ended
          await wait(800);
          await go('/onboarding');
          await wait(1500); // let the pages build, even when page 1 is not wanted
          // Back to page 1 whatever page the last pass left it on.
          for (var k = 1; k < onboardingPages.length; k++) {
            await tester.drag(find.byType(PageView).hitTestable().first, const Offset(260, 0));
            await wait(600);
          }
          for (var i = 1; i <= onboardingPages.length; i++) {
            if (i > 1) {
              await tester.drag(find.byType(PageView).hitTestable().first, const Offset(-260, 0));
              await wait(900); // the page settles before the next one
            }
            await shot('$theme-intro-$i', settle: i == 1 ? 2500 : 1500);
          }
        }
        await page('/login', 'login');
        await page('/signup', 'signup');
        if (want('home-more') && !want('home')) await go('/home');
        await page('/home', 'home');
        if (want('home-more')) await scrollDown();
        await shot('$theme-home-more', settle: 1500);
        await page('/track', 'track', settle: 8000);
        if (want('track-sheet') || want('track-sheet-full')) {
          if (!want('track')) {
            await go('/track');
            await wait(8000);
          }
          // The card is there while a trip is on; without one there is no sheet to show.
          if (await waitFor(find.byType(TripCard), ms: 5000)) {
            await tester.tap(find.byType(TripCard).hitTestable().first);
            await shot('$theme-track-sheet', settle: 2000); // the card opens into the sheet, half way up
            await tester.drag(find.byType(TripSheetContent).hitTestable().first, const Offset(0, -900));
            await shot('$theme-track-sheet-full', settle: 1800);
            // Close it again, so the Track tab is as it was.
            await tester.drag(find.byType(TripSheetContent).hitTestable().first, const Offset(0, 2200));
            await wait(1200);
          }
        }
        await page('/schedule', 'schedule');
        await page('/report', 'report');
        if (want('profile-more') && !want('profile')) {
          await go('/profile');
          await wait(1500); // built and settled, so the drag reaches the list
        }
        await page('/profile', 'profile');
        if (want('profile-more')) await scrollDown(by: 4000); // to the end: Developer options and the version
        await shot('$theme-profile-more', settle: 1500);
        await page('/alerts', 'alerts');
        await page('/report/new?topic=missed', 'report-new', settle: 4000);
        if (reportRef.isNotEmpty) await page('/report/view?ref=${Uri.encodeQueryComponent(reportRef)}', 'report-view');
        await page('/fleet', 'fleet', settle: 8000);
        await page('/profile/address', 'address-search');
        if (want('address-first')) {
          await go('/home'); // a fresh screen: the same route only changing its link would be reused
          await wait(800);
        }
        await page('/profile/address?first=1', 'address-first'); // as a new account first sees it
        await page('/profile/addresses/edit', 'place-new');
        if (placeId.isNotEmpty) await page('/profile/addresses/edit?id=$placeId', 'place-edit');
        await page('/profile/details', 'details');
        await page('/profile/accessibility', 'accessibility');
        await page('/profile/developer', 'developer');
        await page('/profile/alerts', 'alert-settings');
        await page('/profile/routes', 'wards', settle: 5000);
        await page('/profile/routes/RD0020?ward=ALM', 'route', settle: 5000);

        if (want('avatar')) {
          await go('/profile');
          await wait(1500);
          showPictureSheet(ctx());
          await shot('$theme-avatar');
          Navigator.of(ctx()).pop();
          await wait(800);
        }

        // The App tour (Profile → Help and support → App tour): the welcome, then one stop per tab.
        // Each stop is named by the title on its card, so a tab that is off the bar is simply missed.
        const stops = ['home', 'track', 'schedule', 'report', 'profile'];
        if (['welcome', ...stops].any((s) => want('apptour-$s'))) {
          final t = Strings.instance;
          await go('/home');
          await wait(2500);
          container.read(sessionProvider.notifier).startTour();
          final start = find.text(t.t('tour.start'));
          if (!await waitFor(start)) throw StateError('The App tour did not open');
          await shot('$theme-apptour-welcome', settle: 1000);
          await tester.tap(start.hitTestable().last);
          for (var i = 0; i < stops.length + 1; i++) {
            await wait(1500);
            final id = stops.where((s) => find.text(t.t('tour.$s.title')).evaluate().isNotEmpty).firstOrNull;
            if (id == null) break;
            await shot('$theme-apptour-$id', settle: id == 'track' ? 4000 : 1000);
            final done = find.text(t.t('tour.done')).hitTestable();
            if (done.evaluate().isNotEmpty) {
              await tester.tap(done.last);
              break;
            }
            final next = find.text(t.t('tour.next'));
            if (!await waitFor(next)) break;
            await tester.tap(next.hitTestable().last);
          }
          await wait(1200);
        }

        // Maps, once (English, light app): every map style on the Track, Live trucks and route maps,
        // the Track map seen from straight above, and the automatic camera's modes.
        const styles = [MapStyle.light, MapStyle.dark, MapStyle.streets, MapStyle.outdoors, MapStyle.satellite];
        final mapShots = [
          for (final st in styles) ...['map-${st.name}', 'fleet-${st.name}', 'route-${st.name}'],
          'map-2d',
          'map-camera-sheet',
          for (final c in AutoCamera.values) 'map-cam-${c.name}',
        ];
        if (!dark && lang == 'en' && mapShots.any(want)) {
          void look(AppSettings Function(AppSettings) change) =>
              container.read(settingsProvider.notifier).set(change(container.read(settingsProvider)));
          for (final st in styles) {
            if (!['map-${st.name}', 'fleet-${st.name}', 'route-${st.name}'].any(want)) continue;
            look((s) => s.copyWith(mapStyle: st, map3d: true));
            await page('/track', 'map-${st.name}', settle: 9000);
            await page('/fleet', 'fleet-${st.name}', settle: 8000);
            await page('/profile/routes/RD0020?ward=ALM', 'route-${st.name}', settle: 5000);
          }
          look((s) => s.copyWith(mapStyle: MapStyle.light, map3d: false));
          await page('/track', 'map-2d', settle: 8000);
          look((s) => s.copyWith(mapStyle: MapStyle.light, map3d: true));
          if (['map-camera-sheet', for (final c in AutoCamera.values) 'map-cam-${c.name}'].any(want)) {
            final t = Strings.instance;
            await go('/track');
            await wait(8000);
            final semantics = tester.ensureSemantics();
            final cameraButton = find.bySemanticsLabel(t.t('track.camera'));
            for (final (i, c) in AutoCamera.values.indexed) {
              if (!await waitFor(cameraButton, ms: 4000)) break;
              await tester.tap(cameraButton.hitTestable().first);
              if (i == 0) await shot('$theme-map-camera-sheet', settle: 1500);
              await wait(1200);
              await tester.tap(find.text(t.t('track.camera.${c.name}')).hitTestable().last);
              await shot('$theme-map-cam-${c.name}', settle: 7000); // the camera settles on the truck
            }
            semantics.dispose();
          }
        }

        // The live trip card in the notification shade and on the lock screen (English, light, once):
        // the truck is on its way in the demo, so the card is up while the app is signed in.
        if (!dark && lang == 'en' && (want('notif-shade') || want('notif-lock'))) {
          await go('/home');
          // A fresh demo trip with the truck on its way, so there is a card whatever the time of day.
          final sim = container.read(simSettingsProvider);
          container
              .read(simSettingsProvider.notifier)
              .set(sim.copyWith(scenario: SimScenario.approaching, stale: false, run: sim.run + 1));
          await wait(20000); // the card appears and follows the truck
          // ignore: avoid_print
          if (want('notif-shade')) print('SHADE:$theme-notif-shade');
          await wait(7000);
          // ignore: avoid_print
          if (want('notif-lock')) print('LOCK:$theme-notif-lock');
          await wait(9000);
        }

        if (want('reminders')) {
          await go('/home');
          await wait(1500);
          showRemindersSheet(ctx());
          await shot('$theme-reminders');
          Navigator.of(ctx()).pop();
          await wait(800);
        }
      }
    }

    // Leave the app as it was.
    container.read(settingsProvider.notifier).set(before);
    container.read(profileProvider.notifier).setLocale(localeBefore);
    container.read(profileProvider.notifier).setPicture(pictureBefore);
    // With --dart-define=RESET_SESSION=true, leave the app at first launch (nobody signed in) instead.
    if (sessionBefore == null || const bool.fromEnvironment('RESET_SESSION')) {
      await prefs.remove(SessionStore.key);
    } else {
      await prefs.setString(SessionStore.key, sessionBefore);
    }
    container.invalidate(sessionProvider);
    await go('/home');
    await wait(1500);
    // With --dart-define=END_ON_TOUR=true, start the App tour and leave it open: it is saved as pending,
    // so it shows again when the real app opens next.
    if (const bool.fromEnvironment('END_ON_TOUR')) {
      container.read(sessionProvider.notifier).startTour();
      await wait(1500);
    }
    // ignore: avoid_print
    print('SHOTS-DONE');
  }, timeout: const Timeout(Duration(minutes: 75)));
}
