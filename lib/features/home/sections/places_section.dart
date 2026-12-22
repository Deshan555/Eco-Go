import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/app_settings.dart';
import '../../../data/stores/stores.dart';
import '../../../i18n/strings.dart';
import '../../../theme/tokens.dart';
import '../../../theme/type.dart';
import '../../../ui/app_card.dart';
import '../../../ui/app_icon.dart';
import '../../../ui/app_text.dart';
import '../../../ui/motion.dart';
import '../../../ui/pressable.dart';
import '../../../ui/setting_row.dart';
import '../../../ui/toast.dart';

/// "My places": the citizen's collection addresses, the one in use first (marked with a small
/// green dot), then the way to add one. Home shows them as cards side by side; Profile
/// ([asList]) shows them as a standard section of setting rows. Tapping another place makes it the
/// address in use, so the schedule, tracking and alerts follow it. Tapping the place in use, or
/// holding any place, opens it to edit.
class PlacesSection extends ConsumerWidget {
  const PlacesSection({super.key, this.asList = false});

  /// Profile's look: a section title and a card of rows, like the other Profile sections.
  final bool asList;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final places = ref.watch(placesProvider);
    final saved = ref.watch(addressesProvider);
    final profile = ref.watch(profileProvider);
    final names = ref.watch(placeNamesProvider).value;
    final canAdd = saved.length < AddressesStore.max;

    void edit(SavedAddress a) => context.push('/profile/addresses/edit?id=${a.id}');
    void add() => context.push('/profile/addresses/edit');

    String title(SavedAddress a) => placeTitle(context, a);
    String line(SavedAddress a) => placeLine(a, names);

    void use(SavedAddress a) {
      if (!a.hasRoad) return edit(a); // an old place with no road: choose it first
      ref.read(profileProvider.notifier).useAddress(a);
      ToastHost.of(context).show(context.t('places.switched', {'name': title(a)}));
    }

    // Changes when a place is added, removed or renamed, or another one is put in use: the list then
    // cross-fades to its new order and size instead of jumping.
    final order = ValueKey(
      [for (final p in places) '${p.id}:${p.label}:${p.houseNo}:${p.roadId}:${isInUse(p, profile)}'].join('|'),
    );

    if (asList) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionLabel(context.t('home.places')),
          const SizedBox(height: AppSpace.sectionBottom),
          FluidSwitcher(
            child: SettingsCard(
              key: order,
              children: [
                for (final (i, p) in places.indexed)
                  _Held(
                    inUse: isInUse(p, profile),
                    onLongPress: () => edit(p),
                    child: SettingRow(
                      icon: placeIcon(p),
                      title: title(p),
                      subtitle: p.hasRoad ? line(p) : '${line(p)}\n${context.t('places.needsRoad')}',
                      trailing: isInUse(p, profile) ? const _InUseDot() : null,
                      index: i,
                      onTap: () => isInUse(p, profile) ? edit(p) : use(p),
                    ),
                  ),
                if (canAdd)
                  SettingRow(
                    icon: 'plus',
                    title: context.t('home.places.add'),
                    subtitle: context.t('home.places.new.sub'),
                    onTap: add,
                  ),
              ],
            ),
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4),
          child: Row(
            children: [
              Expanded(
                child: Semantics(header: true, child: AppText(context.t('home.places'), style: AppType.sectionTitle)),
              ),
              if (canAdd)
                Expanded(
                  child: Pressable(
                    onTap: add,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: kHit),
                      child: Align(
                        alignment: Alignment.centerRight,
                        heightFactor: 1,
                        child: AppText(
                          context.t('home.places.add'),
                          style: AppType.rowValue,
                          color: AppColors.muted,
                          align: TextAlign.end,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s4),
        // Bleeds to the screen edge on the right, as a hint that it scrolls.
        FluidSwitcher(
          alignment: Alignment.topLeft,
          child: SingleChildScrollView(
            key: order,
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final p in places) ...[
                    _Held(
                      inUse: isInUse(p, profile),
                      onLongPress: () => edit(p),
                      child: _PlaceCard(
                        icon: placeIcon(p),
                        title: title(p),
                        body: line(p),
                        note: p.hasRoad ? null : context.t('places.needsRoad'),
                        inUse: isInUse(p, profile),
                        onTap: () => isInUse(p, profile) ? edit(p) : use(p),
                      ),
                    ),
                    const SizedBox(width: AppSpace.s12),
                  ],
                  if (canAdd)
                    _PlaceCard(
                      icon: 'plus',
                      title: context.t('home.places.new'),
                      body: context.t('home.places.new.sub'),
                      onTap: add,
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A place's name: its label, or "Home" for the address in use that was never saved as a place.
String placeTitle(BuildContext context, SavedAddress a) => a.label.isNotEmpty ? a.label : context.t('places.current');

/// "42 Mayfield Rd · Kotahena East"; the typed address of an old place that has no road.
String placeLine(SavedAddress a, ({Map<String, String> roads, Map<String, String> wards})? names) {
  if (!a.hasRoad) return a.address;
  final road = names?.roads[a.roadId] ?? '';
  final street = [a.houseNo, road].where((s) => s.isNotEmpty).join(' ');
  final ward = names?.wards[a.wardCode] ?? '';
  return [street, ward].where((s) => s.isNotEmpty).join(' · ');
}

/// House for "Home", briefcase for "Work", a pin for anything else.
String placeIcon(SavedAddress a) => switch (a.label.trim().toLowerCase()) {
  'home' || '' => 'home',
  'work' => 'briefcase',
  _ => 'pin',
};

/// A saved place: holding it opens it to edit. Tells screen readers which place is in use, since
/// the green dot is the only mark of it.
class _Held extends StatelessWidget {
  const _Held({required this.inUse, required this.onLongPress, required this.child});
  final bool inUse;
  final VoidCallback onLongPress;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    selected: inUse,
    value: inUse ? context.t('places.inUse') : null,
    onLongPressHint: context.t('addr.edit'),
    child: GestureDetector(onLongPress: onLongPress, child: child),
  );
}

/// The mark of the address in use: a small green dot.
class _InUseDot extends StatelessWidget {
  const _InUseDot();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(right: AppSpace.s10),
    child: PopIn(
      delay: AppMotion.press,
      child: Container(
        width: 10,
        height: 10,
        decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
      ),
    ),
  );
}

/// One place on Home: an icon disc with the name beside it and the in-use dot at the end, then the address.
class _PlaceCard extends StatelessWidget {
  const _PlaceCard({
    required this.icon,
    required this.title,
    required this.body,
    required this.onTap,
    this.note,
    this.inUse = false,
  });
  final String icon, title, body;
  final String? note; // why the place can't be used yet
  final bool inUse;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: Container(
      width: 236,
      constraints: const BoxConstraints(minHeight: 128),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.row)),
      child: Stack(
        children: [
          // The pin-and-map drawing, faint, in the bottom-right corner.
          const Positioned(
            right: -8,
            bottom: -10,
            width: 96,
            child: ExcludeSemantics(
              child: Opacity(
                opacity: 0.16,
                child: Image(image: AssetImage('assets/illustrations/place_pin.webp'), fit: BoxFit.fitWidth),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpace.s16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // The icon, the place's name beside it, and the in-use dot at the end.
                Row(
                  children: [
                    IconTile(icon, size: 36, iconSize: 18, bg: AppColors.glass),
                    const SizedBox(width: AppSpace.s10),
                    Expanded(child: AppText(title, style: AppType.rowTitle, maxLines: 1)),
                    if (inUse)
                      Padding(
                        padding: const EdgeInsets.only(left: AppSpace.s8),
                        child: PopIn(
                          delay: AppMotion.press,
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: const BoxDecoration(color: AppColors.accent, shape: BoxShape.circle),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpace.s10),
                Padding(
                  padding: const EdgeInsets.only(right: AppSpace.s24),
                  child: AppText(body, style: AppType.support, color: AppColors.muted, maxLines: 2),
                ),
                if (note != null)
                  Padding(
                    padding: const EdgeInsets.only(top: AppSpace.s4),
                    child: AppText(note!, style: AppType.caption, color: AppColors.danger, maxLines: 2),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
