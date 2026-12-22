import 'dart:async';

import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/providers.dart';
import '../../data/speaker.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_text.dart';
import 'providers.dart';
import 'sections/read_aloud_section.dart';
import 'simple_words.dart';
import 'status.dart';

/// Simple mode's alert when the truck is near: the whole screen, in large type, says how soon it comes and
/// to bring the bag out. The notification that comes with it makes the sound; this vibrates. It closes by
/// itself once the truck has been.
class NearAlertScreen extends ConsumerStatefulWidget {
  const NearAlertScreen({super.key});

  @override
  ConsumerState<NearAlertScreen> createState() => _NearAlertScreenState();
}

class _NearAlertScreenState extends ConsumerState<NearAlertScreen> {
  Timer? _buzz;
  bool _closing = false;
  late final _voice = ref.read(readAloudProvider.notifier);

  @override
  void initState() {
    super.initState();
    _voice; // kept for dispose, where ref can no longer be used
    var n = 0;
    unawaited(HapticFeedback.vibrate());
    _buzz = Timer.periodic(const Duration(milliseconds: 700), (t) {
      unawaited(HapticFeedback.vibrate());
      if (++n == 3) t.cancel();
    });
  }

  @override
  void dispose() {
    _buzz?.cancel();
    unawaited(Future(_voice.stop));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(collectionStatusProvider).value;
    final setup = ref.watch(tripSetupProvider).value;
    // Over once the truck has been. If a sheet is on top, it goes first.
    final current = ModalRoute.isCurrentOf(context) ?? true;
    if (!_closing && current && s != null && s.state != CollectionState.approaching) {
      _closing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && context.canPop()) context.pop();
      });
    }
    if (s == null) return const SizedBox();
    final words = simpleWords(s, setup, null, Strings.instance);
    return Scaffold(
      backgroundColor: StatusLook.approaching.end,
      body: DecoratedBox(
        decoration: BoxDecoration(gradient: StatusLook.approaching.gradient),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.page),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The text scrolls if it is too large for the screen; the buttons stay.
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          ExcludeSemantics(
                            child: Image.asset(
                              'assets/images/report/illustrations/collection_truck.webp',
                              height: 170,
                              fit: BoxFit.contain,
                            ),
                          ),
                          const SizedBox(height: AppSpace.s24),
                          Semantics(
                            liveRegion: true,
                            child: AppText(
                              words.title,
                              style: AppType.brandTitle,
                              color: AppColors.onDeep,
                              align: TextAlign.center,
                            ),
                          ),
                          const SizedBox(height: AppSpace.s14),
                          AppText(
                            words.body,
                            style: AppType.sheetTitle,
                            color: AppColors.onDeep,
                            align: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpace.s16),
                AppButton(
                  label: context.t('simple.near.ok'),
                  icon: 'check',
                  variant: ButtonVariant.deep,
                  height: 64,
                  onTap: () => context.pop(),
                ),
                const SizedBox(height: AppSpace.s10),
                const ReadAloudButton(variant: ButtonVariant.deepQuiet),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
