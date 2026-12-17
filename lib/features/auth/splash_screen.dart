import 'dart:math' as math;

import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_text.dart';
import '../../widgets/deco_shapes.dart';
import '../../widgets/login_footer.dart';
import '../../widgets/soft_backdrop.dart';
import 'brand_mark.dart';

/// The first screen of every launch, held for [hold]: the CMC: Eco Track logo, name, council and
/// tagline in the middle; the Colombo skyline along the foot, mirrored as if in water; three dots
/// pulsing under it. Then the app moves on to the tour (first launch), to Log in, or to Home.
///
/// The page follows the app's light or dark mode, with soft round washes of colour behind it
/// (SoftBackdrop, as on the tour), thin route lines and arcs around its edges (DecoShapes), and the
/// Colombo footer along its foot (LoginFooter, as on Log in and Create account).
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});
  static const hold = Duration(seconds: 5);

  /// The logo's square canvas; the artwork fills about two thirds of it.
  static const logoSize = 190.0;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> with TickerProviderStateMixin {
  // The whole stay: things come in during its first part, and the app moves on when it ends.
  late final _c = AnimationController(vsync: this, duration: SplashScreen.hold)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) _leave();
    })
    ..forward();

  // The loading dots, round and round until the app moves on.
  late final _dots = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _dots.stop();
    } else if (!_dots.isAnimating) {
      _dots.repeat();
    }
  }

  void _leave() {
    final s = ref.read(sessionProvider);
    context.go(
      !s.onboarded
          ? '/onboarding'
          : s.signedIn
          ? '/home'
          : '/login',
    );
  }

  @override
  void dispose() {
    _dots.dispose();
    _c.dispose();
    super.dispose();
  }

  /// [child] fading in and rising a little while [_c] runs from [start] to [end] (fractions of [SplashScreen.hold]).
  Widget _enter(double start, double end, {double rise = 0, double grow = 0, required Widget child}) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final t = CurvedAnimation(
      parent: _c,
      curve: Interval(start, end, curve: AppMotion.curve),
    );
    return AnimatedBuilder(
      animation: t,
      child: child,
      builder: (context, child) => Opacity(
        opacity: t.value,
        child: Transform.translate(
          offset: Offset(0, rise * (1 - t.value)),
          child: Transform.scale(scale: 1 - grow * (1 - t.value), child: child),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.palette.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: AppColors.transparent,
        systemNavigationBarColor: AppColors.surface,
      ),
      child: Scaffold(
        backgroundColor: AppColors.surface,
        body: Stack(
          children: [
            const Positioned.fill(child: SoftBackdrop(inDark: true)),
            Positioned.fill(child: DecoShapes(progress: _c)),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, box) {
                  // Small screens get a smaller logo and skyline, so everything fits.
                  final logo = (box.maxHeight * 0.24).clamp(96.0, SplashScreen.logoSize);
                  final skylineWidth = math.min(box.maxWidth - 2 * AppSpace.page, box.maxHeight * 0.42);
                  final brandWidth = box.maxWidth - 2 * AppSpace.page;
                  // Full width, so everything is centred on the screen (a Column is only as wide as its
                  // widest child). The logo and text sit in the room above the skyline and shrink to fit
                  // it on small screens or with large text.
                  return SizedBox(
                    width: box.maxWidth,
                    child: Column(
                      children: [
                        Expanded(
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpace.page,
                                AppSpace.s24,
                                AppSpace.page,
                                AppSpace.s16,
                              ),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: SizedBox(
                                  width: brandWidth,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _enter(
                                        0,
                                        0.14,
                                        grow: 0.08,
                                        child: BrandMark(size: logo, semanticLabel: context.t('splash.title')),
                                      ),
                                      _enter(
                                        0.04,
                                        0.18,
                                        rise: 12,
                                        child: Column(
                                          children: [
                                            AppText(
                                              context.t('splash.title'),
                                              style: AppType.brandTitle,
                                              color: AppColors.ink,
                                              align: TextAlign.center,
                                            ),
                                            const SizedBox(height: AppSpace.s8),
                                            AppText(
                                              context.t('splash.council'),
                                              style: AppType.lead,
                                              color: AppColors.muted,
                                              align: TextAlign.center,
                                            ),
                                            const SizedBox(height: AppSpace.s12),
                                            AppText(
                                              context.t('splash.tagline'),
                                              style: AppType.sectionTitle,
                                              color: AppColors.ink,
                                              align: TextAlign.center,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        _enter(
                          0.1,
                          0.3,
                          rise: 24,
                          child: SizedBox(width: skylineWidth, child: const LoginFooter()),
                        ),
                        const SizedBox(height: AppSpace.s24),
                        _enter(
                          0.2,
                          0.32,
                          child: _LoadingDots(animation: _dots, color: AppColors.ink),
                        ),
                        const SizedBox(height: AppSpace.s24),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Three dots, each swelling and darkening in turn.
class _LoadingDots extends StatelessWidget {
  const _LoadingDots({required this.animation, required this.color});
  final Animation<double> animation;
  final Color color;

  static const _size = 8.0;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: AnimatedBuilder(
      animation: animation,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: AppSpace.s10),
            Builder(
              builder: (context) {
                // 0..1..0 once per turn, each dot a third of a turn after the one before.
                final phase = (animation.value - i / 3) % 1;
                final pulse = math.max(0.0, math.sin(phase * math.pi * 2));
                return Transform.scale(
                  scale: 0.8 + 0.35 * pulse,
                  child: Container(
                    width: _size,
                    height: _size,
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.25 + 0.6 * pulse),
                      shape: BoxShape.circle,
                    ),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    ),
  );
}
