import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../config/app_config.dart';
import '../../data/models.dart';
import '../../data/providers.dart';
import '../../i18n/strings.dart';
import '../../lib_util/format.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_card.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_scaffold.dart';
import '../../ui/app_text.dart';
import '../../ui/pressable.dart';
import '../../ui/toast.dart';
import '../../config/report_art.dart';
import '../home/providers.dart';
import 'report_draft.dart';
import 'report_screen.dart' show simpleTopics;
import 'send_report.dart';
import 'step_sent.dart';

/// Takes or chooses a photo and gives its path, or null when the citizen backs out. Override in tests.
final photoPickerProvider = Provider<Future<String?> Function(ImageSource source)>(
  (ref) =>
      (source) async => (await ImagePicker().pickImage(source: source, maxWidth: 1280, imageQuality: 70))?.path,
);

/// Simple mode's report in one page: the camera opens at once, then the photo, what it is about, and Send.
/// The collection address and the time are filled in.
class PhotoReportScreen extends ConsumerStatefulWidget {
  const PhotoReportScreen({super.key});

  @override
  ConsumerState<PhotoReportScreen> createState() => _PhotoReportScreenState();
}

class _PhotoReportScreenState extends ConsumerState<PhotoReportScreen> {
  String? _photo;
  String _topic = simpleTopics.first;
  bool _busy = false;
  Report? _sent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _pick(ImageSource.camera));
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy || !mounted) return;
    _busy = true;
    final toast = ToastHost.of(context);
    try {
      final path = await ref.read(photoPickerProvider)(source);
      if (path != null && mounted) setState(() => _photo = path);
    } on Object {
      toast.show(Strings.instance.t('report.photo.failed'));
    } finally {
      _busy = false;
    }
  }

  Future<void> _send(TopicSpec topic) async {
    if (_busy) return;
    _busy = true;
    try {
      final collections = topic.id == 'missed' ? await recentCollections(ref) : const [];
      if (!mounted) return;
      final report = sendReport(
        ref,
        topic: topic,
        draft: ReportDraft(photo: PhotoState.done, photoPath: _photo),
        collection: collections.isEmpty ? null : collections.first.review as String,
      );
      setState(() => _sent = report);
    } finally {
      _busy = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = ref.watch(configProvider), sent = _sent;
    final address = ref.watch(addressLineProvider);
    final topics = config.topics.where((t) => simpleTopics.contains(t.id)).toList();
    final photo = _photo;

    Widget fact(String icon, String text) => Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpace.s4),
      child: Row(
        children: [
          AppIcon(icon, color: AppColors.muted),
          const SizedBox(width: AppSpace.s12),
          Expanded(child: AppText(text, style: AppType.body)),
        ],
      ),
    );

    Widget choice(TopicSpec t) {
      final on = t.id == _topic;
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.s10),
        child: Pressable(
          onTap: () => setState(() => _topic = t.id),
          selected: on,
          child: Container(
            padding: const EdgeInsets.all(AppSpace.s14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.card),
              border: Border.all(color: on ? AppColors.ink : AppColors.surface, width: 2.5),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: ReportArt.tintFor(t.id), shape: BoxShape.circle),
                  child: AppIcon(t.icon, size: 24),
                ),
                const SizedBox(width: AppSpace.s14),
                Expanded(child: AppText(context.t(t.labelKey), style: AppType.button)),
                if (on) const AppIcon('checkCircle', size: AppSize.iconAlone),
              ],
            ),
          ),
        ),
      );
    }

    return AppScaffold(
      title: context.t(sent == null ? 'simple.photo' : 'report.step3'),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: sent != null
                ? StepSent(report: sent, steps: config.reportSteps)
                : ListView(
                    padding: const EdgeInsets.fromLTRB(AppSpace.page, 0, AppSpace.page, AppSpace.s12),
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.card),
                        child: Container(
                          height: 220,
                          color: AppColors.surface,
                          alignment: Alignment.center,
                          child: photo == null
                              ? ExcludeSemantics(
                                  child: Image.asset(
                                    'assets/images/report/illustrations/photo_upload.webp',
                                    height: 150,
                                    fit: BoxFit.contain,
                                  ),
                                )
                              : Image.file(
                                  File(photo),
                                  width: double.infinity,
                                  height: 220,
                                  fit: BoxFit.cover,
                                  cacheWidth: 1080,
                                  semanticLabel: context.t('report.detail.photo'),
                                  errorBuilder: (_, _, _) => const AppIcon('image', size: AppSize.iconAlone),
                                ),
                        ),
                      ),
                      const SizedBox(height: AppSpace.s10),
                      if (photo == null) ...[
                        AppButton(
                          label: context.t('report.photo.camera'),
                          icon: 'camera',
                          height: 64,
                          onTap: () => _pick(ImageSource.camera),
                        ),
                        const SizedBox(height: AppSpace.s10),
                        AppButton(
                          label: context.t('report.photo.gallery'),
                          icon: 'image',
                          variant: ButtonVariant.quiet,
                          height: 64,
                          onTap: () => _pick(ImageSource.gallery),
                        ),
                      ] else ...[
                        AppButton(
                          label: context.t('report.photo.retake'),
                          icon: 'camera',
                          variant: ButtonVariant.quiet,
                          onTap: () => _pick(ImageSource.camera),
                        ),
                        const SizedBox(height: AppSpace.s14),
                        if (address.isNotEmpty) fact('pin', address),
                        fact('clock', context.t('report.sentAt', {'time': formatTime(ref.watch(clockProvider)())})),
                        const SizedBox(height: AppSpace.sectionTop),
                        SectionLabel(context.t('simple.photo.what')),
                        const SizedBox(height: AppSpace.sectionBottom),
                        for (final t in topics) choice(t),
                      ],
                    ],
                  ),
          ),
          if (sent != null || photo != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s12, AppSpace.page, AppSpace.s12),
              child: AppButton(
                label: context.t(sent == null ? 'report.next.2' : 'report.next.3'),
                icon: sent == null ? 'send' : null,
                height: 64,
                onTap: () => sent == null ? _send(topics.firstWhere((t) => t.id == _topic)) : context.pop(),
              ),
            ),
        ],
      ),
    );
  }
}
