import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_sheet.dart';
import '../../ui/app_text.dart';
import '../../ui/pressable.dart';
import '../../widgets/colombo_skyline.dart';
import '../../widgets/soft_backdrop.dart';
import 'brand_mark.dart';

/// The look the pages before Home share: the splash's soft washes of colour behind [child],
/// which ends in a [DeepPanel] at the foot of the screen.
class AuthBackdrop extends StatelessWidget {
  const AuthBackdrop({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: (AppColors.palette.dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
      statusBarColor: AppColors.transparent,
      systemNavigationBarColor: AppColors.deep, // the panel runs to the screen's edge
      systemNavigationBarIconBrightness: Brightness.light,
    ),
    child: ColoredBox(
      color: AppColors.surface,
      child: Stack(
        children: [
          // Outside the Scaffold, so the drawing keeps its place when the keyboard opens.
          const Positioned.fill(child: SoftBackdrop(inDark: true)),
          Scaffold(backgroundColor: AppColors.transparent, body: child),
        ],
      ),
    ),
  );
}

/// The dark panel at the foot of the page, like a bottom sheet: it slides up once, when the page opens
/// (still with Reduce motion), and is part of the page, so it can't be dragged away. The Colombo
/// [skyline] runs along its own foot, behind the last of the [children].
class DeepPanel extends StatelessWidget {
  const DeepPanel({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.step,
    this.skyline = true,
  });
  final String title, subtitle;
  final List<Widget> children;
  final int? step;
  final bool skyline;

  /// How much of the skyline shows clear below the form; the rest rises behind it.
  static const _clear = 76.0;

  @override
  Widget build(BuildContext context) {
    final foot = MediaQuery.paddingOf(context).bottom;
    final form = Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpace.page,
        AppSpace.s24,
        AppSpace.page,
        foot + (skyline ? _clear : AppSpace.s20),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (step case final n?) ...[
            AppText(
              context.t('onboard.step', {'n': n, 'total': AuthPage.steps}),
              style: AppType.rowValue,
              color: AppColors.onDeepMuted,
            ),
            const SizedBox(height: AppSpace.s4),
          ],
          Semantics(
            header: true,
            child: AppText(title, style: AppType.sheetTitle, color: AppColors.onDeep),
          ),
          const SizedBox(height: AppSpace.s4),
          AppText(subtitle, style: AppType.body, color: AppColors.onDeepMuted),
          ...children,
        ],
      ),
    );
    final panel = Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        color: AppColors.deep,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.navBar)),
      ),
      child: Stack(
        children: [
          if (skyline)
            Positioned(left: 0, right: 0, bottom: foot + AppSpace.s4, child: const ColomboSkyline(onDeep: true)),
          form,
        ],
      ),
    );
    if (MediaQuery.disableAnimationsOf(context)) return panel;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: AppMotion.enter,
      curve: AppMotion.curve,
      child: panel,
      builder: (context, t, child) => FractionalTranslation(translation: Offset(0, t), child: child),
    );
  }
}

/// The frame of Sign in, the code, and account set-up: the logo and, where there is room, the app's
/// name, over a [DeepPanel] with the page's title, a line under it and the form. A long form scrolls, logo and all, up to the status bar. Account set-up gives its [step].
class AuthPage extends StatelessWidget {
  const AuthPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.step,
    this.action,
  });

  /// Account set-up: the details and the terms.
  static const steps = 2;

  final String title, subtitle;
  final List<Widget> children;
  final int? step;
  final Widget? action; // in the top right corner, such as a [MoreButton]

  @override
  Widget build(BuildContext context) => AuthBackdrop(
    child: Padding(
      padding: EdgeInsets.only(top: MediaQuery.paddingOf(context).top),
      child: LayoutBuilder(
        builder: (context, box) {
          // A small screen, or the keyboard is open: only a small logo and no skyline, so the form has
          // the room.
          final tall = box.maxHeight >= 640, roomy = tall && step == null;
          return SingleChildScrollView(
            physics: const ClampingScrollPhysics(), // no bounce: it would lift the panel off the screen's edge
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: Stack(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox.shrink(), // centres the logo in the room above the panel
                      Padding(
                        padding: const EdgeInsets.fromLTRB(AppSpace.page, AppSpace.s8, AppSpace.page, AppSpace.s12),
                        child: Column(
                          children: [
                            BrandMark(size: roomy ? 112 : 72, semanticLabel: context.t('splash.title')),
                            if (roomy)
                              AppText(context.t('splash.title'), style: AppType.brandTitle, align: TextAlign.center),
                          ],
                        ),
                      ),
                      DeepPanel(step: step, title: title, subtitle: subtitle, skyline: tall, children: children),
                    ],
                  ),
                ),
                if (action != null) Positioned(top: AppSpace.s4, right: AppSpace.s14, child: action!),
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// The three dots in the page's top right corner: opens a sheet with what few people need.
class MoreButton extends StatelessWidget {
  const MoreButton({super.key, required this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    haptic: true,
    semanticLabel: context.t('auth.more'),
    child: SizedBox(
      width: kHit,
      height: kHit,
      child: Center(
        child: Container(
          width: AppSize.roundButton,
          height: AppSize.roundButton,
          decoration: BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
          child: const Center(child: AppIcon('more')),
        ),
      ),
    ),
  );
}

/// A label, its input, and the reason under it while the value is wrong.
class AuthField extends StatelessWidget {
  const AuthField({super.key, required this.label, required this.input, this.error, this.required = false});
  final String label;
  final Widget input;
  final String? error;
  final bool required; // a red asterisk after the label

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpace.s14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: AppSpace.s4, bottom: AppSpace.s6),
          child: Text.rich(
            TextSpan(
              text: label,
              children: [
                if (required)
                  const TextSpan(
                    text: ' *',
                    style: TextStyle(color: AppColors.onDeepDanger),
                  ),
              ],
            ),
            style: AppType.rowTitle.copyWith(color: AppColors.onDeep),
            semanticsLabel: label,
          ),
        ),
        Semantics(label: label, child: input),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(left: AppSpace.s4, top: AppSpace.s6),
            child: Semantics(
              liveRegion: true,
              child: AppText(error!, style: AppType.caption, color: AppColors.onDeepDanger),
            ),
          ),
      ],
    ),
  );
}

/// "+94" in front of the mobile number.
class DialCode extends StatelessWidget {
  const DialCode({super.key});
  @override
  Widget build(BuildContext context) => AppText('+94', style: AppType.body, color: AppColors.onDeepMuted);
}

/// "Don't have an account?  Sign up": a question and the link that answers it.
class AuthSwitch extends StatelessWidget {
  const AuthSwitch({super.key, required this.question, required this.action, required this.onTap});
  final String question, action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      AppText(question, style: AppType.body, color: AppColors.onDeepMuted),
      Pressable(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s12),
          child: AppText(action, style: AppType.rowValue, color: AppColors.onDeep),
        ),
      ),
    ],
  );
}

/// Asks first, then logs out and shows the welcome. Used by Profile and by Alerts & settings.
Future<void> logOut(BuildContext context, WidgetRef ref) async {
  final t = Strings.instance, router = GoRouter.of(context);
  final ok = await showConfirm(
    context,
    title: t.t('auth.logout.ask'),
    body: t.t('auth.logout.body'),
    confirm: t.t('profile.signOut'),
    cancel: t.t('action.cancel'),
  );
  if (!ok) return;
  ref.read(sessionProvider.notifier).signOut();
  router.go('/welcome');
}
