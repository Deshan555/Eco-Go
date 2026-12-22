import 'package:dumpster/features/profile/address_search_screen.dart';
import 'package:dumpster/app/router.dart' show rootKey;
import 'package:dumpster/app/startup.dart';
import 'package:dumpster/data/stores/stores.dart';
import 'package:dumpster/features/auth/auth_service.dart';
import 'package:dumpster/features/auth/onboarding_screen.dart';
import 'package:dumpster/features/auth/splash_screen.dart';
import 'package:dumpster/features/auth/terms_screen.dart' show termsParts;
import 'package:dumpster/features/home/providers.dart';
import 'package:dumpster/data/providers.dart';
import 'package:dumpster/i18n/strings.dart';
import 'package:dumpster/main.dart';
import 'package:dumpster/widgets/avatar.dart' show avatarId, femaleAvatars;
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 700));
}

void main() {
  test('mobile numbers and emails are checked', () {
    expect(normaliseMobile('0771234567'), '771234567');
    expect(normaliseMobile('+94 77 123 4567'), '771234567');
    expect(normaliseMobile('77 123 4567'), '771234567');
    expect(normaliseMobile('0112345678'), isNull);
    expect(normaliseMobile('77123'), isNull);
    expect(formatMobile('771234567'), '+94 77 123 4567');
    expect(validEmail('a@b.lk'), isTrue);
    expect(validEmail('a@b'), isFalse);
  });

  String path() => GoRouter.of(rootKey.currentContext!).state.matchedLocation;

  /// Starts the app on a fresh phone, leaves the splash and, unless [intro], skips the onboarding: on the
  /// welcome. [fresh] false opens it again on the same phone.
  Future<ProviderContainer> launch(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    bool intro = false,
    bool fresh = true,
  }) async {
    if (fresh) SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = size * 3;
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    // Files an earlier test loaded on its fake clock are cached, and would never arrive in this one.
    rootBundle.clear();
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
    expect(path(), fresh ? '/onboarding' : '/welcome');
    if (fresh && !intro) {
      await tester.tap(find.text('Skip').hitTestable());
      await settle(tester);
      expect(path(), '/welcome');
    }
    return container;
  }

  Future<void> close(WidgetTester tester, ProviderContainer container) async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text).last);
    await tester.pump(); // lay out at the new scroll position before tapping
    await tester.tap(find.text(text).hitTestable().last);
    await tester.pump(const Duration(milliseconds: 600)); // the demo service's wait
    await settle(tester);
  }

  Future<void> enterCode(WidgetTester tester, String code) async {
    await tester.enterText(find.byType(EditableText).hitTestable(), code);
    await tester.pump(const Duration(milliseconds: 600));
    await settle(tester);
  }

  testWidgets('sign up: details, code, terms, then Home', (tester) async {
    final container = await launch(tester);
    bool signedIn() => container.read(sessionProvider).signedIn;

    // The welcome's panel: Sign up and Sign in, each its own page, with back to the welcome.
    await tapText(tester, 'Sign up');
    expect(path(), '/signup');
    GoRouter.of(rootKey.currentContext!).pop();
    await settle(tester);
    expect(path(), '/welcome');
    await tapText(tester, 'Sign in');
    expect(path(), '/login');

    // Sign in: only a mobile number, and it is checked.
    expect(find.byType(EditableText), findsOneWidget);
    await tapText(tester, 'Send code');
    expect(find.text('Enter a mobile number like 77 123 4567.'), findsOneWidget);

    // Sign up, from Sign in and back: every field but the email is needed, and only then is a code sent.
    await tapText(tester, 'Sign up');
    expect(path(), '/signup');
    await tapText(tester, 'Sign in');
    expect(path(), '/login');
    GoRouter.of(rootKey.currentContext!).pop(); // they took each other's place: one step back
    await settle(tester);
    expect(path(), '/welcome');
    await tapText(tester, 'Sign up');
    expect(find.text('Step 1 of 2'), findsOneWidget);
    await tapText(tester, 'Sign up');
    for (final error in [
      'Enter your first name.',
      'Enter your last name.',
      'Enter a mobile number like 77 123 4567.',
    ]) {
      expect(find.text(error).hitTestable(), findsOneWidget);
    }
    expect(path(), '/signup');
    final inputs = find.byType(EditableText).hitTestable();
    expect(inputs, findsNWidgets(4));
    await tester.enterText(inputs.at(0), 'Kamala');
    await tester.enterText(inputs.at(1), 'Silva');
    await tester.enterText(inputs.at(2), '0712345678');
    await tester.enterText(inputs.at(3), 'kamala@'); // an email that is given is checked
    await tapText(tester, 'Sign up');
    expect(find.text('Check the email address.'), findsOneWidget);
    expect(path(), '/signup');
    await tester.enterText(find.byType(EditableText).at(3), 'kamala@example.lk');
    await tapText(tester, 'Sign up');
    expect(path(), '/otp');

    // The code: the number it went to, too short, wrong, a new one after the wait, then right.
    expect(find.text('We sent a 6-digit code to +94 71 234 5678.'), findsOneWidget);
    await tapText(tester, 'Confirm');
    expect(find.text('Enter all 6 digits.'), findsOneWidget);
    await enterCode(tester, '000000'); // the last digit sends it
    expect(find.text("That code isn't right. Try again."), findsOneWidget);
    expect(path(), '/otp');
    expect(find.text('Send a new code'), findsNothing);
    for (var i = 0; i < resendAfter.inSeconds; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tapText(tester, 'Send a new code');
    expect(find.text("That code isn't right. Try again."), findsNothing);
    expect(find.textContaining('New code in'), findsOneWidget);
    await enterCode(tester, DemoAuthService.code);

    // The terms: nothing is created until they are agreed to.
    expect(path(), '/signup/terms');
    for (final id in termsParts) {
      expect(find.text(Strings.instance.t('terms.$id.title')), findsOneWidget);
    }
    await tapText(tester, 'Agree and finish');
    expect(path(), '/signup/terms');
    expect(signedIn(), isFalse);
    expect(container.read(profileProvider).name, isNot('Kamala Silva'));
    await tapText(tester, Strings.instance.t('terms.agree'));
    await tapText(tester, 'Agree and finish');
    expect(signedIn(), isTrue);
    expect(container.read(profileProvider).name, 'Kamala Silva');
    expect(container.read(profileProvider).phone, '+94 71 234 5678');
    expect(container.read(profileProvider).email, 'kamala@example.lk');
    expect(container.read(signupProvider).mobile, isNull);
    // A first avatar that suits the name, there from the start.
    expect(femaleAvatars.map(avatarId), contains(container.read(profileProvider).picture));

    // A new account chooses its collection address first.
    expect(container.read(sessionProvider).addressPending, isTrue);
    expect(find.byType(AddressSearchScreen), findsOneWidget);
    expect(find.text(Strings.instance.t('address.first')), findsOneWidget);
    // It has no address yet: areas are suggested, not whatever was saved here before.
    expect(find.text('My places'), findsNothing);
    expect(container.read(profileProvider).houseNo, isEmpty);
    await tapText(tester, 'Mattakkuliya');
    expect(find.text('Church Rd').hitTestable(), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Clear the search'));
    await settle(tester);
    expect(find.text('Or choose your area'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'Aluthmawatha Road');
    await settle(tester);
    await tester.tap(find.text('Aluthmawatha Rd').hitTestable().last);
    await settle(tester);
    expect(container.read(profileProvider).roadId, 'RD0020');
    expect(container.read(sessionProvider).addressPending, isFalse);
    expect(find.byType(AddressSearchScreen), findsNothing);

    // Then Home, usable: the onboarding was the tour, so no second one opens over the tabs.
    expect(container.read(sessionProvider).tourPending, isFalse);
    expect(find.text('Show me around'), findsNothing);
    expect(find.textContaining('Aluthmawatha Rd').hitTestable(), findsWidgets);
    await close(tester, container);
  });

  testWidgets('a number with an account goes from the code straight to Home', (tester) async {
    final container = await launch(tester);
    container.read(profileProvider.notifier).setIdentity(name: 'Kamala Silva', phone: '+94 71 234 5678');
    container.read(sessionProvider.notifier).finishTour(); // seen on this phone before
    await tapText(tester, 'Sign in');
    await tester.enterText(find.byType(EditableText), '71 234 5678');
    await tapText(tester, 'Send code');
    await enterCode(tester, DemoAuthService.code);
    expect(container.read(sessionProvider).signedIn, isTrue);
    expect(container.read(sessionProvider).addressPending, isFalse);
    expect(path(), '/home');
    expect(find.textContaining('Kamala'), findsWidgets);
    await close(tester, container);
  });

  testWidgets('the demo account is behind the three dots on Sign in', (tester) async {
    final container = await launch(tester);
    container.read(sessionProvider.notifier).finishTour();
    await tapText(tester, 'Sign in');
    expect(find.text('Use the demo account'), findsNothing);
    await tester.tap(find.bySemanticsLabel('More options'));
    await settle(tester);
    await tapText(tester, 'Use the demo account');
    expect(container.read(sessionProvider).signedIn, isTrue);
    expect(path(), '/home');
    await close(tester, container);
  });

  testWidgets('signing in with a new number leads to the sign-up form, with no second code', (tester) async {
    final container = await launch(tester);
    await tapText(tester, 'Sign in');
    await tester.enterText(find.byType(EditableText), '0712345678');
    await tapText(tester, 'Send code');
    await enterCode(tester, DemoAuthService.code);
    expect(path(), '/signup');
    expect(find.text('+94 71 234 5678 has no account yet. Add your details to create one.'), findsOneWidget);
    expect(find.text('71 234 5678'), findsOneWidget); // filled in already
    final inputs = find.byType(EditableText).hitTestable();
    await tester.enterText(inputs.at(0), 'Kamala');
    await tester.enterText(inputs.at(1), 'Silva'); // no email
    await tapText(tester, 'Sign up');
    expect(path(), '/signup/terms');

    // Back, and another number: that one needs its own code.
    GoRouter.of(rootKey.currentContext!).pop();
    await settle(tester);
    await tester.enterText(find.byType(EditableText).hitTestable().at(2), '0777654321');
    await tapText(tester, 'Sign up');
    expect(path(), '/otp');
    expect(container.read(signupProvider).verified, isFalse);
    await close(tester, container);
  });

  testWidgets('signing up with a number that has an account signs in to it, unchanged', (tester) async {
    final container = await launch(tester);
    container.read(profileProvider.notifier).setIdentity(name: 'Nimal Perera', phone: '+94 71 234 5678');
    await tapText(tester, 'Sign up');
    final inputs = find.byType(EditableText).hitTestable();
    // No email.
    for (final (i, text) in ['Kamala', 'Silva', '0712345678'].indexed) {
      await tester.enterText(inputs.at(i), text);
    }
    await tapText(tester, 'Sign up');
    await enterCode(tester, DemoAuthService.code);
    expect(path(), '/home');
    expect(find.text("This number already has an account. You're signed in."), findsOneWidget);
    expect(container.read(profileProvider).name, 'Nimal Perera');
    await tester.pump(const Duration(seconds: 3)); // the message's own timer
    await close(tester, container);
  });

  testWidgets('a fresh install opens with the onboarding, once, before Sign up and Sign in', (tester) async {
    var container = await launch(tester, intro: true);
    for (final (n, _) in onboardingPages) {
      for (final part in ['title', 'body']) {
        expect(Strings.instance.has('onboard.$n.$part'), isTrue);
      }
    }
    // A swipe walks through the pages; only the last has a button. No language to choose: that is in Profile.
    expect(find.text('සිංහල'), findsNothing);
    expect(find.text('Skip').hitTestable(), findsOneWidget);
    expect(find.text('Continue').hitTestable(), findsNothing);
    for (var i = 1; i < onboardingPages.length; i++) {
      await tester.drag(find.byType(PageView), const Offset(-400, 0));
      await settle(tester);
    }
    expect(find.text('Skip').hitTestable(), findsNothing);
    expect(container.read(sessionProvider).introSeen, isFalse);
    await tapText(tester, 'Continue');
    expect(path(), '/welcome');
    await close(tester, container);

    // The next time the app opens, and after logging out: straight to Sign up and Sign in.
    container = await launch(tester, fresh: false);
    container.read(sessionProvider.notifier)
      ..signIn()
      ..signOut();
    expect(container.read(sessionProvider).introSeen, isTrue);
    await close(tester, container);
  });

  testWidgets('set-up is closed without a confirmed number', (tester) async {
    final container = await launch(tester);
    final router = GoRouter.of(rootKey.currentContext!);
    final signup = container.read(signupProvider.notifier);
    for (final to in ['/otp', '/signup/terms', '/home']) {
      router.go(to);
      await settle(tester);
      expect(path(), '/welcome', reason: to);
    }
    signup.start('712345678');
    router.go('/signup/terms'); // the code was sent, not confirmed
    await settle(tester);
    expect(path(), '/welcome');

    signup.verified();
    router.go('/signup/terms');
    await settle(tester);
    expect(path(), '/signup/terms');
    await close(tester, container);
  });

  // The narrowest phone, in every language: nothing overflows.
  for (final code in Strings.supported) {
    testWidgets('sign-in and account set-up fit a 320x568 screen in $code', (tester) async {
      final container = await launch(tester, size: const Size(320, 568));
      await tester.runAsync(() => Strings.load(code));
      container.read(profileProvider.notifier).setLocale(code);
      container.read(signupProvider.notifier)
        ..start('712345678')
        ..verified();
      for (final to in ['/welcome', '/login', '/otp', '/signup', '/signup/terms']) {
        GoRouter.of(rootKey.currentContext!).go(to);
        await settle(tester);
        expect(path(), to);
        expect(tester.takeException(), isNull, reason: to);
      }
      await close(tester, container);
      await tester.runAsync(() => Strings.load('en'));
    });
  }
}
