import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../config/app_config.dart' show TabSpec;
import '../data/live_trip.dart';
import '../data/providers.dart';
import '../data/stores/stores.dart' show Session, sessionProvider, settingsProvider;
import '../features/alerts/alerts_screen.dart';
import '../features/auth/auth_service.dart' show SignupDraft;
import '../features/auth/login_screen.dart';
import '../features/auth/onboarding_screen.dart';
import '../features/auth/otp_screen.dart';
import '../features/auth/signup_screen.dart';
import '../features/auth/splash_screen.dart';
import '../features/auth/terms_screen.dart';
import '../features/auth/welcome_screen.dart';
import '../features/debug/developer_screen.dart';
import '../features/debug/gallery_screen.dart';
import '../features/home/home_screen.dart';
import '../features/home/near_alert_screen.dart';
import '../features/home/providers.dart' show collectionStatusProvider, liveTripSyncProvider;
import '../features/profile/accessibility_screen.dart';
import '../features/profile/address_form_screen.dart';
import '../features/profile/address_search_screen.dart';
import '../features/profile/alert_settings_screen.dart';
import '../features/profile/details_screen.dart';
import '../features/profile/profile_screen.dart';
import '../features/profile/simple_mode_screen.dart';
import '../features/fleet/fleet_screen.dart';
import '../features/routes/route_screen.dart';
import '../features/routes/wards_screen.dart';
import '../features/report/report_detail_screen.dart';
import '../features/report/photo_report_screen.dart';
import '../features/report/report_flow_screen.dart';
import '../features/report/report_screen.dart';
import '../features/schedule/schedule_screen.dart';
import '../features/track/track_screen.dart';
import '../features/tour/app_tour.dart';
import '../i18n/strings.dart';
import '../theme/tokens.dart';
import '../widgets/capsule_tab_bar.dart';

import 'package:flutter/cupertino.dart' show CupertinoPage;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

/// Screens change with a fade and a slight upward slide (420 ms, the app's one curve).
/// Pushed screens keep the platform's own transition on iOS, which also keeps the back swipe.
/// Tab pages have no route animation: the shell fades them through itself (see [_TabLayer]).
/// With Reduce motion on, things appear in place.
Page<void> _screen(GoRouterState state, Widget child, {bool modal = false}) {
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    return CupertinoPage(key: state.pageKey, fullscreenDialog: modal, child: child);
  }
  return CustomTransitionPage(
    key: state.pageKey,
    fullscreenDialog: modal,
    child: child,
    transitionDuration: AppMotion.screen,
    reverseTransitionDuration: AppMotion.base,
    transitionsBuilder: (context, animation, secondary, child) {
      if (MediaQuery.disableAnimationsOf(context)) return child;
      final t = CurvedAnimation(parent: animation, curve: AppMotion.curve, reverseCurve: Curves.easeInCubic);
      // The page underneath steps back a little (up and smaller) while the new one rises over it, and
      // comes forward again on the way back, so the two move together.
      final under = CurvedAnimation(parent: secondary, curve: AppMotion.curve, reverseCurve: AppMotion.curve);
      return AnimatedBuilder(
        animation: under,
        child: FadeTransition(
          opacity: t,
          child: AnimatedBuilder(
            animation: t,
            child: child,
            builder: (context, child) =>
                Transform.translate(offset: Offset(0, AppMotion.screenRise * (1 - t.value)), child: child),
          ),
        ),
        builder: (context, child) => under.value == 0
            ? child!
            : Transform.translate(
                offset: Offset(0, -AppMotion.screenRise * 0.5 * under.value),
                child: Transform.scale(scale: 1 - 0.02 * under.value, child: child),
              ),
      );
    },
  );
}

final rootKey = GlobalKey<NavigatorState>();

const _tabScreens = <String, Widget>{
  '/home': HomeScreen(),
  '/track': TrackScreen(),
  '/schedule': ScheduleScreen(),
  '/report': ReportScreen(), // in the order of assets/config/tabs.json
  '/profile': ProfileScreen(),
};

/// Every launch starts at the splash screen, which moves on by itself.
/// [session] and [signup] are read on each navigation: anyone can see the splash, the
/// onboarding, the welcome, Sign in and Sign up; the code screen needs a number, the terms a confirmed
/// one, and everything else a signed-in session.
GoRouter buildRouter(Session Function() session, SignupDraft Function() signup) => GoRouter(
  navigatorKey: rootKey,
  initialLocation: '/splash',
  redirect: (context, state) {
    final path = state.matchedLocation, draft = signup();
    final open = switch (path) {
      '/splash' || '/onboarding' || '/welcome' || '/login' || '/signup' => true,
      '/otp' => draft.mobile != null,
      '/signup/terms' => session().signedIn || draft.verified,
      _ => session().signedIn,
    };
    return open ? null : '/welcome';
  },
  routes: [
    GoRoute(
      path: '/splash',
      pageBuilder: (context, state) => NoTransitionPage(key: state.pageKey, child: const SplashScreen()),
    ),
    GoRoute(path: '/welcome', pageBuilder: (context, state) => _screen(state, const WelcomeScreen())),
    GoRoute(path: '/login', pageBuilder: (context, state) => _screen(state, const LoginScreen())),
    GoRoute(path: '/otp', pageBuilder: (context, state) => _screen(state, const OtpScreen())),
    GoRoute(path: '/signup', pageBuilder: (context, state) => _screen(state, const SignupScreen())),
    GoRoute(path: '/onboarding', pageBuilder: (context, state) => _screen(state, const OnboardingScreen())),
    GoRoute(path: '/signup/terms', pageBuilder: (context, state) => _screen(state, const TermsScreen())),
    StatefulShellRoute(
      builder: (context, state, shell) => shell,
      // Keeps every visited tab alive and cross-fades between them.
      navigatorContainerBuilder: (context, shell, children) => TabShell(shell: shell, children: children),
      branches: [
        for (final e in _tabScreens.entries)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: e.key,
                pageBuilder: (context, state) => NoTransitionPage(key: state.pageKey, child: e.value),
                routes: [
                  if (e.key == '/profile') ...[
                    GoRoute(
                      path: 'address',
                      parentNavigatorKey: rootKey,
                      pageBuilder: (context, state) =>
                          _screen(state, AddressSearchScreen(first: state.uri.queryParameters['first'] == '1')),
                    ),
                    // Add or edit a saved place ("My places" on Home).
                    GoRoute(
                      path: 'addresses/edit',
                      parentNavigatorKey: rootKey,
                      pageBuilder: (context, state) =>
                          _screen(state, AddressFormScreen(id: state.uri.queryParameters['id'])),
                    ),
                    GoRoute(
                      path: 'developer',
                      parentNavigatorKey: rootKey,
                      pageBuilder: (context, state) => _screen(state, const DeveloperScreen()),
                    ),
                    GoRoute(
                      path: 'gallery',
                      parentNavigatorKey: rootKey,
                      pageBuilder: (context, state) => _screen(state, const GalleryScreen()),
                    ),
                    GoRoute(
                      path: 'details',
                      parentNavigatorKey: rootKey,
                      pageBuilder: (context, state) => _screen(state, const DetailsScreen()),
                    ),
                    GoRoute(
                      path: 'accessibility',
                      parentNavigatorKey: rootKey,
                      pageBuilder: (context, state) => _screen(state, const AccessibilityScreen()),
                    ),
                    GoRoute(
                      path: 'simple',
                      parentNavigatorKey: rootKey,
                      pageBuilder: (context, state) => _screen(state, const SimpleModeScreen()),
                    ),
                    GoRoute(
                      path: 'alerts',
                      parentNavigatorKey: rootKey,
                      pageBuilder: (context, state) => _screen(state, const AlertSettingsScreen()),
                    ),
                    GoRoute(
                      path: 'routes',
                      parentNavigatorKey: rootKey,
                      pageBuilder: (context, state) => _screen(state, const WardsScreen()),
                      routes: [
                        GoRoute(
                          path: ':id',
                          parentNavigatorKey: rootKey,
                          pageBuilder: (context, state) => _screen(
                            state,
                            RouteScreen(
                              routeId: state.pathParameters['id']!,
                              wardCode: state.uri.queryParameters['ward'] ?? '',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ],
          ),
      ],
    ),
    // Alerts opens from the bell at the top of Home: pushed, not a tab.
    GoRoute(
      path: '/alerts',
      parentNavigatorKey: rootKey,
      pageBuilder: (context, state) => _screen(state, const _Pushed(AlertsScreen())),
    ),
    // A new report opens over the tabs, from the Report tab and from Home, without switching tab.
    GoRoute(
      path: '/report/new',
      parentNavigatorKey: rootKey,
      pageBuilder: (context, state) =>
          _screen(state, ReportFlowScreen(topicId: state.uri.queryParameters['topic'] ?? 'missed'), modal: true),
    ),
    // Simple mode: a report from one photo.
    GoRoute(
      path: '/report/photo',
      parentNavigatorKey: rootKey,
      pageBuilder: (context, state) => _screen(state, const PhotoReportScreen(), modal: true),
    ),
    // Simple mode: the truck is near, on the whole screen.
    GoRoute(
      path: '/near',
      parentNavigatorKey: rootKey,
      pageBuilder: (context, state) => _screen(state, const NearAlertScreen(), modal: true),
    ),
    // One report in full: from My reports on the Report tab and on Home.
    GoRoute(
      path: '/report/view',
      parentNavigatorKey: rootKey,
      pageBuilder: (context, state) =>
          _screen(state, _Pushed(ReportDetailScreen(reportRef: state.uri.queryParameters['ref'] ?? ''))),
    ),
    // The map of every truck on the road: from Profile, and from Wards & routes.
    GoRoute(
      path: '/fleet',
      parentNavigatorKey: rootKey,
      pageBuilder: (context, state) => _screen(state, const _Pushed(FleetScreen())),
    ),
  ],
);

/// A screen written as a bare scroll view, given the page behind it when pushed on its own.
class _Pushed extends StatelessWidget {
  const _Pushed(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => Scaffold(backgroundColor: AppColors.bg, body: child);
}

/// The tabs on the bar, as indexes into [tabs]. Without a truck to follow (scheduled, passed,
/// cancelled or no collection) Track is not on the bar; it stays while it is the [current] tab, and
/// comes back once the truck is out.
List<int> shownTabs(List<TabSpec> tabs, {required bool hideTrack, required int current}) => [
  for (var i = 0; i < tabs.length; i++)
    if (!(hideTrack && tabs[i].id == 'track' && i != current)) i,
];

/// Whether this run of the app has asked for notification access yet.
bool _askedNotifications = false;

/// Whether this run of the app has opened the address screen for a new account yet.
bool _askedAddress = false;

/// Whether taps on notifications (alerts, the live trip card) open their screen yet.
bool _notificationTaps = false;

/// One key per tab id on the navigation bar's items, so the app tour can find them.
final _tabKeys = <String, GlobalKey>{};
GlobalKey _tabKey(String id) => _tabKeys.putIfAbsent(id, () => GlobalKey(debugLabel: 'tab:$id'));

class TabShell extends ConsumerWidget {
  const TabShell({super.key, required this.shell, required this.children});
  final StatefulNavigationShell shell;
  final List<Widget> children;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The live trip card on the lock screen follows today's collection while the app is signed in.
    ref.watch(liveTripSyncProvider);
    // A tapped alert or card opens its screen: Track, Home or the schedule.
    if (!_notificationTaps) {
      _notificationTaps = true;
      void go(String route) {
        final ctx = rootKey.currentContext;
        if (ctx != null) GoRouter.of(ctx).go(route);
      }

      ref.read(reminderSchedulerProvider).onOpen(go);
      ref.read(liveTripNotifierProvider).onOpen(go);
    }
    // Once the citizen is in the app (signed in, on the tabs), ask for notification access, so
    // truck and collection alerts can reach them. Android asks again on a later run while it is
    // still undecided, and stays quiet once it is refused for good; already allowed, nothing shows.
    // The first tour of the tabs runs first; the system's question waits until it ends.
    // A new account chooses its collection address first: the address screen opens over the tabs
    // (once a run), and the question and any tour wait until an address is chosen.
    final needsAddress = ref.watch(sessionProvider.select((s) => s.signedIn && s.addressPending));
    if (needsAddress && !_askedAddress) {
      _askedAddress = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.push('/profile/address?first=1');
      });
    }
    final touring = ref.watch(sessionProvider.select((s) => s.tourPending)) && !needsAddress;
    if (!_askedNotifications && !touring && !needsAddress) {
      _askedNotifications = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(reminderSchedulerProvider).ensurePermission());
    }
    final reduce = MediaQuery.disableAnimationsOf(context);
    final tabs = ref.watch(configProvider).tabs;
    final noTruck = ref.watch(collectionStatusProvider.select((s) => s.value?.state.truckOut == false));
    final simple = ref.watch(settingsProvider.select((s) => s.simpleMode)); // Track is a large row on Home instead
    final shown = shownTabs(
      tabs,
      hideTrack: (noTruck || simple) && !touring /* the tour shows every tab */,
      current: shell.currentIndex,
    );
    final scaffold = Scaffold(
      backgroundColor: AppColors.bg,
      extendBody: true, // the page shows around and behind the floating bar
      body: Stack(
        children: [
          for (var i = 0; i < children.length; i++)
            IgnorePointer(
              ignoring: i != shell.currentIndex,
              child: ExcludeSemantics(
                excluding: i != shell.currentIndex,
                child: _TabLayer(
                  active: i == shell.currentIndex,
                  reduce: reduce,
                  child: TickerMode(enabled: i == shell.currentIndex, child: children[i]),
                ),
              ),
            ),
        ],
      ),
      bottomNavigationBar: BottomTabs(
        items: [for (final i in shown) tabs[i]],
        index: shown.indexOf(shell.currentIndex),
        onTap: (j) => shell.goBranch(shown[j], initialLocation: shown[j] == shell.currentIndex),
        itemKeys: {for (final i in shown) tabs[i].id: _tabKey(tabs[i].id)},
      ),
    );
    return PopScope(
      // Android back: any other tab returns to Home first; Home leaves the app. During the tour,
      // back belongs to the tour.
      canPop: shell.currentIndex == 0 && !touring,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !touring) shell.goBranch(0);
      },
      // Always a stack, so the tabs keep their state as the tour comes and goes.
      child: Stack(
        fit: StackFit.expand,
        children: [
          scaffold,
          if (touring)
            // Over the Scaffold, so it needs its own Material for the text styles beneath it.
            Material(
              type: MaterialType.transparency,
              child: AppTour(
                start: shell.currentIndex,
                show: shell.goBranch,
                steps: [
                  const TourStep(id: 'welcome', branch: 0),
                  for (final i in shown)
                    if (Strings.instance.has('tour.${tabs[i].id}.title'))
                      TourStep(id: tabs[i].id, branch: i, target: _tabKey(tabs[i].id)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One tab's page in the stack. The page being left fades out quickly, in place;
/// the new one fades in with a slight upward slide.
class _TabLayer extends StatelessWidget {
  const _TabLayer({required this.active, required this.reduce, required this.child});
  final bool active, reduce;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(end: active ? 1 : 0),
    duration: reduce
        ? AppMotion.reduced
        : active
        ? AppMotion.screen
        : AppMotion.press,
    curve: AppMotion.curve,
    child: child,
    builder: (context, v, child) => v == 1
        ? child!
        : v == 0
        ? Opacity(opacity: 0, child: child)
        : Opacity(
            opacity: v,
            child: active
                ? Transform.translate(offset: Offset(0, AppMotion.screenRise * (1 - v)), child: child)
                : child,
          ),
  );
}
