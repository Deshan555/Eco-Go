import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart' show MaterialPageRoute, Scaffold;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../config/map_styles.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/routes_repository.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_input.dart';
import '../../ui/app_sheet.dart';
import '../../ui/app_text.dart';
import '../../ui/controls.dart';
import '../track/map_preview.dart';

/// A road counts as "near" a point when its line passes within this distance.
const _nearRoadM = 250.0;

/// Colombo District 1, for a map with nothing else to start from.
const districtCentre = LatLng(6.94, 79.86);

/// The name of the road nearest [point], or null when none is close.
Future<RouteSummary?> nearRoad(RoutesRepository repo, LatLng point) async {
  final near = (await repo.nearest(point, limit: 1)).firstOrNull;
  return near != null && near.distanceM <= _nearRoadM ? near.route : null;
}

/// A point on [road] to put the pin on: the middle of its surveyed line, else the middle of its bounds.
Future<LatLng?> roadPoint(RoutesRepository repo, RouteSummary road, {String? preferWard}) async {
  final ward = road.wards.contains(preferWard) ? preferWard : road.wards.firstOrNull;
  if (ward != null) {
    final g = await repo.geometry(ward, road.id);
    final line = g == null ? const <LatLng>[] : (g.path.isNotEmpty ? g.path : [for (final s in g.stops) s.position]);
    if (line.isNotEmpty) return line[line.length ~/ 2];
  }
  final b = road.bbox;
  return b == null ? null : LatLng((b.south + b.north) / 2, (b.west + b.east) / 2);
}

/// The map tiles to show, or '' where the map package can't keep its tile cache (widget tests).
String reportTileUrl(WidgetRef ref) {
  final cache = ref.watch(mapCacheSettingsProvider);
  if (cache.directory == null && !kIsWeb) return '';
  return mapTiles(ref.watch(settingsProvider.select((s) => s.mapStyle))).url;
}

// ---------------------------------------------------------------------------------------------
// The road list: a searchable dropdown with the service address first, then the ward's roads.

/// What was picked in the road list: a road, or (with [road] null) the service address.
typedef RoadChoice = ({RouteSummary? road});

/// Opens the road list. Returns null when it is dismissed.
Future<RoadChoice?> showRoadPicker(BuildContext context, {String? selectedRoadId, bool addressSelected = false}) =>
    showAppSheet<RoadChoice>(
      context,
      title: context.t('report.location.road.title'),
      tall: true,
      builder: (_) => _RoadPicker(selectedRoadId: selectedRoadId, addressSelected: addressSelected),
    );

/// Roads matching the query, or the roads of the user's ward when it is empty.
final _roadsProvider = FutureProvider.autoDispose.family<List<RouteSummary>, String>((ref, query) async {
  final repo = ref.watch(routesRepositoryProvider);
  if (query.trim().isNotEmpty) return repo.search(query, limit: 40);
  final roads = [...await repo.routesInWard(ref.watch(profileProvider.select((p) => p.wardCode)))];
  return roads..sort((a, b) => a.name.compareTo(b.name));
});

class _RoadPicker extends ConsumerStatefulWidget {
  const _RoadPicker({required this.selectedRoadId, required this.addressSelected});
  final String? selectedRoadId;
  final bool addressSelected;

  @override
  ConsumerState<_RoadPicker> createState() => _RoadPickerState();
}

class _RoadPickerState extends ConsumerState<_RoadPicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final results = ref.watch(_roadsProvider(_query));
    final roads = results.value ?? const <RouteSummary>[];
    final searching = _query.trim().isNotEmpty;
    final address = ref.watch(userRoadProvider).value?.name ?? '';
    void pick(RouteSummary? road) => Navigator.of(context).pop<RoadChoice>((road: road));
    return Padding(
      // Keep the list reachable above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s4, AppSpace.page, AppSpace.s8),
            child: AppInput(
              hint: context.t('report.location.road.hint'),
              action: TextInputAction.search,
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
          if (!searching) ...[
            SheetRow(
              title: context.t('report.location.address'),
              subtitle: address,
              icon: 'home',
              selected: widget.addressSelected,
              onTap: () => pick(null),
            ),
            _SectionLabel(context.t('report.location.road.ward')),
          ],
          if (results.isLoading && roads.isEmpty)
            const Padding(
              padding: EdgeInsets.all(AppSpace.s24),
              child: Center(child: AppIcon('search')),
            )
          else if (roads.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s12, AppSpace.page, AppSpace.s12),
              child: AppText(
                context.t('report.location.road.empty', {'query': _query.trim()}),
                style: AppType.support,
                color: AppColors.muted,
              ),
            )
          else
            for (final r in roads)
              SheetRow(title: r.name, icon: 'pin', selected: r.id == widget.selectedRoadId, onTap: () => pick(r)),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s12, AppSpace.page, AppSpace.s4),
    child: AppText(text, style: AppType.caption, color: AppColors.muted),
  );
}

// ---------------------------------------------------------------------------------------------
// The map: move it under a fixed pin, then use that spot.

/// The spot picked on the map, and the road nearest it (null when none is close).
typedef PinnedSpot = ({LatLng point, RouteSummary? road});

/// Opens the full-screen map at [start]. Returns null when it is closed without a choice.
Future<PinnedSpot?> pickOnMap(BuildContext context, {required LatLng start}) => Navigator.of(
  context,
  rootNavigator: true,
).push<PinnedSpot>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => PinMapScreen(start: start)));

class PinMapScreen extends ConsumerStatefulWidget {
  const PinMapScreen({super.key, required this.start});
  final LatLng start;

  @override
  ConsumerState<PinMapScreen> createState() => _PinMapScreenState();
}

class _PinMapScreenState extends ConsumerState<PinMapScreen> {
  final _map = PinMapController();
  late LatLng _centre = widget.start;
  RouteSummary? _road;
  bool _finding = true;
  Timer? _debounce;
  int _lookup = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_lookUp());
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  /// Called by the map on every move, possibly mid-frame: the road is looked up once it settles.
  void _moved(LatLng p, bool _) {
    _centre = p;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _lookUp);
    if (!_finding) {
      _finding = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  Future<void> _lookUp() async {
    final id = ++_lookup, at = _centre;
    RouteSummary? road;
    try {
      road = await nearRoad(ref.read(routesRepositoryProvider), at);
    } on Object {
      road = null;
    }
    if (!mounted || id != _lookup) return;
    setState(() {
      _road = road;
      _finding = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final tileUrl = reportTileUrl(ref);
    final top = MediaQuery.paddingOf(context).top, bottom = MediaQuery.paddingOf(context).bottom;
    final title = _finding
        ? context.t('report.location.map.finding')
        : (_road == null
              ? context.t('report.location.pinned')
              : context.t('report.location.near', {'road': _road!.name}));
    return Scaffold(
      backgroundColor: AppColors.mapBackground,
      body: Stack(
        children: [
          Positioned.fill(
            child: Semantics(
              label: context.t('report.location.map.a11y'),
              child: PinPickerMap(
                initial: widget.start,
                tileUrl: tileUrl,
                cache: ref.watch(mapCacheSettingsProvider),
                controller: _map,
                onMoved: _moved,
              ),
            ),
          ),
          const Positioned.fill(child: IgnorePointer(child: CentrePin())),
          Positioned(
            top: top + AppSpace.s12,
            left: AppSpace.page,
            right: AppSpace.page,
            child: Row(
              children: [
                CircleButton(
                  onTap: () => Navigator.of(context).pop(),
                  label: context.t('a11y.close'),
                  shadow: AppShadows.onMap,
                  child: const AppIcon('close'),
                ),
                const SizedBox(width: AppSpace.s10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s10),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      boxShadow: AppShadows.onMap,
                    ),
                    child: AppText(context.t('report.location.map.hint'), style: AppType.support),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            left: AppSpace.page,
            right: AppSpace.page,
            bottom: bottom + AppSpace.s12,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Container(
                  padding: const EdgeInsets.all(AppSpace.s16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    boxShadow: AppShadows.onMap,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          IconTile('pin', bg: AppColors.accentSoft),
                          const SizedBox(width: AppSpace.s12),
                          Expanded(
                            child: Semantics(
                              liveRegion: true,
                              child: AppText(
                                title,
                                style: AppType.rowTitle,
                                color: _finding ? AppColors.muted : AppColors.ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.s12),
                      AppButton(
                        label: context.t('report.location.map.use'),
                        onTap: _finding
                            ? null
                            : () => Navigator.of(context).pop<PinnedSpot>((point: _centre, road: _road)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The pin over the middle of a map: a disc on a short stem, its foot on the picked point.
class CentrePin extends StatelessWidget {
  const CentrePin({super.key, this.disc = 40, this.stem = 14});
  final double disc, stem;

  @override
  Widget build(BuildContext context) => Center(
    child: Transform.translate(
      offset: Offset(0, -(disc + stem) / 2),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: disc,
            height: disc,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.danger,
              shape: BoxShape.circle,
              border: Border.all(color: AppColors.raised, width: 2),
              boxShadow: AppShadows.pin,
            ),
            child: AppIcon('pin', size: disc / 2, color: AppColors.onLeaf),
          ),
          Container(width: 3, height: stem, color: AppColors.ink),
        ],
      ),
    ),
  );
}
