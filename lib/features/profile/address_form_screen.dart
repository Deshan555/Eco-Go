import 'dart:async';

import 'package:flutter/material.dart' show InputBorder, InputDecoration, TextField;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../config/map_styles.dart';
import '../../data/app_settings.dart';
import '../../data/location.dart';
import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_scaffold.dart';
import '../../ui/app_sheet.dart';
import '../../ui/app_text.dart';
import '../../ui/pressable.dart';
import '../track/map_preview.dart';

/// A suggested place: a road from the route data, with the middle of its extent as its position.
typedef _Place = ({String id, List<String> wards, String name, String area, LatLng? point});

/// Add or edit one saved place, which is a collection address: a name, a road from the route data
/// (searched, or the nearest to the phone) and a house number. Saving the place in use also
/// changes the address the app follows. Validation runs on save.
class AddressFormScreen extends ConsumerStatefulWidget {
  const AddressFormScreen({super.key, this.id});
  final String? id; // null = a new address

  @override
  ConsumerState<AddressFormScreen> createState() => _AddressFormScreenState();
}

class _AddressFormScreenState extends ConsumerState<AddressFormScreen> {
  static const _quick = ['addr.quick.home', 'addr.quick.work', 'addr.quick.other'];

  // Includes the address in use when it was never saved (id [SavedAddress.currentId]).
  late final SavedAddress? _editing = ref.read(placesProvider).where((a) => a.id == widget.id).firstOrNull;
  late final bool _inUse = _editing != null && isInUse(_editing, ref.read(profileProvider));
  late final _name = TextEditingController(
    text: _editing != null && _editing.label.isEmpty ? Strings.instance.t('addr.quick.home') : _editing?.label ?? '',
  );
  late final _address = TextEditingController(text: _roadLine(_editing));
  late final _house = TextEditingController(text: _editing?.houseNo ?? '');
  late String? _roadId = _editing?.hasRoad ?? false ? _editing!.roadId : null;
  late String? _wardCode = _editing?.hasRoad ?? false ? _editing!.wardCode : null;
  final _addressFocus = FocusNode();
  late LatLng? _point = switch (_editing) {
    SavedAddress(:final lat?, :final lng?) => LatLng(lat, lng),
    _ => null,
  };

  List<_Place> _suggestions = const [];
  Timer? _debounce;
  int _search = 0; // only the latest search may show its result
  bool _searching = false, _locating = false, _nameError = false, _addressError = false;
  String? _locationError;

  /// "Church Rd, Mattakkuliya" for a place: as saved, or from the route data when it moved.
  String _roadLine(SavedAddress? a) {
    if (a == null) return '';
    if (a.address.isNotEmpty || !a.hasRoad) return a.address;
    final names = ref.read(placeNamesProvider).value;
    return [names?.roads[a.roadId] ?? '', names?.wards[a.wardCode] ?? ''].where((s) => s.isNotEmpty).join(', ');
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _name.dispose();
    _address.dispose();
    _house.dispose();
    _addressFocus.dispose();
    super.dispose();
  }

  void _onAddress(String text) {
    _debounce?.cancel();
    setState(() {
      _addressError = false;
      _roadId = _wardCode = null; // typed text is not a road until one is chosen
      if (text.trim().isEmpty) _point = null; // clearing the input removes the pin; typing more keeps it
      if (text.trim().length < 2) _suggestions = const [];
    });
    if (text.trim().length < 2) return;
    _debounce = Timer(const Duration(milliseconds: 200), () async {
      final mine = ++_search;
      setState(() => _searching = true);
      final repo = ref.read(routesRepositoryProvider);
      final wards = {for (final w in await repo.wards()) w.code: w.name};
      final roads = await repo.search(text.trim(), limit: 5);
      if (!mounted || mine != _search) return;
      setState(() {
        _searching = false;
        _suggestions = [
          for (final r in roads)
            (
              id: r.id,
              wards: r.wards,
              name: r.name,
              area: r.wards.map((c) => wards[c] ?? c).join(', '),
              point: r.bbox == null
                  ? null
                  : LatLng((r.bbox!.south + r.bbox!.north) / 2, (r.bbox!.west + r.bbox!.east) / 2),
            ),
        ];
      });
    });
  }

  void _choose(_Place p) {
    _search++;
    _address.text = p.area.isEmpty ? p.name : '${p.name}, ${p.area}';
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _suggestions = const [];
      _searching = false;
      _addressError = false;
      _point = p.point;
      // A road in two wards: the ward of the address in use when it is one of them.
      final ward = ref.read(profileProvider).wardCode;
      _roadId = p.id;
      _wardCode = p.wards.contains(ward) ? ward : p.wards.firstOrNull;
    });
  }

  /// Reads the phone's position once and fills the address with the nearest road.
  Future<void> _useLocation() async {
    setState(() {
      _locating = true;
      _locationError = null;
    });
    final result = await ref.read(locationServiceProvider).current(ask: true);
    String? error;
    if (result.status == LocationStatus.ok) {
      try {
        final near = (await ref.read(routesRepositoryProvider).nearest(result.position!, limit: 1)).firstOrNull;
        if (near == null) {
          error = 'addr.loc.failed';
        } else {
          _search++;
          _address.text = '${near.route.name}, ${near.ward.name}';
          _roadId = near.route.id;
          _wardCode = near.ward.code;
          _point = result.position;
          _suggestions = const [];
          _addressError = false;
        }
      } on Object {
        error = 'addr.loc.failed';
      }
    } else {
      error = switch (result.status) {
        LocationStatus.off => 'addr.loc.off',
        LocationStatus.denied => 'addr.loc.denied',
        _ => 'addr.loc.failed',
      };
    }
    if (mounted) {
      setState(() {
        _locating = false;
        _locationError = error;
      });
    }
  }

  void _save() {
    final name = _name.text.trim(), address = _address.text.trim();
    setState(() {
      _nameError = name.isEmpty;
      _addressError = _roadId == null || _wardCode == null;
    });
    if (_nameError || _addressError) return;
    final keep = _editing != null && _editing.id != SavedAddress.currentId;
    final place = SavedAddress(
      id: keep ? _editing.id : 'a${DateTime.now().microsecondsSinceEpoch}',
      label: name,
      address: address,
      houseNo: _house.text.trim(),
      wardCode: _wardCode!,
      roadId: _roadId!,
      lat: _point?.latitude,
      lng: _point?.longitude,
    );
    ref.read(addressesProvider.notifier).put(place);
    // The place in use stays in use with its new details; with no address yet, the first place is it.
    final profile = ref.read(profileProvider.notifier);
    if (_inUse || ref.read(profileProvider).roadId.isEmpty) profile.useAddress(place);
    context.pop();
  }

  Future<void> _delete() async {
    final t = Strings.instance, nav = GoRouter.of(context);
    final ok = await showConfirm(
      context,
      title: t.t('addr.delete.ask'),
      body: t.t('addr.delete.body', {'name': _editing!.label}),
      confirm: t.t('action.delete'),
      cancel: t.t('action.cancel'),
    );
    if (!ok) return;
    ref.read(addressesProvider.notifier).remove(_editing.id);
    nav.pop();
  }

  @override
  Widget build(BuildContext context) {
    final tiles = mapTiles(ref.watch(settingsProvider.select((s) => s.mapStyle)));
    final quick = [for (final k in _quick) context.t(k)];
    final reduce = MediaQuery.disableAnimationsOf(context);

    Widget label(String key, {bool required = true}) => Padding(
      padding: const EdgeInsets.only(left: AppSpace.s4, bottom: AppSpace.s6),
      child: Text.rich(
        TextSpan(
          text: context.t(key),
          style: AppType.rowValue.copyWith(color: AppColors.ink),
          children: [
            if (required)
              TextSpan(
                text: ' *',
                style: TextStyle(color: AppColors.danger, fontWeight: FontWeight.w600),
              ),
          ],
        ),
      ),
    );

    Widget error(String key) => Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.s20, AppSpace.s6, AppSpace.s20, 0),
      child: Semantics(
        liveRegion: true,
        child: AppText(context.t(key), style: AppType.caption, color: AppColors.missed, maxLines: 2),
      ),
    );

    return AppScaffold(
      title: context.t(_editing == null ? 'addr.add' : 'addr.edit'),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s10, AppSpace.page, AppSpace.s24),
        children: [
          label('addr.name'),
          _Field(
            controller: _name,
            hint: context.t('addr.name.hint'),
            maxLength: 30,
            capitalization: TextCapitalization.sentences,
            error: _nameError,
            onChanged: (_) => setState(() => _nameError = false),
          ),
          if (_nameError) error('addr.name.error'),
          const SizedBox(height: AppSpace.s8),
          Row(
            children: [
              for (final (i, q) in quick.indexed) ...[
                if (i > 0) const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: _Pill(
                    label: q,
                    selected: _name.text.trim().toLowerCase() == q.toLowerCase(),
                    onTap: () => setState(() {
                      _name.text = q;
                      _nameError = false;
                    }),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpace.s16),
          label('addr.address'),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _SourceButton(
                    icon: 'search',
                    label: context.t('addr.search'),
                    onTap: _addressFocus.requestFocus,
                  ),
                ),
                const SizedBox(width: AppSpace.s8),
                Expanded(
                  child: _SourceButton(
                    icon: 'locate',
                    label: context.t(_locating ? 'addr.locating' : 'addr.here'),
                    busy: _locating,
                    onTap: _locating ? null : _useLocation,
                  ),
                ),
              ],
            ),
          ),
          if (_locationError != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s8, AppSpace.s4, 0),
              child: Semantics(
                liveRegion: true,
                child: AppText(context.t(_locationError!), style: AppType.caption, color: AppColors.danger),
              ),
            ),
          const SizedBox(height: AppSpace.s10),
          _Field(
            controller: _address,
            focusNode: _addressFocus,
            hint: context.t('addr.address.hint'),
            maxLength: 80,
            capitalization: TextCapitalization.words,
            error: _addressError,
            onChanged: _onAddress,
            trailing: _searching ? _Spinner(size: 18, color: AppColors.muted) : AppIcon('pin', color: AppColors.faint),
          ),
          if (_addressError) error('addr.road.error'),
          AnimatedSize(
            duration: reduce ? AppMotion.reduced : AppMotion.base,
            curve: AppMotion.curve,
            alignment: Alignment.topCenter,
            child: _suggestions.isEmpty
                ? const SizedBox(width: double.infinity)
                : Container(
                    margin: const EdgeInsets.only(top: AppSpace.s6),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(AppRadius.row),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final p in _suggestions)
                          Pressable(
                            onTap: () => _choose(p),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s8),
                              child: Row(
                                children: [
                                  const AppIcon('pin', size: 19),
                                  const SizedBox(width: AppSpace.s12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        AppText(p.name, style: AppType.rowValue, maxLines: 1),
                                        if (p.area.isNotEmpty)
                                          AppText(p.area, style: AppType.caption, color: AppColors.muted, maxLines: 1),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s2, AppSpace.s16, AppSpace.s10),
                          child: AppText(context.t('addr.suggested'), style: AppType.caption, color: AppColors.muted),
                        ),
                      ],
                    ),
                  ),
          ),
          const SizedBox(height: AppSpace.s16),
          label('addr.house', required: false),
          _Field(
            controller: _house,
            hint: context.t('addr.house.hint'),
            maxLength: 12,
            capitalization: TextCapitalization.characters,
            error: false,
            onChanged: (_) {},
          ),
          AnimatedSize(
            duration: reduce ? AppMotion.reduced : AppMotion.base,
            curve: AppMotion.curve,
            alignment: Alignment.topCenter,
            child: _point == null
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.only(top: AppSpace.s10),
                    child: Semantics(
                      label: context.t('a11y.addressMap'),
                      image: true,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        child: SizedBox(
                          height: 170,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: ExcludeSemantics(
                                  child: MapPreview(
                                    point: _point!,
                                    tileUrl: tiles.url,
                                    cache: ref.watch(mapCacheSettingsProvider),
                                    pin: Container(
                                      width: 36,
                                      height: 36,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        color: AppColors.good,
                                        shape: BoxShape.circle,
                                        border: Border.all(color: AppColors.raised, width: 2),
                                        boxShadow: AppShadows.pin,
                                      ),
                                      child: const AppIcon('pin', size: 18, color: AppColors.onLeaf),
                                    ),
                                  ),
                                ),
                              ),
                              if (tiles.url.isNotEmpty)
                                Positioned(
                                  left: AppSpace.s8,
                                  bottom: AppSpace.s8,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s6, vertical: AppSpace.s2),
                                    decoration: BoxDecoration(
                                      color: AppColors.surface.withValues(alpha: 0.8),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: AppText(tiles.credit, style: AppType.micro, color: AppColors.muted),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s8, AppSpace.s4, 0),
            child: AppText(context.t('addr.note'), style: AppType.caption, color: AppColors.muted),
          ),
          const SizedBox(height: AppSpace.s24),
          AppButton(label: context.t('addr.save'), onTap: _save),
          if (_inUse)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.s4, AppSpace.s14, AppSpace.s4, 0),
              child: AppText(
                context.t('places.inUse.note'),
                style: AppType.caption,
                color: AppColors.muted,
                align: TextAlign.center,
              ),
            )
          else if (_editing != null) ...[
            const SizedBox(height: AppSpace.s14),
            Center(
              child: Pressable(
                onTap: _delete,
                semanticLabel: context.t('addr.delete'),
                child: Container(
                  constraints: const BoxConstraints(minWidth: 180, minHeight: 42),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.s20),
                  decoration: BoxDecoration(color: AppColors.chip, borderRadius: BorderRadius.circular(AppRadius.pill)),
                  child: AppText(context.t('addr.delete'), style: AppType.rowValue, color: AppColors.danger),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A pill text input: `surface`, no border at rest, a 1.4 px ink ring when focused, a red one on error.
class _Field extends StatefulWidget {
  const _Field({
    required this.controller,
    required this.hint,
    required this.maxLength,
    required this.capitalization,
    required this.error,
    required this.onChanged,
    this.focusNode,
    this.trailing,
  });
  final TextEditingController controller;
  final String hint;
  final int maxLength;
  final TextCapitalization capitalization;
  final bool error;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;
  final Widget? trailing;

  @override
  State<_Field> createState() => _FieldState();
}

class _FieldState extends State<_Field> {
  late final _focus = widget.focusNode ?? FocusNode();

  void _changed() => setState(() {});

  @override
  void initState() {
    super.initState();
    _focus.addListener(_changed);
  }

  @override
  void dispose() {
    _focus.removeListener(_changed);
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: AppMotion.base,
    curve: AppMotion.curve,
    constraints: const BoxConstraints(minHeight: AppSize.buttonHeight),
    padding: const EdgeInsets.symmetric(horizontal: AppSpace.s20),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.pill),
      border: Border.all(
        color: widget.error
            ? AppColors.missed
            : _focus.hasFocus
            ? AppColors.ink
            : AppColors.transparent,
        width: 1.4,
      ),
    ),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: widget.controller,
            focusNode: _focus,
            style: AppType.body.copyWith(color: AppColors.ink),
            cursorColor: AppColors.ink,
            textCapitalization: widget.capitalization,
            inputFormatters: [LengthLimitingTextInputFormatter(widget.maxLength)],
            onChanged: widget.onChanged,
            decoration: InputDecoration(
              border: InputBorder.none,
              hintText: widget.hint,
              hintStyle: AppType.body.copyWith(color: AppColors.muted),
            ),
          ),
        ),
        if (widget.trailing != null) ...[const SizedBox(width: AppSpace.s8), widget.trailing!],
      ],
    ),
  );
}

/// A quick-name pill: ink when it matches the name, `surface` otherwise.
class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    selected: selected,
    semanticLabel: label,
    child: AnimatedContainer(
      duration: AppMotion.base,
      curve: AppMotion.curve,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? AppColors.ink : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: AppText(
        label,
        style: AppType.support.copyWith(fontWeight: FontWeight.w500),
        color: selected ? AppColors.onInk : AppColors.ink,
        maxLines: 1,
      ),
    ),
  );
}

/// "Search" and "This location": two equal buttons above the address input.
class _SourceButton extends StatelessWidget {
  const _SourceButton({required this.icon, required this.label, required this.onTap, this.busy = false});
  final String icon, label;
  final VoidCallback? onTap;
  final bool busy;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12, vertical: AppSpace.s8),
      decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(AppRadius.card)),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          busy ? _Spinner(size: 16, color: AppColors.ink) : AppIcon(icon, size: 17),
          const SizedBox(width: AppSpace.s8),
          Flexible(
            child: AppText(
              label,
              style: AppType.support.copyWith(fontSize: 13.5, height: 1.25, fontWeight: FontWeight.w500),
              maxLines: 2,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Spinner extends StatefulWidget {
  const _Spinner({required this.size, required this.color});
  final double size;
  final Color color;
  @override
  State<_Spinner> createState() => _SpinnerState();
}

class _SpinnerState extends State<_Spinner> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: _c,
    child: AppIcon('refresh', size: widget.size, color: widget.color),
  );
}
