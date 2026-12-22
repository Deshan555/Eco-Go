import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../data/providers.dart';
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_sheet.dart';
import '../../ui/app_text.dart';
import '../../ui/pressable.dart';
import '../../ui/slide_to_confirm.dart';
import '../../ui/toast.dart';
import 'providers.dart';

/// The sheet for when the truck is at the citizen's address: attach photos of the waste if wanted,
/// then slide to mark it as handed to the truck. Saved on this phone (there is no backend yet).
Future<void> showHandoverSheet(BuildContext context, {required String category}) => showAppSheet<void>(
  context,
  title: context.t('handover.title'),
  tall: true,
  builder: (_) => _HandoverBody(category: category),
);

class _HandoverBody extends ConsumerStatefulWidget {
  const _HandoverBody({required this.category});
  final String category;
  @override
  ConsumerState<_HandoverBody> createState() => _HandoverBodyState();
}

class _HandoverBodyState extends ConsumerState<_HandoverBody> {
  static const _maxPhotos = 3;
  final _photos = <String>[];

  Future<void> _add() async {
    final source = await showAppSheet<ImageSource>(
      context,
      title: context.t('handover.photo.add'),
      builder: (sheet) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SheetRow(
            title: context.t('handover.photo.camera'),
            icon: 'camera',
            onTap: () => Navigator.of(sheet).pop(ImageSource.camera),
          ),
          SheetRow(
            title: context.t('handover.photo.gallery'),
            icon: 'image',
            onTap: () => Navigator.of(sheet).pop(ImageSource.gallery),
          ),
        ],
      ),
    );
    if (source == null || !mounted) return;
    try {
      final file = await ImagePicker().pickImage(source: source, maxWidth: 1280, imageQuality: 70);
      if (file == null || !mounted) return;
      setState(() => _photos.add(file.path));
    } on Object {
      if (mounted) ToastHost.of(context).show(context.t('handover.photo.failed'));
    }
  }

  void _confirm() {
    final toast = ToastHost.of(context), text = context.t('handover.done');
    ref
        .read(handoverProvider.notifier)
        .markDone(isoDate(ref.read(todayProvider)), photos: List.of(_photos), at: ref.read(clockProvider)());
    Navigator.of(context).pop();
    toast.show(text);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, AppSpace.s8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        AppText(
          context.t(widget.category.isEmpty ? 'handover.body.plain' : 'handover.body', {'category': widget.category}),
          color: AppColors.muted,
        ),
        const SizedBox(height: AppSpace.s16),
        AppText(context.t('handover.photos'), style: AppType.rowValue),
        const SizedBox(height: AppSpace.s8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final (i, path) in _photos.indexed) ...[
                _PhotoTile(
                  path: path,
                  removeLabel: context.t('handover.photo.remove'),
                  onRemove: () => setState(() => _photos.removeAt(i)),
                ),
                const SizedBox(width: AppSpace.s10),
              ],
              if (_photos.length < _maxPhotos)
                Pressable(
                  onTap: _add,
                  semanticLabel: context.t('handover.photo.add'),
                  child: Container(
                    width: 96,
                    constraints: const BoxConstraints(minHeight: 96), // taller when large text wraps
                    padding: const EdgeInsets.symmetric(vertical: AppSpace.s6),
                    decoration: BoxDecoration(
                      color: AppColors.chip,
                      borderRadius: BorderRadius.circular(AppRadius.row),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const AppIcon('camera', size: AppSize.iconAlone),
                        const SizedBox(height: AppSpace.s6),
                        ExcludeSemantics(
                          child: AppText(
                            context.t('handover.photo.add'),
                            style: AppType.caption,
                            align: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.s20),
        SlideToConfirm(label: context.t('handover.slide'), onConfirmed: _confirm),
        const SizedBox(height: AppSpace.s10),
        AppText(context.t('handover.note'), style: AppType.caption, color: AppColors.muted, align: TextAlign.center),
      ],
    ),
  );
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.path, required this.onRemove, required this.removeLabel});
  final String path, removeLabel;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 96,
    height: 96,
    child: Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.row),
          child: Image.file(
            File(path),
            width: 96,
            height: 96,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => ColoredBox(
              color: AppColors.chip,
              child: const Center(child: AppIcon('image')),
            ),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: Pressable(
            onTap: onRemove,
            semanticLabel: removeLabel,
            child: Padding(
              padding: const EdgeInsets.all(AppSpace.s6),
              child: Container(
                width: 26,
                height: 26,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: AppColors.ink, shape: BoxShape.circle),
                child: AppIcon('close', size: 14, color: AppColors.onInk),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Opens the hand-over sheet by itself, once a day, the first time [here] is true.
class HandoverPrompt extends ConsumerStatefulWidget {
  const HandoverPrompt({super.key, required this.here, required this.category, required this.child});
  final bool here;
  final String category;
  final Widget child;
  @override
  ConsumerState<HandoverPrompt> createState() => _HandoverPromptState();
}

class _HandoverPromptState extends ConsumerState<HandoverPrompt> {
  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void didUpdateWidget(HandoverPrompt old) {
    super.didUpdateWidget(old);
    if (widget.here && !old.here) _check();
  }

  void _check() {
    if (!widget.here) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final date = isoDate(ref.read(todayProvider));
      final store = ref.read(handoverProvider.notifier);
      if (store.forDay(date).prompted) return;
      store.markPrompted(date);
      showHandoverSheet(context, category: widget.category);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
