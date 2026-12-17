import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_text.dart';
import '../../ui/pressable.dart';

/// The pages of the first-launch tour, in order: each one's number, which picks its strings
/// (`onboard.N.title`, `.body`), and its illustration, 4:5 with a transparent background. Add a page
/// here and its two strings in en.json.
const onboardingPages = <(int, String)>[
  (1, 'assets/images/onboarding/1.webp'),
  (2, 'assets/images/onboarding/2.webp'),
  (3, 'assets/images/onboarding/3.webp'),
  (4, 'assets/images/onboarding/4.webp'),
];

/// Shown once, on first launch: what the app does, one idea a page, on a light backdrop with soft
/// green washes. Swipe from page to page; the last one has Get started. Skip leaves at once.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController(keepPage: false); // always from page 1, also when replayed
  int _page = 0;

  bool get _last => _page == onboardingPages.length - 1;

  void _finish() {
    ref.read(sessionProvider.notifier).finishOnboarding();
    // Replayed from Developer options while logged in: back to the app, not to Log in.
    context.go(ref.read(sessionProvider).signedIn ? '/home' : '/login');
  }

  void _goTo(int page) => MediaQuery.disableAnimationsOf(context)
      ? _pages.jumpToPage(page)
      : _pages.animateToPage(page, duration: AppMotion.screen, curve: AppMotion.curve);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Decoded up front, so no page's illustration pops in as it slides on.
    for (final (_, image) in onboardingPages) {
      precacheImage(AssetImage(image), context);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final still = MediaQuery.disableAnimationsOf(context);
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Stack(
        children: [
          const Positioned.fill(child: _Backdrop()),
          Padding(
            padding: EdgeInsets.fromLTRB(0, pad.top + AppSpace.s8, 0, pad.bottom + AppSpace.s20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: kHit,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: AnimatedOpacity(
                      opacity: _last ? 0 : 1,
                      duration: still ? Duration.zero : AppMotion.base,
                      child: IgnorePointer(
                        ignoring: _last,
                        child: Pressable(
                          onTap: _finish,
                          haptic: true,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpace.page, vertical: AppSpace.s12),
                            child: AppText(context.t('onboard.skip'), style: AppType.rowValue, color: AppColors.muted),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: Stack(
                    children: [
                      PageView.builder(
                        controller: _pages,
                        itemCount: onboardingPages.length,
                        onPageChanged: (i) {
                          HapticFeedback.selectionClick(); // a tick as each page arrives, swiped or from a dot
                          setState(() => _page = i);
                        },
                        itemBuilder: (context, i) => _Page(number: onboardingPages[i].$1, image: onboardingPages[i].$2),
                      ),
                      // The dots stay put between the illustration and the text while the pages slide:
                      // the hidden copy of the text below them takes the same height as on the pages.
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Column(
                          children: [
                            _Dots(page: _page, onTap: _goTo),
                            const SizedBox(height: _Page.dotsGap),
                            const Visibility(
                              visible: false,
                              maintainSize: true,
                              maintainAnimation: true,
                              maintainState: true,
                              child: Padding(
                                padding: EdgeInsets.symmetric(horizontal: AppSpace.page),
                                child: ExcludeSemantics(child: _TallestText()),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpace.s24),
                // Room for the button on every page, so nothing moves when it shows on the last one.
                SizedBox(
                  height: AppSize.buttonHeight,
                  child: Center(
                    child: AnimatedOpacity(
                      opacity: _last ? 1 : 0,
                      duration: still ? Duration.zero : AppMotion.base,
                      child: IgnorePointer(
                        ignoring: !_last,
                        child: ExcludeSemantics(
                          excluding: !_last,
                          // Full width, inside the page margins like the text above it.
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
                            child: SizedBox(
                              width: double.infinity,
                              child: AppButton(label: context.t('onboard.start'), onTap: _finish),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Which page is up. A dot can be tapped to go to its page.
class _Dots extends StatelessWidget {
  const _Dots({required this.page, required this.onTap});
  final int page;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.t('onboard.step', {'n': page + 1, 'total': onboardingPages.length}),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < onboardingPages.length; i++)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onTap(i),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.base,
                curve: AppMotion.curve,
                width: i == page ? 24 : 8,
                height: _Page.dotsHeight,
                decoration: BoxDecoration(
                  color: i == page ? AppColors.ink : AppColors.faint,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _Page extends StatelessWidget {
  const _Page({required this.number, required this.image});
  final int number;
  final String image;

  static const dotsHeight = 8.0;
  static const dotsGap = AppSpace.s24; // between the dots and the title
  static const _ratio = 4 / 5; // the illustrations' shape: never stretched or cropped

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: AppSpace.page),
    child: Column(
      children: [
        // The illustration in a 4:5 area, centred, as large as the room allows. On a short screen it
        // narrows, so it is never cut.
        Expanded(
          child: LayoutBuilder(
            builder: (context, box) {
              final width = box.maxWidth.clamp(0.0, box.maxHeight * _ratio);
              return Center(
                child: SizedBox(
                  width: width,
                  height: width / _ratio,
                  child: Image.asset(image, fit: BoxFit.contain, excludeFromSemantics: true),
                ),
              );
            },
          ),
        ),
        // Room for the dots, which are laid over the pages and stay put as they slide.
        const SizedBox(height: AppSpace.s16 + dotsHeight + dotsGap),
        // As tall as the longest page's text, so every page is laid out the same.
        Stack(
          alignment: Alignment.topCenter,
          children: [
            const Visibility(
              visible: false,
              maintainSize: true,
              maintainAnimation: true,
              maintainState: true,
              child: ExcludeSemantics(child: _TallestText()),
            ),
            _Text(number: number),
          ],
        ),
      ],
    ),
  );
}

/// Every page's text laid over each other: as tall as the longest one.
class _TallestText extends StatelessWidget {
  const _TallestText();

  @override
  Widget build(BuildContext context) => Stack(children: [for (final (n, _) in onboardingPages) _Text(number: n)]);
}

/// A page's title and the sentence under it, centred.
class _Text extends StatelessWidget {
  const _Text({required this.number});
  final int number;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Column(
      children: [
        Semantics(
          header: true,
          child: AppText(
            context.t('onboard.$number.title'),
            style: AppType.onboardingTitle.copyWith(fontWeight: FontWeight.w600),
            align: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpace.s10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
          child: AppText(
            context.t('onboard.$number.body'),
            style: AppType.body,
            color: AppColors.muted,
            align: TextAlign.center,
          ),
        ),
      ],
    ),
  );
}

/// The tour's background: in light mode, soft washes of the app's light greens, and a hint of the
/// route blue, like light through leaves; in dark mode, none. It stays still while the pages slide.
class _Backdrop extends StatelessWidget {
  const _Backdrop();

  static Widget _wash(Alignment at, double size, Color color) => Align(
    alignment: at,
    child: FractionallySizedBox(
      widthFactor: size,
      heightFactor: size * 0.62,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)])),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    // Dark mode: the plain dark surface, no washes.
    if (AppColors.palette.dark) return const SizedBox.shrink();
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          _wash(const Alignment(-1.1, -0.85), 1.5, AppColors.truckPath.withValues(alpha: 0.16)),
          _wash(const Alignment(1.0, -0.2), 1.4, AppColors.hero.withValues(alpha: 0.38)),
          _wash(const Alignment(-0.9, 0.75), 1.6, AppColors.heroStart.withValues(alpha: 0.75)),
          _wash(const Alignment(1.0, 1.05), 1.2, AppColors.leaf.withValues(alpha: 0.14)),
        ],
      ),
    );
  }
}
