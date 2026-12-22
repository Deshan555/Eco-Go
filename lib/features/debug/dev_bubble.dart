import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart' show rootKey;
import '../../config/app_config.dart' show demoControls;
import '../../config/home_states.dart';
import '../../data/app_settings.dart';
import '../../data/providers.dart';
import '../../data/simulated_truck_source.dart' show SimScenario;
import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_sheet.dart';
import '../../ui/pressable.dart';
import '../../ui/setting_row.dart';
import '../home/providers.dart';
import '../home/status.dart';
import 'sim_controls.dart';

/// The developer circle: floats over every screen while it is on in Developer tools, in the colours
/// and icon of the collection state being played. Drag it anywhere; let go and it moves to the nearer
/// side. A tap opens the collection state controls on top of the screen being looked at.
class DevBubble extends ConsumerStatefulWidget {
  const DevBubble({super.key, required this.child});
  final Widget child;

  static const size = 52.0;

  @override
  ConsumerState<DevBubble> createState() => _DevBubbleState();
}

class _DevBubbleState extends ConsumerState<DevBubble> {
  Offset? _at; // top left; null until it is first dragged
  bool _dragging = false, _open = false;

  Future<void> _openControls() async {
    final context = rootKey.currentContext;
    if (context == null || _open) return;
    setState(() => _open = true);
    await showAppSheet<void>(
      context,
      title: context.t('demo.scenario'),
      builder: (sheet) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.s10),
        child: Consumer(
          builder: (context, ref, _) => SettingsCard(
            children: [
              ...simControls(context, ref),
              // The other tools are a page inside Profile, which needs someone signed in.
              if (ref.watch(sessionProvider.select((s) => s.signedIn)))
                SettingRow(
                  icon: 'sliders',
                  title: context.t('dev.title'),
                  subtitle: context.t('profile.row.dev.sub'),
                  onTap: () {
                    final router = GoRouter.of(context);
                    Navigator.of(sheet).pop();
                    if (router.state.uri.path != '/profile/developer') router.push('/profile/developer');
                  },
                ),
            ],
          ),
        ),
      ),
    );
    if (mounted) setState(() => _open = false);
  }

  @override
  Widget build(BuildContext context) {
    final on = demoControls && ref.watch(settingsProvider.select((AppSettings s) => s.devBubble));
    return LayoutBuilder(
      builder: (context, box) {
        final safe = MediaQuery.paddingOf(context);
        final right = box.maxWidth - DevBubble.size - AppSpace.s8;
        final top = safe.top + AppSpace.s8, bottom = box.maxHeight - safe.bottom - DevBubble.size - AppSpace.s8;
        Offset inside(Offset o) => Offset(o.dx.clamp(AppSpace.s8, right), o.dy.clamp(top, bottom));
        final at = inside(_at ?? Offset(right, box.maxHeight * 0.66));

        return Stack(
          children: [
            Positioned.fill(child: widget.child),
            // Out of the way of its own sheet.
            if (on && !_open)
              AnimatedPositioned(
                duration: _dragging || MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.base,
                curve: AppMotion.curve,
                left: at.dx,
                top: at.dy,
                child: GestureDetector(
                  onPanStart: (_) => setState(() => _dragging = true),
                  onPanUpdate: (d) => setState(() => _at = inside((_at ?? at) + d.delta)),
                  onPanCancel: () => setState(() => _dragging = false),
                  onPanEnd: (_) => setState(() {
                    _dragging = false;
                    final o = _at ?? at;
                    _at = Offset(o.dx + DevBubble.size / 2 < box.maxWidth / 2 ? AppSpace.s8 : right, o.dy);
                  }),
                  child: _Circle(onTap: _openControls),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Circle extends ConsumerWidget {
  const _Circle({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The scenarios are named after the states they play; by the clock it is the real one.
    final scenario = ref.watch(simSettingsProvider.select((s) => s.scenario));
    final now = ref.watch(collectionStatusProvider.select((s) => s.value?.state)) ?? CollectionState.scheduled;
    final state = homeStates[scenario == SimScenario.clock ? now : CollectionState.values.byName(scenario.name)]!;
    return Pressable(
      onTap: onTap,
      semanticLabel: '${context.t('dev.title')}, ${context.t('demo.scenario.${scenario.name}')}',
      child: AnimatedContainer(
        duration: AppMotion.base,
        curve: AppMotion.curve,
        width: DevBubble.size,
        height: DevBubble.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: state.look.gradient,
          border: Border.all(color: state.look.accent, width: 2),
          boxShadow: AppShadows.onMap,
        ),
        child: Center(child: AppIcon(state.icon, color: AppColors.onDeep)),
      ),
    );
  }
}
