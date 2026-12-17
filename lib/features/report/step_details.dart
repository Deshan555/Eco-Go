import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart' show showModalBottomSheet;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';

import '../../config/report_art.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_card.dart';
import '../../ui/app_chip.dart';
import '../../ui/controls.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_input.dart';
import '../../ui/app_text.dart';
import '../../ui/list_row.dart';
import '../../ui/pressable.dart';
import '../../ui/toast.dart';
import '../../widgets/cards.dart';
import '../home/providers.dart';
import '../track/map_preview.dart';
import 'location_picker.dart';
import 'painters.dart';
import 'report_draft.dart';

/// Step 1: which collection, photo, location, note.
class StepDetails extends ConsumerStatefulWidget {
  const StepDetails({
    super.key,
    required this.draft,
    required this.onChanged,
    required this.collections,
    required this.showNeighbours,
    this.topicId,
  });
  final String? topicId; // the topic being reported, for its guide
  final ReportDraft draft;
  final ValueChanged<ReportDraft> onChanged;
  final List<String> collections;
  final bool showNeighbours;

  @override
  ConsumerState<StepDetails> createState() => _StepDetailsState();
}

class _StepDetailsState extends ConsumerState<StepDetails> {
  late final _note = TextEditingController(text: widget.draft.note);
  Timer? _upload;

  // The map in the location card: it opens on the draft's point, else the service address, and the
  // person drags it to move the pin. The list doesn't scroll while a finger is on the map.
  final _map = PinMapController();
  LatLng? _start, _addressPoint, _dragged;
  int _fingersOnMap = 0, _lookup = 0;
  bool _finding = false;
  Timer? _settle;

  @override
  void initState() {
    super.initState();
    _start = widget.draft.point;
    unawaited(_findAddressPoint());
  }

  /// Where the service address is, for the map to open on and for "Your service address" in the list.
  Future<void> _findAddressPoint() async {
    LatLng? point;
    RouteSummary? road;
    try {
      road = await ref.read(userRoadProvider.future);
      if (road != null) {
        point = await roadPoint(
          ref.read(routesRepositoryProvider),
          road,
          preferWard: ref.read(profileProvider).wardCode,
        );
      }
    } on Object {
      point = null;
    }
    if (!mounted) return;
    setState(() {
      _addressPoint = point;
      _start ??= point ?? districtCentre;
    });
    final d = widget.draft;
    if (d.source == LocationSource.address && d.point == null && point != null) {
      widget.onChanged(d.withLocation(LocationSource.address, point: point, roadId: road?.id, roadName: road?.name));
    }
  }

  /// Called by the map on every move, possibly mid-frame. Once a drag settles, the spot under the pin
  /// becomes the location, named after the road nearest it.
  void _mapMoved(LatLng point, bool byUser) {
    if (!byUser) return; // moved by a pick from the list or the big map: that pick is the location
    _dragged = point;
    _settle?.cancel();
    _settle = Timer(const Duration(milliseconds: 400), _useDraggedPoint);
    if (!_finding) {
      _finding = true;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    }
  }

  Future<void> _useDraggedPoint() async {
    final id = ++_lookup, at = _dragged;
    if (at == null) return;
    RouteSummary? road;
    try {
      road = await nearRoad(ref.read(routesRepositoryProvider), at);
    } on Object {
      road = null;
    }
    if (!mounted || id != _lookup) return;
    setState(() => _finding = false);
    widget.onChanged(
      widget.draft.withLocation(
        LocationSource.map,
        place: road == null
            ? context.t('report.location.pinned')
            : context.t('report.location.near', {'road': road.name}),
        roadId: road?.id,
        roadName: road?.name,
        point: at,
      ),
    );
  }

  /// A location picked another way: cancels a drag still settling and moves the map there.
  void _setLocation(ReportDraft draft) {
    _settle?.cancel();
    _lookup++;
    if (_finding) setState(() => _finding = false);
    widget.onChanged(draft);
    final p = draft.point;
    if (p != null) _map.moveTo(p, zoom: 16.5);
  }

  void _touchMap(int delta) => setState(() => _fingersOnMap = (_fingersOnMap + delta).clamp(0, 10));

  @override
  void dispose() {
    _settle?.cancel();
    _upload?.cancel();
    _note.dispose();
    super.dispose();
  }

  Future<void> _addPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AppColors.surface,
      barrierColor: AppColors.scrim,
      builder: (_) => const _PhotoSourceSheet(),
    );
    if (source == null) return;
    try {
      // Small uploads: 1280 px wide, 70% quality.
      final file = await ImagePicker().pickImage(source: source, maxWidth: 1280, imageQuality: 70);
      if (file == null || !mounted) return;
      widget.onChanged(widget.draft.copyWith(photo: PhotoState.uploading, photoPath: file.path));
      // There is no backend in v1: the upload is simulated.
      _upload?.cancel();
      _upload = Timer(const Duration(milliseconds: 1300), () {
        if (mounted) widget.onChanged(widget.draft.copyWith(photo: PhotoState.done));
      });
    } on Object {
      if (mounted) ToastHost.of(context).show(context.t('report.photo.failed'));
    }
  }

  /// The dropdown: the service address, or one of the council's roads.
  Future<void> _chooseRoad() async {
    final d = widget.draft;
    final choice = await showRoadPicker(
      context,
      selectedRoadId: d.source == LocationSource.address ? null : d.roadId,
      addressSelected: d.source == LocationSource.address,
    );
    if (choice == null || !mounted) return;
    final road = choice.road;
    if (road == null) {
      final home = ref.read(userRoadProvider).value;
      return _setLocation(
        widget.draft.withLocation(LocationSource.address, point: _addressPoint, roadId: home?.id, roadName: home?.name),
      );
    }
    final repo = ref.read(routesRepositoryProvider), ward = ref.read(profileProvider).wardCode;
    LatLng? point;
    try {
      point = await roadPoint(repo, road, preferWard: ward);
    } on Object {
      point = null; // the road's name is still the location
    }
    if (!mounted) return;
    _setLocation(
      widget.draft.withLocation(
        LocationSource.road,
        place: road.name,
        roadId: road.id,
        roadName: road.name,
        point: point,
      ),
    );
  }

  /// The bigger map, full screen, opening where the pin is now.
  Future<void> _openBigMap() async {
    final start = _dragged ?? widget.draft.point ?? _start ?? districtCentre;
    final spot = await pickOnMap(context, start: start);
    if (spot == null || !mounted) return;
    _setLocation(
      widget.draft.withLocation(
        LocationSource.map,
        place: spot.road == null
            ? context.t('report.location.pinned')
            : context.t('report.location.near', {'road': spot.road!.name}),
        roadId: spot.road?.id,
        roadName: spot.road?.name,
        point: spot.point,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.draft;
    final address = ref.watch(addressLineProvider);
    final neighbours = ref.watch(configProvider).demo['neighbourReports'] as int;
    final guide = ReportArt.guides[widget.topicId];
    final tint = ReportArt.tintFor(widget.topicId ?? '');
    final addLabel = context.t(d.photo == PhotoState.none ? 'report.photo.add' : 'report.photo.retake');
    return ListView(
      physics: _fingersOnMap > 0 ? const NeverScrollableScrollPhysics() : null,
      padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s12, AppSpace.page, AppSpace.s24),
      children: [
        if (guide != null) ...[
          _Guide(icon: guide.icon, tint: tint, text: context.t(guide.textKey)),
          const SizedBox(height: AppSpace.s16),
        ],
        if (widget.collections.isNotEmpty) ...[
          AppText(context.t('report.which'), style: AppType.rowValue),
          Wrap(
            spacing: AppSpace.s8,
            children: [
              for (var i = 0; i < widget.collections.length; i++)
                AppChip(
                  label: widget.collections[i],
                  large: true,
                  selected: d.collection == i,
                  onTap: () => widget.onChanged(d.copyWith(collection: i)),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.s16),
        ],
        _FieldLabel(context.t('report.photo'), context.t('report.photo.hint')),
        const SizedBox(height: AppSpace.s8),
        // No photo yet: a picture of one, and where it can come from. Then the photo itself, and Retake.
        if (d.photo == PhotoState.none)
          Pressable(
            onTap: _addPhoto,
            semanticLabel: addLabel,
            child: AppCard(
              padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s16, AppSpace.s12),
              child: Row(
                children: [
                  IconTile(ReportArt.photoUpload, size: 56, iconSize: 26, bg: tint),
                  const SizedBox(width: AppSpace.s16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AppText(addLabel, style: AppType.rowTitle),
                        const SizedBox(height: 2),
                        AppText(context.t('report.photo.sources'), style: AppType.caption, color: AppColors.muted),
                      ],
                    ),
                  ),
                  const AppIcon('camera', size: AppSize.iconAlone),
                ],
              ),
            ),
          )
        else
          Row(
            children: [
              _PhotoTile(draft: d),
              const SizedBox(width: 10),
              Pressable(
                onTap: _addPhoto,
                semanticLabel: addLabel,
                child: Container(
                  width: 100,
                  height: 100,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const AppIcon('camera', size: AppSize.iconAlone),
                      const SizedBox(height: AppSpace.s6),
                      AppText(addLabel, style: AppType.support),
                    ],
                  ),
                ),
              ),
            ],
          ),
        const SizedBox(height: AppSpace.s20),
        AppText(context.t('report.location'), style: AppType.rowTitle),
        const SizedBox(height: AppSpace.s8),
        _LocationCard(
          draft: d,
          address: address,
          tint: tint,
          start: _start,
          finding: _finding,
          controller: _map,
          onMoved: _mapMoved,
          onTouch: _touchMap,
          onExpand: _openBigMap,
          onChooseRoad: _chooseRoad,
        ),
        const SizedBox(height: AppSpace.s20),
        _FieldLabel(context.t('report.note'), context.t('report.optional')),
        const SizedBox(height: AppSpace.s8),
        AppInput(
          controller: _note,
          maxLines: 5,
          hint: context.t('report.note.hint'),
          onChanged: (v) => widget.onChanged(widget.draft.copyWith(note: v)),
        ),
        if (widget.showNeighbours) ...[
          const SizedBox(height: AppSpace.s20),
          InfoBanner(icon: 'info', body: context.t('report.neighbours', {'count': neighbours}), tone: Tone.positive),
        ],
      ],
    );
  }
}

/// Where the report is: a map the person drags under a fixed pin, with a button for a bigger map;
/// under it the place's name and where it came from, which opens the road list. Until the map's first point is known, the
/// location picture stands in.
class _LocationCard extends ConsumerWidget {
  const _LocationCard({
    required this.draft,
    required this.address,
    required this.tint,
    required this.start,
    required this.finding,
    required this.controller,
    required this.onMoved,
    required this.onTouch,
    required this.onExpand,
    required this.onChooseRoad,
  });
  final ReportDraft draft;
  final String address;
  final Color tint;
  final LatLng? start;
  final bool finding;
  final PinMapController controller;
  final void Function(LatLng point, bool byUser) onMoved;
  final ValueChanged<int> onTouch; // +1 when a finger goes down on the map, -1 when it lifts
  final VoidCallback onExpand, onChooseRoad;

  static const _mapHeight = 210.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final from = switch (draft.source) {
      LocationSource.address => 'report.location.fromAddress',
      LocationSource.road => 'report.location.fromRoad',
      LocationSource.map => 'report.location.fromMap',
    };
    final title = finding
        ? context.t('report.location.map.finding')
        : (draft.source == LocationSource.address ? address : (draft.place ?? address));
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.card)),
            child: SizedBox(
              height: _mapHeight,
              width: double.infinity,
              child: start == null
                  ? Center(child: IconTile(ReportArt.mapLocation, size: 72, iconSize: 34, bg: tint))
                  : Stack(
                      children: [
                        Positioned.fill(
                          child: Listener(
                            onPointerDown: (_) => onTouch(1),
                            onPointerUp: (_) => onTouch(-1),
                            onPointerCancel: (_) => onTouch(-1),
                            child: Semantics(
                              label: context.t('report.location.map.a11y'),
                              child: PinPickerMap(
                                initial: start!,
                                tileUrl: reportTileUrl(ref),
                                cache: ref.watch(mapCacheSettingsProvider),
                                controller: controller,
                                onMoved: onMoved,
                              ),
                            ),
                          ),
                        ),
                        const Positioned.fill(child: IgnorePointer(child: CentrePin(disc: 32, stem: 10))),
                        Positioned(
                          left: AppSpace.s8,
                          bottom: AppSpace.s8,
                          right: 64,
                          child: IgnorePointer(
                            child: Align(
                              alignment: Alignment.bottomLeft,
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: AppSpace.s10, vertical: AppSpace.s4),
                                decoration: BoxDecoration(
                                  color: AppColors.surface.withValues(alpha: 0.9),
                                  borderRadius: BorderRadius.circular(AppRadius.pill),
                                ),
                                child: AppText(context.t('report.location.map.drag'), style: AppType.caption),
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: AppSpace.s4,
                          top: AppSpace.s4,
                          child: CircleButton(
                            onTap: onExpand,
                            label: context.t('report.location.pin'),
                            size: 40,
                            shadow: AppShadows.onMap,
                            child: const AppIcon('expand', size: AppSize.iconDense),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
          // The road dropdown, as the card's foot: the place the pin is on; tapping it opens the road list.
          Semantics(
            button: true,
            label: context.t('report.location.road.title'),
            child: ListRow(
              title: title,
              subtitle: context.t(from),
              leading: const IconTile.row('pin'),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s16, vertical: AppSpace.s10),
              showChevron: false,
              trailing: const AppIcon('down'),
              onTap: onChooseRoad,
            ),
          ),
        ],
      ),
    );
  }
}

/// What helps with this kind of report: one line and the topic's icon on its tinted disc.
class _Guide extends StatelessWidget {
  const _Guide({required this.icon, required this.tint, required this.text});
  final String icon, text;
  final Color tint;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.fromLTRB(AppSpace.s16, AppSpace.s12, AppSpace.s12, AppSpace.s12),
    child: Row(
      children: [
        Expanded(child: AppText(text, style: AppType.support)),
        const SizedBox(width: AppSpace.s12),
        IconTile(icon, size: 64, iconSize: 30, bg: tint),
      ],
    ),
  );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.label, this.hint);
  final String label, hint;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: AppText(label, style: AppType.rowTitle)),
      AppText(hint, style: AppType.caption, color: AppColors.muted),
    ],
  );
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.draft});
  final ReportDraft draft;

  @override
  Widget build(BuildContext context) {
    final path = draft.photoPath;
    return Semantics(
      label: context.t(draft.photo == PhotoState.done ? 'report.photo.attached' : 'report.photo.uploading'),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.card),
        child: SizedBox(
          width: 100,
          height: 100,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const CustomPaint(painter: StripePainter()),
              if (path != null)
                Image.file(File(path), fit: BoxFit.cover, cacheWidth: 300, errorBuilder: (_, _, _) => const SizedBox()),
              if (draft.photo == PhotoState.uploading)
                const Positioned(left: 8, right: 8, bottom: 8, child: _UploadBar()),
              if (draft.photo == PhotoState.done)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: AppColors.leaf, shape: BoxShape.circle),
                    child: const AppIcon('check', size: 13, color: AppColors.onLeaf),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _UploadBar extends StatelessWidget {
  const _UploadBar();
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(AppRadius.pill),
    child: SizedBox(
      height: 5,
      child: ColoredBox(
        color: AppColors.chip,
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.06, end: 1),
          duration: const Duration(milliseconds: 1200),
          curve: Curves.easeOut,
          builder: (_, v, _) => FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: v,
            child: ColoredBox(color: AppColors.ink),
          ),
        ),
      ),
    ),
  );
}

class _PhotoSourceSheet extends StatelessWidget {
  const _PhotoSourceSheet();
  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListRow(
            title: context.t('report.photo.camera'),
            leading: const IconTile('camera'),
            onTap: () => Navigator.of(context).pop(ImageSource.camera),
          ),
          const RowDivider(),
          ListRow(
            title: context.t('report.photo.gallery'),
            leading: const IconTile('image'),
            onTap: () => Navigator.of(context).pop(ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
}
