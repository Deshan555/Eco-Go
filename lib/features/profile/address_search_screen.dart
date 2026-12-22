import 'package:flutter/services.dart' show TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/app_settings.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_card.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_input.dart';
import '../../ui/app_scaffold.dart';
import '../../ui/app_text.dart';
import '../../ui/list_row.dart';
import '../../ui/pressable.dart';
import '../../ui/states.dart';
import '../../ui/toast.dart';
import '../home/sections/places_section.dart' show placeIcon, placeLine, placeTitle;
import '../nearby/providers.dart';

/// Roads whose name or ward matches the query. None are listed until something is typed or an area is chosen.
final _roadResultsProvider = FutureProvider.autoDispose.family<List<RouteSummary>, String>(
  (ref, query) => ref.watch(routesRepositoryProvider).search(query, limit: 60), // a whole ward's roads
);

final _wardNamesProvider = FutureProvider<Map<String, String>>(
  (ref) async => {for (final w in await ref.watch(routesRepositoryProvider).wards()) w.code: w.name},
);

/// Choosing the collection address (from Home's search bar, Profile and Alerts). First the
/// citizen's own places, to switch to with one tap, and "Use my current location"; typing searches
/// those places and then the council's roads. A new account has no places yet: it sees the areas
/// instead, and tapping one lists its roads.
class AddressSearchScreen extends ConsumerStatefulWidget {
  const AddressSearchScreen({super.key, this.first = false});

  /// Opened for a new account, right after Create account: a line says why. The tour of the tabs
  /// starts once an address is chosen here.
  final bool first;
  @override
  ConsumerState<AddressSearchScreen> createState() => _AddressSearchScreenState();
}

class _AddressSearchScreenState extends ConsumerState<AddressSearchScreen> {
  final _text = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// Fills the search: an area's name lists its roads; nothing goes back to the start.
  void _search(String text) {
    FocusManager.instance.primaryFocus?.unfocus();
    _text.text = text;
    setState(() => _query = text);
  }

  void _choose(RouteSummary road, {String? wardCode}) {
    final current = ref.read(profileProvider).wardCode;
    final ward = wardCode ?? (road.wards.contains(current) ? current : (road.wards.firstOrNull ?? current));
    ref.read(profileProvider.notifier).setAddress(wardCode: ward, roadId: road.id);
    ref.read(sessionProvider.notifier).addressChosen();
    ToastHost.of(context).show(context.t('address.changed', {'road': road.name}));
    context.pop();
  }

  /// A saved place becomes the address in use; one saved before places had roads opens to choose it.
  void _usePlace(SavedAddress a, {required bool inUse}) {
    if (!a.hasRoad) {
      context.push('/profile/addresses/edit?id=${a.id}');
      return;
    }
    if (!inUse) {
      ref.read(profileProvider.notifier).useAddress(a);
      ToastHost.of(context).show(context.t('places.switched', {'name': placeTitle(context, a)}));
    }
    ref.read(sessionProvider.notifier).addressChosen();
    context.pop();
  }

  /// Reads the phone's position once and makes the nearest collection route the address.
  /// Outside the covered area, or when the position can't be read, a note under the button explains.
  Future<void> _useGps() async {
    await ref.read(nearbyProvider.notifier).locate();
    if (!mounted) return;
    final nearby = ref.read(nearbyProvider);
    final nearest = nearby.nearest;
    if (nearby.phase == NearbyPhase.found && nearest != null) _choose(nearest.route, wardCode: nearest.ward.code);
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim();
    final profile = ref.watch(profileProvider);
    final names = ref.watch(placeNamesProvider).value;
    final canAdd = ref.watch(addressesProvider.select((l) => l.length)) < AddressesStore.max;
    final q = query.toLowerCase();
    final places = [
      // What is saved here before a new account chooses is not its own address.
      for (final p in widget.first ? const <SavedAddress>[] : ref.watch(placesProvider))
        if (q.isEmpty || '${placeTitle(context, p)} ${placeLine(p, names)}'.toLowerCase().contains(q)) p,
    ];

    final placeCards = [
      for (final p in places)
        _PlaceRow(
          place: p,
          title: placeTitle(context, p),
          line: placeLine(p, names),
          inUse: isInUse(p, profile),
          onTap: () => _usePlace(p, inUse: isInUse(p, profile)),
        ),
    ];

    return AppScaffold(
      title: context.t('address.title'),
      subtitle: widget.first ? context.t('address.first') : null,
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s4, AppSpace.page, AppSpace.s12),
            child: AppInput(
              hint: context.t(widget.first ? 'address.hint.first' : 'address.hint'),
              controller: _text,
              action: TextInputAction.search,
              onChanged: (v) => setState(() => _query = v),
              suffix: _query.isEmpty
                  ? null
                  : Pressable(
                      onTap: () => _search(''),
                      semanticLabel: context.t('address.clear'),
                      child: SizedBox(
                        width: kHit,
                        height: kHit,
                        child: Center(child: AppIcon('close', color: AppColors.muted)),
                      ),
                    ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                AppSpace.page,
                0,
                AppSpace.page,
                AppSpace.s24 + MediaQuery.paddingOf(context).bottom,
              ),
              children: query.isEmpty
                  ? [
                      _LocateButton(onLocate: _useGps),
                      if (widget.first) _Areas(onChoose: _search),
                      if (!widget.first && (placeCards.isNotEmpty || canAdd)) ...[
                        const SizedBox(height: AppSpace.s20),
                        SectionLabel(context.t('home.places')),
                        const SizedBox(height: AppSpace.sectionBottom),
                        ...placeCards,
                        if (canAdd)
                          _Card(
                            child: ListRow(
                              title: context.t('home.places.add'),
                              subtitle: context.t('home.places.new.sub'),
                              leading: const IconTile.row('plus'),
                              showChevron: false,
                              onTap: () => context.push('/profile/addresses/edit'),
                            ),
                          ),
                      ],
                    ]
                  : [
                      if (placeCards.isNotEmpty) ...[
                        SectionLabel(context.t('home.places')),
                        const SizedBox(height: AppSpace.sectionBottom),
                        ...placeCards,
                        const SizedBox(height: AppSpace.s12),
                      ],
                      _RoadResults(
                        query: query,
                        selected: widget.first ? '' : profile.roadId,
                        anyPlace: placeCards.isNotEmpty,
                        onChoose: _choose,
                      ),
                    ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The wards the council's roads are in, for someone who has not typed anything yet.
class _Areas extends ConsumerWidget {
  const _Areas({required this.onChoose});
  final ValueChanged<String> onChoose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = [...?ref.watch(_wardNamesProvider).value?.values]..sort();
    if (names.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSpace.s20),
        SectionLabel(context.t('address.areas')),
        const SizedBox(height: AppSpace.sectionBottom),
        for (final name in names)
          _Card(
            child: ListRow(title: name, leading: const IconTile.row('pin'), onTap: () => onChoose(name)),
          ),
      ],
    );
  }
}

/// Roads matching the search, under a "Roads" label.
class _RoadResults extends ConsumerWidget {
  const _RoadResults({required this.query, required this.selected, required this.anyPlace, required this.onChoose});
  final String query, selected;
  final bool anyPlace; // a place matched too: then no "nothing matches" when no road does
  final void Function(RouteSummary road) onChoose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final results = ref.watch(_roadResultsProvider(query));
    final wards = ref.watch(_wardNamesProvider).value ?? const {};
    final roads = results.value ?? const <RouteSummary>[];
    if (results.hasError) {
      return ErrorState(
        title: context.t('state.error.title'),
        body: context.t('state.error.body'),
        retryLabel: context.t('state.retry'),
        onRetry: () => ref.invalidate(_roadResultsProvider),
      );
    }
    if (results.isLoading && roads.isEmpty) return const Skeleton(height: 160);
    if (roads.isEmpty) {
      return anyPlace
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.only(top: AppSpace.s8),
              child: AppText(
                context.t('address.empty', {'query': query}),
                color: AppColors.muted,
                align: TextAlign.center,
              ),
            );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionLabel(context.t('address.roads')),
        const SizedBox(height: AppSpace.sectionBottom),
        for (final r in roads)
          _Card(
            child: ListRow(
              title: r.name,
              subtitle: () {
                final wardLine = r.wards.map((c) => wards[c] ?? c).join(' · ');
                return r.surveyed ? wardLine : '$wardLine\n${context.t('track.unavailable.road')}';
              }(),
              leading: IconTile.row(
                'pin',
                bg: r.surveyed ? AppColors.accentSoft : AppColors.chip,
                fg: r.surveyed ? AppColors.ink : AppColors.muted,
              ),
              showChevron: false,
              trailing: r.id == selected ? const AppIcon('check', color: AppColors.leaf) : null,
              onTap: () => onChoose(r),
            ),
          ),
      ],
    );
  }
}

/// One of the citizen's places, as a card: the one in use is green, with a check.
class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    required this.place,
    required this.title,
    required this.line,
    required this.inUse,
    required this.onTap,
  });
  final SavedAddress place;
  final String title, line;
  final bool inUse;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: inUse,
    value: inUse ? context.t('places.inUse') : null,
    child: _Card(
      color: inUse ? AppColors.accentSoft : null,
      child: ListRow(
        title: title,
        subtitle: place.hasRoad ? line : '$line\n${context.t('places.needsRoad')}'.trim(),
        leading: IconTile.row(placeIcon(place), bg: inUse ? AppColors.surface : AppColors.accentSoft),
        showChevron: false,
        trailing: inUse ? const AppIcon('check', color: AppColors.leaf) : null,
        onTap: onTap,
      ),
    ),
  );
}

class _Card extends StatelessWidget {
  const _Card({required this.child, this.color});
  final Widget child;
  final Color? color;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppSpace.cardGap),
    child: AppCard(padding: EdgeInsets.zero, color: color, child: child),
  );
}

/// "Use my current location": sets the address from GPS in one tap. Under it, why that didn't work.
class _LocateButton extends ConsumerWidget {
  const _LocateButton({required this.onLocate});
  final VoidCallback onLocate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phase = ref.watch(nearbyProvider.select((n) => n.phase));
    final locating = phase == NearbyPhase.locating;
    final note = switch (phase) {
      NearbyPhase.denied => 'nearby.denied',
      NearbyPhase.off => 'nearby.off',
      NearbyPhase.failed => 'nearby.failed',
      NearbyPhase.outside => 'nearby.outside',
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppButton(
          label: context.t(locating ? 'nearby.locating' : 'address.gps'),
          icon: 'locate',
          variant: ButtonVariant.soft,
          height: AppSize.segHeight,
          onTap: locating ? null : onLocate,
        ),
        if (note != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s8, AppSpace.s4, 0),
            child: Semantics(
              liveRegion: true,
              child: AppText(context.t(note), style: AppType.support, color: AppColors.muted),
            ),
          ),
      ],
    );
  }
}
