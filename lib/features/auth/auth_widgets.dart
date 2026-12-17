import 'dart:math' as math;

import 'package:flutter/material.dart' show Scaffold;
import 'package:flutter/services.dart' show SystemUiOverlayStyle, TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_input.dart';
import '../../ui/app_sheet.dart';
import '../../ui/app_text.dart';
import '../../ui/pressable.dart';
import '../../widgets/mirrored_skyline.dart';
import 'brand_mark.dart';

/// The frame Log in and Create account share: the logo and the app's name centred at the top, the
/// page's title and a line under it, then the form; the Colombo skyline and its reflection run along
/// the foot, under the form when it is long. The top fades and rises in when the page opens.
///
/// With [skylineBehind] the skyline is instead pinned to the foot of the screen, faint, and the form
/// scrolls over it: for a long form (Create account) that would otherwise push it off the screen.
class AuthPage extends StatelessWidget {
  const AuthPage({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.skylineBehind = false,
  });
  final String title, subtitle;
  final List<Widget> children;
  final bool skylineBehind;

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.paddingOf(context);
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final dark = AppColors.bg.computeLuminance() < 0.3;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark).copyWith(
        statusBarColor: AppColors.transparent,
        systemNavigationBarColor: AppColors.bg,
      ),
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: LayoutBuilder(
          builder: (context, box) {
            final skyline = math.min(box.maxWidth - 2 * AppSpace.s12, 560.0);
            final art = SizedBox(
              width: skyline,
              child: MirroredSkyline(cacheWidth: (skyline * dpr).round()),
            );
            final scroll = CustomScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(AppSpace.page, pad.top + AppSpace.s20, AppSpace.page, 0),
                  // One box, not a lazy list: a short form, and its fields keep focus when scrolled off.
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Arrive(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Center(child: BrandMark(size: 128, semanticLabel: context.t('splash.title'))),
                              AppText(context.t('splash.title'), style: AppType.brandTitle, align: TextAlign.center),
                              const SizedBox(height: AppSpace.s24),
                              Semantics(header: true, child: AppText(title, style: AppType.onboardingTitle)),
                              const SizedBox(height: AppSpace.s6),
                              AppText(subtitle, style: AppType.body, color: AppColors.muted),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpace.s6),
                        ...children,
                      ],
                    ),
                  ),
                ),
                if (skylineBehind)
                  // Room below the last line so it can scroll clear of the home indicator.
                  SliverToBoxAdapter(child: SizedBox(height: pad.bottom + AppSpace.s24))
                else
                  // The skyline: at the foot of the screen when the form is short, after it when it is long.
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Padding(
                      padding: EdgeInsets.only(top: AppSpace.s12, bottom: pad.bottom + AppSpace.s4),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: Opacity(opacity: dark ? 0.55 : 0.9, child: art),
                      ),
                    ),
                  ),
              ],
            );
            if (!skylineBehind) return scroll;
            // The skyline stays at the foot of the screen, faint, and the form scrolls over it. It keeps
            // its place behind the keyboard rather than riding up above it.
            return Stack(
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: pad.bottom + AppSpace.s4 - MediaQuery.viewInsetsOf(context).bottom,
                  child: IgnorePointer(
                    child: Center(
                      child: Opacity(opacity: dark ? 0.14 : 0.22, child: art),
                    ),
                  ),
                ),
                scroll,
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Fades [child] in and lifts it 12 px into place once, when the page opens. Still with Reduce motion.
class _Arrive extends StatelessWidget {
  const _Arrive({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppMotion.screen,
      curve: AppMotion.curve,
      child: child,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 12 * (1 - t)), child: child),
      ),
    );
  }
}

/// "Use the demo account": an outlined pill that logs straight in with the demo profile.
class DemoAccountButton extends StatelessWidget {
  const DemoAccountButton({super.key, required this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = context.t('auth.demo');
    return Center(
      child: Pressable(
        onTap: onTap,
        semanticLabel: label,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSize.segHeight + 4),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s20, vertical: AppSpace.s10),
          decoration: BoxDecoration(
            color: AppColors.bg,
            borderRadius: BorderRadius.circular(AppRadius.pill),
            border: Border.all(color: AppColors.muted.withValues(alpha: 0.6)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppIcon('play'),
              const SizedBox(width: AppSpace.s12),
              Flexible(
                child: AppText(label, style: AppType.button, align: TextAlign.center),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
                  TextSpan(
                    text: ' *',
                    style: TextStyle(color: AppColors.danger),
                  ),
              ],
            ),
            style: AppType.rowTitle.copyWith(color: AppColors.ink),
            semanticsLabel: label,
          ),
        ),
        Semantics(label: label, child: input),
        if (error != null)
          Padding(
            padding: const EdgeInsets.only(left: AppSpace.s4, top: AppSpace.s6),
            child: Semantics(
              liveRegion: true,
              child: AppText(error!, style: AppType.caption, color: AppColors.danger),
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
  Widget build(BuildContext context) => AppText('+94', style: AppType.body, color: AppColors.muted);
}

/// A password input with a show / hide button.
class PasswordInput extends StatefulWidget {
  const PasswordInput({super.key, required this.controller, required this.hint, this.error = false, this.onSubmitted});
  final TextEditingController controller;
  final String hint;
  final bool error;
  final VoidCallback? onSubmitted;

  @override
  State<PasswordInput> createState() => _PasswordInputState();
}

class _PasswordInputState extends State<PasswordInput> {
  bool _hidden = true;

  @override
  Widget build(BuildContext context) => AppInput(
    hint: widget.hint,
    controller: widget.controller,
    error: widget.error,
    obscure: _hidden,
    keyboard: TextInputType.visiblePassword,
    action: TextInputAction.done,
    onSubmitted: (_) => widget.onSubmitted?.call(),
    suffix: Pressable(
      onTap: () => setState(() => _hidden = !_hidden),
      semanticLabel: context.t(_hidden ? 'auth.password.show' : 'auth.password.hide'),
      child: SizedBox(
        width: kHit,
        height: kHit,
        child: Center(child: AppIcon(_hidden ? 'eye' : 'eyeOff', size: 20, color: AppColors.muted)),
      ),
    ),
  );
}

/// "New to CMC: Eco Track?  Create account": a question and the link that answers it.
class AuthSwitch extends StatelessWidget {
  const AuthSwitch({super.key, required this.question, required this.action, required this.onTap});
  final String question, action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      AppText(question, style: AppType.body, color: AppColors.muted),
      Pressable(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.s8, vertical: AppSpace.s12),
          child: AppText(action, style: AppType.rowValue),
        ),
      ),
    ],
  );
}

/// Asks first, then logs out and shows Log in. Used by Profile and by Alerts & settings.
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
  router.go('/login');
}
