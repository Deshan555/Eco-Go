import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_card.dart';
import '../../ui/app_icon.dart';
import '../../ui/app_text.dart';
import '../../ui/pressable.dart';
import '../../ui/toast.dart';
import '../../widgets/avatar.dart' show avatarForName;
import 'auth_service.dart';
import 'auth_widgets.dart';

/// The parts of the terms: `terms.<id>.title` and `.body`. Draft wording, until the council supplies its own.
const termsParts = ['details', 'times', 'reports'];

/// Account set-up, the last step: the terms and conditions, and a box to tick. Agreeing creates the account.
class TermsScreen extends ConsumerStatefulWidget {
  const TermsScreen({super.key});
  @override
  ConsumerState<TermsScreen> createState() => _TermsScreenState();
}

class _TermsScreenState extends ConsumerState<TermsScreen> {
  bool _agreed = false, _busy = false;

  Future<void> _submit() async {
    final draft = ref.read(signupProvider), mobile = draft.mobile;
    if (_busy || mobile == null || !draft.verified) return;
    setState(() => _busy = true);
    final toast = ToastHost.of(context), router = GoRouter.of(context), failed = context.t('auth.signup.failed');
    var ok = false;
    try {
      ok = await ref
          .read(authServiceProvider)
          .signUp(
            mobile: mobile,
            firstName: draft.firstName,
            lastName: draft.lastName,
            email: draft.email,
            locale: ref.read(profileProvider).locale,
          );
    } on Object {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return toast.show(failed);
    ref
        .read(profileProvider.notifier)
        .setIdentity(name: '${draft.firstName} ${draft.lastName}', phone: formatMobile(mobile), email: draft.email);
    ref.read(profileProvider.notifier).startAddress();
    // A first picture, whoever used this phone before; it can be changed in Profile.
    ref.read(profileProvider.notifier).setPicture(avatarForName(firstName: draft.firstName, lastName: draft.lastName));
    ref.read(signupProvider.notifier).clear();
    // Next: choose the collection address, which opens over Home.
    ref.read(sessionProvider.notifier).signUp();
    router.go('/home');
  }

  @override
  Widget build(BuildContext context) => AuthPage(
    step: 2,
    title: context.t('terms.title'),
    subtitle: context.t('terms.sub'),
    children: [
      const SizedBox(height: AppSpace.s14),
      AppCard(
        color: AppColors.deepGlass,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final id in termsParts) ...[
              AppText(context.t('terms.$id.title'), style: AppType.rowTitle, color: AppColors.onDeep),
              const SizedBox(height: AppSpace.s4),
              AppText(context.t('terms.$id.body'), style: AppType.support, color: AppColors.onDeepMuted),
              const SizedBox(height: AppSpace.s16),
            ],
            AppText(context.t('profile.row.privacy'), style: AppType.rowTitle, color: AppColors.onDeep),
            const SizedBox(height: AppSpace.s4),
            AppText(
              '${context.t('privacy.line1')} ${context.t('privacy.line2')}',
              style: AppType.support,
              color: AppColors.onDeepMuted,
            ),
          ],
        ),
      ),
      const SizedBox(height: AppSpace.s8),
      MergeSemantics(
        child: Semantics(
          checked: _agreed,
          child: Pressable(
            button: false,
            onTap: () => setState(() => _agreed = !_agreed),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s12),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: AppMotion.base,
                    curve: AppMotion.curve,
                    width: AppSize.iconAlone,
                    height: AppSize.iconAlone,
                    decoration: BoxDecoration(
                      color: _agreed ? AppColors.onDeep : AppColors.deepGlass,
                      borderRadius: BorderRadius.circular(AppSpace.s6),
                      border: Border.all(color: _agreed ? AppColors.onDeep : AppColors.onDeepMuted, width: 1.4),
                    ),
                    child: _agreed ? const AppIcon('check', size: 16, color: AppColors.deep) : null,
                  ),
                  const SizedBox(width: AppSpace.s12),
                  Expanded(
                    child: AppText(context.t('terms.agree'), style: AppType.body, color: AppColors.onDeep),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: AppSpace.s8),
      AppButton(
        label: context.t('terms.action'),
        variant: ButtonVariant.deep,
        onTap: _agreed && !_busy ? _submit : null,
      ),
    ],
  );
}
