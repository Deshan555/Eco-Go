import 'package:dumpster/features/profile/address_search_screen.dart';
import 'package:dumpster/app/startup.dart';
import 'package:dumpster/data/stores/stores.dart';
import 'package:dumpster/features/auth/auth_service.dart';
import 'package:dumpster/features/auth/onboarding_screen.dart';
import 'package:dumpster/features/auth/splash_screen.dart';
import 'package:dumpster/features/home/providers.dart';
import 'package:dumpster/data/providers.dart';
import 'package:dumpster/i18n/strings.dart';
import 'package:dumpster/main.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

void main() {
  test('mobile numbers, NICs and emails are checked', () {
    expect(normaliseMobile('0771234567'), '771234567');
    expect(normaliseMobile('+94 77 123 4567'), '771234567');
    expect(normaliseMobile('77 123 4567'), '771234567');
    expect(normaliseMobile('0112345678'), isNull);
    expect(normaliseMobile('77123'), isNull);
    expect(formatMobile('771234567'), '+94 77 123 4567');
    expect(validNic('901234567V'), isTrue);
    expect(validNic('199012345678'), isTrue);
    expect(validNic('12345'), isFalse);
    expect(validEmail('a@b.lk'), isTrue);
    expect(validEmail('a@b'), isFalse);
  });

  testWidgets('first launch: splash, the tour, then sign up and land on Home', (tester) async {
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
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const App()));
    await settle(tester);
    expect(find.text('CMC: Eco Track'), findsOneWidget);
    await tester.pump(SplashScreen.hold);
    await settle(tester);

    // The tour: every page has its strings; a swipe walks through them, and only the last page has
    // a button, Get started, which leaves.
    expect(onboardingPages.length, greaterThanOrEqualTo(4));
    final t = Strings.instance;
    for (final (n, _) in onboardingPages) {
      for (final part in ['title', 'body']) {
        expect(t.t('onboard.$n.$part'), isNot('onboard.$n.$part'));
      }
    }
    expect(find.text('Next'), findsNothing);
    expect(find.text('Skip').hitTestable(), findsOneWidget);
    expect(find.text('Get started').hitTestable(), findsNothing);
    for (var i = 1; i < onboardingPages.length; i++) {
      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await settle(tester);
    }
    expect(find.text('Skip').hitTestable(), findsNothing);
    await tester.tap(find.text('Get started').hitTestable());
    await settle(tester);
    expect(container.read(sessionProvider).onboarded, isTrue);

    // Log in: an empty form shows what is missing and goes nowhere.
    expect(find.text('Welcome back'), findsOneWidget);
    await tester.tap(find.text('Log in'));
    await settle(tester);
    expect(find.text('Enter a mobile number like 77 123 4567.'), findsOneWidget);
    expect(find.text('Enter your password.'), findsOneWidget);
    expect(container.read(sessionProvider).signedIn, isFalse);

    // Create account: a short password is refused, a full form logs in and fills the profile.
    await tester.tap(find.text('Create account'));
    await settle(tester);
    expect(find.text('Create your account'), findsOneWidget);
    final inputs = find.byType(EditableText);
    await tester.enterText(inputs.at(0), 'Kamala Silva');
    await tester.enterText(inputs.at(1), '0712345678');
    await tester.enterText(inputs.at(2), '199012345678');
    await tester.enterText(inputs.at(4), 'short');
    await tester.ensureVisible(find.text('Create account'));
    await tester.pump(); // lay out at the new scroll position before tapping
    await tester.tap(find.text('Create account'));
    await settle(tester);
    expect(find.text('Use at least 8 characters.'), findsOneWidget);
    expect(container.read(sessionProvider).signedIn, isFalse);

    await tester.enterText(inputs.at(4), 'long-enough');
    await tester.ensureVisible(find.text('Create account'));
    await tester.pump(); // lay out at the new scroll position before tapping
    await tester.tap(find.text('Create account'));
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(container.read(sessionProvider).signedIn, isTrue);
    expect(container.read(profileProvider).name, 'Kamala Silva');
    expect(container.read(profileProvider).phone, '+94 71 234 5678');

    // A new account chooses its collection address first; the tour waits for it.
    expect(container.read(sessionProvider).addressPending, isTrue);
    expect(find.byType(AddressSearchScreen), findsOneWidget);
    expect(find.text(Strings.instance.t('address.first')), findsOneWidget);
    expect(find.text("Hi Kamala, let's show you around"), findsNothing);
    await tester.enterText(find.byType(EditableText), 'Aluthmawatha Rd');
    await settle(tester);
    await tester.tap(find.text('Aluthmawatha Rd').hitTestable().last);
    await settle(tester);
    expect(container.read(profileProvider).roadId, 'RD0020');
    expect(container.read(sessionProvider).addressPending, isFalse);
    expect(find.byType(AddressSearchScreen), findsNothing);

    // Then the tour of the tabs (walked through step by step in tour_test.dart).
    // Not now puts it away for good; the system's notification question waits until then.
    expect(container.read(sessionProvider).tourPending, isTrue);
    expect(find.text("Hi Kamala, let's show you around"), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await settle(tester);
    expect(container.read(sessionProvider).tourPending, isFalse);
    expect(find.text('Show me around'), findsNothing);
    expect(find.textContaining('Aluthmawatha Rd').hitTestable(), findsWidgets); // back on Home, usable

    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  });
}
