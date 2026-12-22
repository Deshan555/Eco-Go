import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/router.dart';
import 'app/startup.dart';
import 'data/app_settings.dart';
import 'data/providers.dart';
import 'data/stores/stores.dart';
import 'features/auth/auth_service.dart' show signupProvider;
import 'features/debug/dev_bubble.dart';
import 'features/home/providers.dart' show nearAlertProvider, truckTrackProvider;
import 'features/reminders/reminders_sheet.dart' show scheduleEveningReminders;
import 'i18n/strings.dart';
import 'theme/tokens.dart';
import 'theme/type.dart';
import 'ui/toast.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  final container = await bootstrap();
  runApp(UncontrolledProviderScope(container: container, child: const App()));
}

class App extends ConsumerStatefulWidget {
  const App({super.key});
  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  late final _router = buildRouter(() => ref.read(sessionProvider), () => ref.read(signupProvider));
  Object? _applied;

  /// Rebuilds every widget, so colours and type read from globals are picked up without losing any state.
  static void _refresh(Element e) {
    e.markNeedsBuild();
    if (e is RenderObjectElement) e.renderObject.markNeedsPaint();
    e.visitChildren(_refresh);
  }

  /// A new language from Profile: loads its strings (unless the picker already did), rebuilds every
  /// widget in it without losing any state, and re-sends the evening reminders in it.
  Future<void> _switchLanguage(String code) async {
    if (Strings.instance.locale != code) await Strings.load(code);
    if (!mounted) return;
    setState(() {}); // MaterialApp's locale: the system's own texts and date pickers
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) (context as Element).visitChildren(_refresh);
    });
    try {
      await scheduleEveningReminders(
        scheduler: ref.read(reminderSchedulerProvider),
        schedule: ref.read(scheduleRepositoryProvider),
        wardCode: ref.read(profileProvider).wardCode,
        now: ref.read(clockProvider)(),
        settings: ref.read(remindersProvider),
      );
    } on Object catch (e) {
      debugPrint('Rescheduling reminders failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(profileProvider.select((p) => p.locale), (_, code) => _switchLanguage(code));
    final s = ref.watch(settingsProvider);
    // In Simple mode, the truck being near fills the screen, whatever page is open. Listened to here
    // because the pages under a pushed one are paused.
    final session = ref.watch(sessionProvider);
    if (s.simpleMode && session.signedIn && !session.tourPending && !session.addressPending) {
      ref.listen(truckTrackProvider, (_, _) {}); // keeps following the truck
      ref.listen(nearAlertProvider, (_, at) {
        if (at != null && _router.state.uri.path != '/near') unawaited(_router.push<void>('/near'));
      });
    }
    final media = MediaQueryData.fromView(View.of(context));
    final dark = switch (s.appearance) {
      Appearance.system => media.platformBrightness == Brightness.dark,
      Appearance.light => false,
      Appearance.dark => true,
    };
    final contrast = s.highContrast || media.highContrast;
    final base = dark ? AppPalette.night : AppPalette.light;
    final palette = contrast ? base.highContrast : base;

    final look = (palette, s.wideSpacing, s.colourStyle, s.showNavLabels, s.font);
    AppColors.palette = palette;
    AppLook.wideSpacing = s.wideSpacing;
    AppLook.haptics = s.haptics;
    AppLook.longToasts = s.longToasts;
    AppLook.pastel = s.colourStyle == ColourStyle.pastel;
    AppLook.navLabels = s.showNavLabels;
    AppLook.fontFamily = s.font.family;
    if (_applied != null && _applied != look) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) (context as Element).visitChildren(_refresh);
      });
    }
    _applied = look;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: AppColors.transparent,
        statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
        statusBarBrightness: dark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: palette.bg, // the page runs to the screen edge under the floating bar
        systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
      ),
      child: MaterialApp.router(
        routerConfig: _router,
        debugShowCheckedModeBanner: false,
        scrollBehavior: const _FluidScroll(),
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        locale: Locale(Strings.instance.locale),
        supportedLocales: [for (final c in Strings.supported) Locale(c)],
        theme: ThemeData(
          useMaterial3: true,
          brightness: dark ? Brightness.dark : Brightness.light,
          fontFamily: AppLook.fontFamily,
          scaffoldBackgroundColor: palette.bg,
          colorScheme: ColorScheme.fromSeed(
            seedColor: palette.ink,
            brightness: dark ? Brightness.dark : Brightness.light,
            primary: palette.ink,
            onPrimary: palette.onInk,
            surface: palette.surface,
            onSurface: palette.ink,
          ),
          textTheme: TextTheme(bodyMedium: AppType.body, titleLarge: AppType.pageTitle),
          splashFactory: NoSplash.splashFactory,
          highlightColor: AppColors.transparent,
        ),
        builder: (context, child) {
          final m = MediaQuery.of(context);
          // The phone's text size, capped so layouts hold, times the app's own text size.
          final system = m.textScaler.scale(100) / 100;
          return MediaQuery(
            data: m.copyWith(
              textScaler: TextScaler.linear(system.clamp(0.8, 1.3) * s.appTextScale),
              boldText: m.boldText || s.boldText,
              disableAnimations: m.disableAnimations || s.reduceMotion,
              highContrast: contrast,
            ),
            // One column at phone width, with letterbox around it on a wider screen.
            child: ColoredBox(
              color: AppColors.letterbox,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: AppSize.appMaxWidth),
                  // Toasts sit over the pages, outside any page's Material: this one gives them text styles.
                  child: Material(
                    type: MaterialType.transparency,
                    child: ToastHost(child: DevBubble(child: child!)),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Every scroll view rubber-bands at its ends and settles softly, on both platforms.
class _FluidScroll extends MaterialScrollBehavior {
  const _FluidScroll();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());

  @override
  Widget buildOverscrollIndicator(BuildContext context, Widget child, ScrollableDetails details) => child;
}
