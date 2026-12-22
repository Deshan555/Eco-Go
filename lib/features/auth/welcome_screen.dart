import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_text.dart';
import 'auth_widgets.dart';
import 'brand_mark.dart';

/// Where someone who is not signed in starts, after the splash and in its look: the logo and name,
/// and a small dark panel ([DeepPanel]) that slides up from the foot, like a bottom sheet, with Sign up and
/// Sign in.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => AuthBackdrop(
    child: Column(
      children: [
        Expanded(
          child: SafeArea(
            bottom: false,
            child: LayoutBuilder(
              // Shrinks to fit on small screens or with large text, as on the splash.
              builder: (context, box) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(AppSpace.page),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: SizedBox(width: box.maxWidth - 2 * AppSpace.page, child: const _Brand()),
                  ),
                ),
              ),
            ),
          ),
        ),
        DeepPanel(
          title: context.t('welcome.title'),
          subtitle: context.t('welcome.sub'),
          children: [
            const SizedBox(height: AppSpace.s20),
            AppButton(
              label: context.t('auth.login.create'),
              variant: ButtonVariant.deep,
              onTap: () => context.push('/signup'),
            ),
            const SizedBox(height: AppSpace.s10),
            AppButton(
              label: context.t('auth.signup.login'),
              variant: ButtonVariant.deepQuiet,
              haptic: true,
              onTap: () => context.push('/login'),
            ),
          ],
        ),
      ],
    ),
  );
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      BrandMark(size: 160, semanticLabel: context.t('splash.title')),
      AppText(context.t('splash.title'), style: AppType.brandTitle, align: TextAlign.center),
      const SizedBox(height: AppSpace.s8),
      AppText(context.t('splash.council'), style: AppType.lead, color: AppColors.muted, align: TextAlign.center),
    ],
  );
}
