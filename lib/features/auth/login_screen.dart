import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../theme/type.dart';
import '../../ui/app_button.dart';
import '../../ui/app_input.dart';
import '../../ui/app_text.dart';
import '../../ui/pressable.dart';
import '../../ui/toast.dart';
import 'auth_service.dart';
import 'auth_widgets.dart';

/// Log in with a mobile number and password.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _mobile = TextEditingController(), _password = TextEditingController();
  bool _mobileError = false, _passwordError = false, _busy = false;

  @override
  void dispose() {
    _mobile.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final mobile = normaliseMobile(_mobile.text);
    setState(() {
      _mobileError = mobile == null;
      _passwordError = _password.text.isEmpty;
    });
    if (mobile == null || _passwordError) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _busy = true);
    final toast = ToastHost.of(context), router = GoRouter.of(context), failed = context.t('auth.failed');
    var ok = false;
    try {
      ok = await ref.read(authServiceProvider).signIn(mobile: mobile, password: _password.text);
    } on Object {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return toast.show(failed);
    ref.read(sessionProvider.notifier).signIn();
    router.go('/home');
  }

  void _useDemo() {
    FocusManager.instance.primaryFocus?.unfocus();
    ref.read(sessionProvider.notifier).signIn();
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) => AuthPage(
    title: context.t('auth.login.title'),
    subtitle: context.t('auth.login.sub'),
    children: [
      AuthField(
        label: context.t('auth.mobile'),
        required: true,
        error: _mobileError ? context.t('auth.mobile.error') : null,
        input: AppInput(
          hint: context.t('auth.mobile.hint'),
          controller: _mobile,
          error: _mobileError,
          keyboard: TextInputType.phone,
          action: TextInputAction.next,
          prefix: const DialCode(),
          formatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d +]')), LengthLimitingTextInputFormatter(16)],
          onChanged: (_) => _mobileError ? setState(() => _mobileError = false) : null,
        ),
      ),
      AuthField(
        label: context.t('auth.password'),
        required: true,
        error: _passwordError ? context.t('auth.password.error') : null,
        input: PasswordInput(
          controller: _password,
          hint: context.t('auth.password.hint'),
          error: _passwordError,
          onSubmitted: _submit,
        ),
      ),
      Align(
        alignment: Alignment.centerRight,
        child: Pressable(
          onTap: () => ToastHost.of(context).show(context.t('profile.soon')),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s14),
            child: AppText(context.t('auth.login.forgot'), style: AppType.rowValue, color: AppColors.muted),
          ),
        ),
      ),
      const SizedBox(height: AppSpace.s8),
      AppButton(label: context.t('auth.login.action'), onTap: _busy ? null : _submit),
      const SizedBox(height: AppSpace.s12),
      AuthSwitch(
        question: context.t('auth.login.new'),
        action: context.t('auth.login.create'),
        onTap: () => context.push('/signup'),
      ),
      // Only while there is no council server: straight in with the demo profile.
      if (ref.watch(authServiceProvider) is DemoAuthService) ...[
        const SizedBox(height: AppSpace.s4),
        DemoAccountButton(onTap: _busy ? null : _useDemo),
      ],
    ],
  );
}
