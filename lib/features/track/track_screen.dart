import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../config/map_styles.dart';
import '../../config/ward_colors.dart';
import '../../data/app_settings.dart';
import '../../data/stores/stores.dart';
import '../../data/providers.dart';
import '../../data/trips_repository.dart';
import '../../data/truck_source.dart';
import '../../i18n/strings.dart';
import '../../lib_util/geo.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_sheet.dart';
import '../../ui/app_text.dart';
import '../../ui/controls.dart';
import '../../ui/pressable.dart';
import '../../ui/states.dart';
import '../home/providers.dart';
import 'map_prefetch.dart';
import 'route_map.dart';
import 'trip_card.dart';
import 'trip_sheet.dart';

class TrackScreen extends ConsumerStatefulWidget {
  const TrackScreen({super.key});
  @override
  ConsumerState<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends ConsumerState<TrackScreen> with SingleTickerProviderStateMixin {
  final _truck = ValueNotifier(const LatLng(0, 0));
  final _moving = ValueNotifier(false); // the truck is driving, as the map sees it
  final _heading = ValueNotifier<double?>(
    null,
  ); // the road's direction where the truck is, when it is on the trip's roads
  late final _glide = AnimationController(vsync: this, duration: truckFixInterval)..addListener(_onGlide);
  LatLng? _from, _to;
  TripPlan? _plan; // the trip on screen
  double? _fromM, _toM; // the same glide as distances along the trip, when the truck is on its roads
  bool _follow = false;
  // The 3D map follows the truck: on opening Track and on turning 3D on, as soon as the truck is
  // placed. Moving the map, or turning following off, ends it until 3D is turned on again.
  bool _followIn3d = true;
  bool _sheetOpen = false; // the trip sheet is up; otherwise the trip card floats over the map
  TripPlan? _shownPlan; // the trip the map was last drawn for
  // After a new address, the map stays covered until both are true.
  bool _waitTruck = false; // its truck has not been placed yet
  bool _waitMap = false; // the new map has not drawn its ground yet
  Timer? _truckTimeout, _mapTimeout;

  /// A new address (or trip) has come in: forget the old truck glide, so its first position is
  /// placed at once instead of sliding along the new trip from distances on the old one, and
  /// cover the map until the truck is placed and the new map has drawn. Each wait gives up after
  /// a while: there may be no truck today, or no connection for the map.
  void _startResolving() {
    _waitTruck = _waitMap = true;
    _glide.stop();
    _from = _to = null;
    _fromM = _toM = null;
    _heading.value = null;
    _truckTimeout?.cancel();
    _mapTimeout?.cancel();
    _truckTimeout = Timer(const Duration(seconds: 3), _truckPlaced);
    _mapTimeout = Timer(const Duration(seconds: 8), _mapReady);
  }

  void _truckPlaced() {
    _truckTimeout?.cancel();
    if (mounted && _waitTruck) setState(() => _waitTruck = false);
  }

  void _mapReady() {
    _mapTimeout?.cancel();
    if (mounted && _waitMap) setState(() => _waitMap = false);
  }

  /// The truck moves a few pixels a second, so 30 steps a second look the same as the screen's 60 or
  /// 120, and the map is drawn again for each step while the camera follows.
  static const _glideStep = Duration(milliseconds: 32);
  Duration _glided = Duration.zero; // when in the glide the truck was last moved

  void _onGlide() {
    final now = _glide.lastElapsedDuration ?? Duration.zero;
    // A new glide starts from zero again; its end is always drawn.
    if (_glide.isAnimating && now >= _glided && now - _glided < _glideStep) return;
    _glided = now;
    final plan = _plan, fromM = _fromM, toM = _toM;
    if (plan != null && fromM != null && toM != null) {
      // Along the road, round its bends, not straight across the corner.
      final m = fromM + (toM - fromM) * _glide.value;
      _heading.value = _roadHeading(plan, m);
      _truck.value = plan.positionAt(m);
    } else if (_from != null && _to != null) {
      _heading.value = null;
      _truck.value = lerpLatLng(_from!, _to!, _glide.value);
    }
  }

  /// The way the road runs at [m] metres along the trip, measured over a few metres either side:
  /// the truck starts to turn as it comes to a corner and has turned as it leaves it.
  static double? _roadHeading(TripPlan plan, double m) {
    const reach = 6.0;
    final a = plan.positionAt(m - reach), b = plan.positionAt(m + reach);
    return metresBetween(a, b) < 1 ? null : bearingBetween(a, b);
  }

  /// Glides the marker to each new fix instead of jumping. [progress] is how far along the trip
  /// the fix is, 0 to 1; the glide follows the trip's roads when the fix lies on them.
  void _moveTo(LatLng next, {required double progress, required bool animate}) {
    final first = _to == null, plan = _plan;
    final nowM = _fromM != null && _toM != null ? _fromM! + (_toM! - _fromM!) * _glide.value : _toM;
    final atM = plan == null ? null : progress * plan.lengthM;
    final onRoad = atM != null && metresBetween(plan!.positionAt(atM), next) < 30;
    _from = first ? next : _truck.value;
    _to = next;
    _fromM = onRoad ? nowM : null;
    _toM = onRoad ? atM : null;
    if (first || !animate || metresBetween(_from!, next) > 400) {
      _glide.stop();
      _heading.value = onRoad ? _roadHeading(plan, atM) : null;
      _truck.value = next;
    } else {
      _glide.forward(from: 0);
    }
  }

  void _set(AppSettings Function(AppSettings) change) =>
      ref.read(settingsProvider.notifier).set(change(ref.read(settingsProvider)));

  /// The automatic camera sheet: off, or one of the ways the camera keeps up with the truck.
  Future<void> _pickCamera() async {
    final current = _follow ? ref.read(settingsProvider).autoCamera : null;
    final picked = await showAppSheet<(AutoCamera?,)>(
      context,
      title: context.t('track.camera'),
      builder: (context) {
        Widget row(AutoCamera? mode, String icon) {
          final key = 'track.camera.${mode?.name ?? 'off'}';
          return Pressable(
            onTap: () => Navigator.of(context).pop((mode,)),
            selected: mode == current,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: AppSpace.s12),
              child: Row(
                children: [
                  AppIcon(icon, color: AppColors.muted),
                  const SizedBox(width: AppSpace.s14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(context.t(key), style: AppType.rowTitle),
                        AppText(context.t('$key.sub'), style: AppType.support, color: AppColors.muted),
                      ],
                    ),
                  ),
                  if (mode == current) const AppIcon('check', size: AppSize.iconDense),
                ],
              ),
            ),
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, AppSpace.s8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              row(null, 'map'),
              row(AutoCamera.truck, 'locate'),
              row(AutoCamera.drive, 'north'),
              row(AutoCamera.trip, 'route'),
            ],
          ),
        );
      },
    );
    if (picked == null || !mounted) return;
    final mode = picked.$1;
    if (mode != null) _set((s) => s.copyWith(autoCamera: mode));
    _setFollow(mode != null);
  }

  /// Following turned on or off by hand: that choice stands, also in 3D.
  void _setFollow(bool on) => setState(() {
    _follow = on;
    _followIn3d = false;
  });

  @override
  void dispose() {
    _truckTimeout?.cancel();
    _mapTimeout?.cancel();
    _glide.dispose();
    _truck.dispose();
    _heading.dispose();
    _moving.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final setupAsync = ref.watch(tripSetupProvider);
    final setup = setupAsync.value;
    final fix = ref.watch(truckTrackProvider.select((t) => t.fix));
    final stale = ref.watch(collectionStatusProvider.select((s) => s.value?.stale ?? false));
    final delayed = tripDelayPath(ref.watch(collectionStatusProvider).value, setup);
    final top = MediaQuery.paddingOf(context).top;
    final map = map3d(ref.watch(settingsProvider.select((s) => s.mapStyle)));
    final tilted = ref.watch(settingsProvider.select((s) => s.map3d));
    final camera = ref.watch(settingsProvider.select((s) => s.autoCamera));

    ref.listen(truckTrackProvider.select((t) => t.fix), (_, next) {
      if (next != null) {
        _moveTo(next.position, progress: next.progress, animate: !MediaQuery.disableAnimationsOf(context));
        _truckPlaced();
      }
    });
    final next = setup?.plan;
    if (next != null && !identical(next, _shownPlan)) {
      if (_shownPlan != null) _startResolving();
      _shownPlan = next;
    }
    _plan = next;
    ref.watch(mapPrefetchProvider);
    if (_followIn3d && tilted && fix != null) {
      _follow = true;
      _followIn3d = false;
    }
    if (fix != null && _to == null) {
      _moveTo(fix.position, progress: fix.progress, animate: false);
      _waitTruck = false;
      _truckTimeout?.cancel();
    }
    // Working out the trip of a new address: the map is covered until it is ready.
    final resolving = (setupAsync.isLoading && setup != null) || _waitTruck || _waitMap;

    if (setupAsync.isLoading && setup == null) {
      return ColoredBox(
        color: AppColors.mapBackground,
        child: const Align(
          alignment: Alignment.bottomCenter,
          child: Skeleton(height: 420, radius: AppRadius.card),
        ),
      );
    }

    final plan = setup?.plan;
    final at = fix == null || plan == null ? 0.0 : fix.progress * plan.lengthM;
    final (passed, ahead) = plan?.split(at) ?? (const <LatLng>[], const <LatLng>[]);
    final home = setup != null && setup.tracked
        ? plan!.positionAt((setup.userStartM! + setup.userEndM!) / 2)
        : plan?.path.firstOrNull;

    return ColoredBox(
      color: AppColors.mapBackground,
      child: Stack(
        children: [
          if (plan != null)
            // The map stops where the sheet's peek begins, so its centre stays visible.
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              bottom: MediaQuery.sizeOf(context).height * TripSheet.peek - AppRadius.card,
              child: RepaintBoundary(
                child: RouteMap(
                  // A new trip gets a new map, framed on its own area, with nothing left from the last one.
                  key: ValueKey(plan),
                  onReady: _mapReady,
                  passed: fix == null ? const [] : passed,
                  ahead: fix == null ? plan.path : ahead,
                  delayed: delayed,
                  stops: plan.stops,
                  coverage: ref.watch(coverageProvider).value ?? const [],
                  roadNames: [
                    // An area in the survey ("Aluthmawatha (area)") is written by its name alone.
                    for (final road in plan.roads)
                      (
                        name: road.route.name.replaceFirst(RegExp(r'\s*\(area\)$'), ''),
                        line: plan.section(road.startM, road.endM),
                      ),
                  ],
                  // The ward's colour, as in the CMC stop viewer.
                  pathColor: wardColor(ref.watch(profileProvider.select((p) => p.wardCode))),
                  truck: _truck,
                  heading: _heading,
                  onMoving: (moving) => _moving.value = moving,
                  showTruck: fix != null,
                  home: home,
                  bottomInset: MediaQuery.sizeOf(context).height * (TripSheet.half - TripSheet.peek),
                  initialFocus: [if (fix != null) fix.position, ?home],
                  homeLabel: context.t('track.yourRoad'),
                  look: map,
                  cacheBytes: ref.watch(mapCacheSettingsProvider).maxBytes,
                  stale: stale,
                  tilted: tilted,
                  auto: _follow ? camera : null,
                  onTilt: () {
                    final on = !ref.read(settingsProvider).map3d;
                    _set((s) => s.copyWith(map3d: on));
                    // Turning 3D on also follows the truck, now or as soon as it is placed: the
                    // tilted view is made for riding along with it.
                    if (on) setState(() => _followIn3d = true);
                  },
                  onCameraOptions: _pickCamera,
                  topInset: top + AppSpace.s8 + 54 + 28,
                  onUserPan: () {
                    if (_follow || _followIn3d) _setFollow(false);
                  },
                ),
              ),
            ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            bottom: MediaQuery.sizeOf(context).height * TripSheet.peek - AppRadius.card,
            child: IgnorePointer(
              ignoring: !resolving,
              child: AnimatedOpacity(
                opacity: resolving ? 1 : 0,
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.base,
                child: const _Resolving(),
              ),
            ),
          ),
          Positioned(
            top: top + AppSpace.s8,
            left: AppSpace.page,
            right: AppSpace.page,
            child: _TopBar(dark: map.dark, follow: _follow, onFollow: () => _setFollow(!_follow)),
          ),
          Positioned(top: top + AppSpace.s8 + 54, right: AppSpace.page, child: _Attribution(map.credit)),
          // The trip card over the map; tapped, it opens the sheet, and closing the sheet brings it back.
          if (_sheetOpen)
            TripSheet(
              onClosed: () => setState(() => _sheetOpen = false),
              builder: (scroll) =>
                  TripSheetContent(scroll: scroll, follow: _follow, onFollow: () => _setFollow(!_follow)),
            ),
          Positioned(
            left: AppSpace.page,
            right: AppSpace.page,
            bottom: MediaQuery.paddingOf(context).bottom + AppSpace.s12,
            child: IgnorePointer(
              ignoring: _sheetOpen,
              child: AnimatedOpacity(
                opacity: _sheetOpen ? 0 : 1,
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.base,
                child: AnimatedSlide(
                  offset: _sheetOpen ? const Offset(0, 0.15) : Offset.zero,
                  duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.base,
                  curve: AppMotion.curve,
                  child: TripCard(moving: _moving, onOpen: () => setState(() => _sheetOpen = true)),
                ),
              ),
            ),
          ),
          // Android back closes the sheet first, while this tab is the one on screen.
          if (_sheetOpen)
            BackButtonListener(
              onBackButtonPressed: () async {
                if (!mounted || !TickerMode.valuesOf(context).enabled) return false;
                setState(() => _sheetOpen = false);
                return true;
              },
              child: const SizedBox.shrink(),
            ),
        ],
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar({required this.dark, required this.follow, required this.onFollow});
  final bool dark, follow;
  final VoidCallback onFollow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final address = ref.watch(addressLineProvider);
    return Row(
      children: [
        Expanded(
          child: Pressable(
            onTap: () => context.go('/home'),
            semanticLabel: context.t('a11y.backHome', {'address': address}),
            child: Container(
              height: AppSize.roundButton,
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s14),
              decoration: BoxDecoration(
                color: AppColors.mapGlass,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                boxShadow: AppShadows.onMap,
              ),
              child: Row(
                children: [
                  const AppIcon('pin', size: AppSize.iconDense, color: AppColors.onMap),
                  const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: AppText(address, style: AppType.rowValue, color: AppColors.onMap, maxLines: 1),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        CircleButton(
          onTap: onFollow,
          color: follow ? mapButtonOn(dark: dark) : AppColors.mapGlass,
          shadow: AppShadows.onMap,
          label: context.t(follow ? 'track.following' : 'track.follow'),
          child: AppIcon('locate', color: follow ? AppColors.raised : AppColors.onMap),
        ),
      ],
    );
  }
}

class _Attribution extends StatelessWidget {
  const _Attribution(this.credit);
  final String credit;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s2),
    decoration: BoxDecoration(color: AppColors.mapGlass, borderRadius: BorderRadius.circular(AppRadius.pill)),
    child: AppText(credit, style: AppType.micro, color: const Color(0xFF6C6D70)),
  );
}

/// Covers the map while the trip of a new address is worked out: the map's own ground colour,
/// with a pulsing route sign and a line of text where the trip will appear.
class _Resolving extends StatefulWidget {
  const _Resolving();
  @override
  State<_Resolving> createState() => _ResolvingState();
}

class _ResolvingState extends State<_Resolving> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    MediaQuery.disableAnimationsOf(context) ? _pulse.value = 1 : _pulse.repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: AppColors.mapBackground,
    child: Center(
      child: Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.page * 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FadeTransition(
                opacity: Tween(begin: 0.35, end: 1.0).animate(_pulse),
                child: Container(
                  width: 64,
                  height: 64,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppColors.mapGlass,
                    shape: BoxShape.circle,
                    boxShadow: AppShadows.onMap,
                  ),
                  child: const AppIcon('route', color: AppColors.truckPath),
                ),
              ),
              const SizedBox(height: AppSpace.s14),
              AppText(
                context.t('track.resolving'),
                style: AppType.rowTitle,
                color: AppColors.onMap,
                align: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.s4),
              AppText(
                context.t('track.resolving.sub'),
                style: AppType.support,
                color: const Color(0xFF6C6D70),
                align: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
