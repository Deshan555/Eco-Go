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
import '../../widgets/soft_backdrop.dart';

/// The pages in order: each one's number, which picks its strings (`onboard.N.title`, `.body`), and its
/// illustration, 4:5 with a transparent background. Add a page here and its two strings in en.json.
const onboardingPages = <(int, String)>[
  (1, 'assets/images/onboarding/1.webp'),
  (2, 'assets/images/onboarding/2.webp'),
  (3, 'assets/images/onboarding/3.webp'),
  (4, 'assets/images/onboarding/4.webp'),
];

/// The onboarding: everyone sees it once, when the app first opens after a fresh install, before Sign up
/// and Sign in. What the app does, one idea a page, on a light backdrop with soft green washes. Swipe
/// from page to page; the last has Continue. Skip leaves at once. Both lead to the welcome. The
/// language is chosen in Profile, not here.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pages = PageController(keepPage: false); // always from page 1, also when replayed
  int _page = 0;

  static final _count = onboardingPages.length;

  bool get _last => _page == _count - 1;

  void _finish() {
    ref.read(sessionProvider.notifier).finishIntro();
    // Replayed from Developer options while signed in: back to the app.
    context.go(ref.read(sessionProvider).signedIn ? '/home' : '/welcome');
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
          const Positioned.fill(child: SoftBackdrop()),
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
                        itemCount: _count,
                        onPageChanged: (i) {
                          HapticFeedback.selectionClick(); // a tick as each page arrives, swiped or from a dot
                          setState(() => _page = i);
                        },
                        itemBuilder: (context, i) =>
                            _Page(id: '${onboardingPages[i].$1}', image: onboardingPages[i].$2),
                      ),
                      // The dots stay put between the illustration and the text while the pages slide:
                      // the hidden copy of the text below them takes the same height as on the pages.
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        child: Column(
                          children: [
                            _Dots(page: _page, count: _count, onTap: _goTo),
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
                // Room for the button on every page, so nothing moves when it comes and goes.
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
  const _Dots({required this.page, required this.count, required this.onTap});
  final int page, count;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    label: context.t('onboard.step', {'n': page + 1, 'total': count}),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < count; i++)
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
  const _Page({required this.id, required this.image});
  final String id; // picks its strings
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
            _Text(id: id),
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
  Widget build(BuildContext context) => Stack(children: [for (final (n, _) in onboardingPages) _Text(id: '$n')]);
}

/// A page's title and the sentence under it, centred.
class _Text extends StatelessWidget {
  const _Text({required this.id});
  final String id;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: Column(
      children: [
        Semantics(
          header: true,
          child: AppText(
            context.t('onboard.$id.title'),
            style: AppType.onboardingTitle.copyWith(fontWeight: FontWeight.w600),
            align: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpace.s10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s12),
          child: AppText(
            context.t('onboard.$id.body'),
            style: AppType.body,
            color: AppColors.muted,
            align: TextAlign.center,
          ),
        ),
      ],
    ),
  );
}
