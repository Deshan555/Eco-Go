import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/app_sheet.dart';
import '../../ui/pressable.dart';
import '../../ui/toast.dart';
import '../../widgets/avatar.dart';

/// The picture sheet: 25 built-in avatars, a photo from the camera or the gallery, or no picture.
Future<void> showPictureSheet(BuildContext context) =>
    showAppSheet<void>(context, title: context.t('picture.title'), tall: true, builder: (_) => const _PictureSheet());

class _PictureSheet extends ConsumerWidget {
  const _PictureSheet();

  Future<void> _photo(BuildContext context, WidgetRef ref, ImageSource source) async {
    final toast = ToastHost.of(context), nav = Navigator.of(context);
    try {
      final shot = await ImagePicker().pickImage(source: source, maxWidth: 800, maxHeight: 800, imageQuality: 85);
      if (shot == null) return;
      // Kept in the app's own folder, so it survives the picker's temporary files being cleared.
      final dir = await getApplicationDocumentsDirectory();
      final kept = await File(shot.path).copy('${dir.path}/profile_${DateTime.now().millisecondsSinceEpoch}.jpg');
      ref.read(profileProvider.notifier).setPicture(kept.path);
      nav.pop();
    } on Object {
      toast.show(Strings.instance.t('picture.failed'));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final picture = ref.watch(profileProvider.select((p) => p.picture));
    void choose(String? value) {
      ref.read(profileProvider.notifier).setPicture(value);
      Navigator.of(context).pop();
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s4, AppSpace.page, AppSpace.s12),
          child: GridView.count(
            crossAxisCount: 5,
            mainAxisSpacing: AppSpace.s8,
            crossAxisSpacing: AppSpace.s8,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < avatarCount; i++)
                Pressable(
                  onTap: () => choose(avatarId(i)),
                  selected: picture == avatarId(i),
                  semanticLabel: context.t('a11y.avatar', {'n': i + 1}),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: picture == avatarId(i) ? AppColors.ink : AppColors.transparent,
                        width: 2,
                      ),
                    ),
                    child: ClipOval(child: Avatar(i)),
                  ),
                ),
            ],
          ),
        ),
        SheetRow(
          icon: 'camera',
          title: context.t('picture.take'),
          onTap: () => _photo(context, ref, ImageSource.camera),
        ),
        SheetRow(
          icon: 'image',
          title: context.t('picture.choose'),
          onTap: () => _photo(context, ref, ImageSource.gallery),
        ),
        if (picture != null)
          SheetRow(icon: 'trash', title: context.t('picture.remove'), danger: true, onTap: () => choose(null)),
      ],
    );
  }
}
