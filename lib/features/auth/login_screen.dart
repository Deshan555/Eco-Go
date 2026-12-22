import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/stores/stores.dart';
import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/app_button.dart';
import '../../ui/app_input.dart';
import '../../ui/app_sheet.dart';
import '../../ui/toast.dart';
import 'auth_service.dart';
import 'auth_widgets.dart';

/// Sign in: the mobile number a 6-digit code is sent to, and the way to Sign up.
class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});
  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _mobile = TextEditingController();
  bool _error = false, _busy = false;

  @override
  void dispose() {
    _mobile.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final mobile = normaliseMobile(_mobile.text);
    setState(() => _error = mobile == null);
    if (mobile == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _busy = true);
    final toast = ToastHost.of(context), router = GoRouter.of(context), failed = context.t('auth.code.failed');
    var ok = false;
    try {
      ok = await ref.read(authServiceProvider).sendCode(mobile: mobile);
    } on Object {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return toast.show(failed);
    ref.read(signupProvider.notifier).start(mobile);
    router.push('/otp');
  }

  /// The three dots: the demo account, straight in with the demo profile.
  Future<void> _more() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final demo = await showAppSheet<bool>(
      context,
      title: context.t('auth.more'),
      builder: (context) =>
          SheetRow(icon: 'play', title: context.t('auth.demo'), onTap: () => Navigator.of(context).pop(true)),
    );
    if (demo != true || !mounted) return;
    ref.read(sessionProvider.notifier).signIn();
    context.go('/home');
  }

  @override
  Widget build(BuildContext context) => AuthPage(
    title: context.t('auth.login.title'),
    subtitle: context.t('auth.login.sub'),
    // Only while there is no council server.
    action: ref.watch(authServiceProvider) is DemoAuthService ? MoreButton(onTap: _busy ? null : _more) : null,
    children: [
      AuthField(
        label: context.t('auth.mobile'),
        required: true,
        error: _error ? context.t('auth.mobile.error') : null,
        input: AppInput(
          hint: context.t('auth.mobile.hint'),
          controller: _mobile,
          onDeep: true,
          error: _error,
          keyboard: TextInputType.phone,
          action: TextInputAction.done,
          prefix: const DialCode(),
          formatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d +]')), LengthLimitingTextInputFormatter(16)],
          onChanged: (_) => _error ? setState(() => _error = false) : null,
          onSubmitted: (_) => _submit(),
        ),
      ),
      const SizedBox(height: AppSpace.s20),
      AppButton(label: context.t('auth.login.action'), variant: ButtonVariant.deep, onTap: _busy ? null : _submit),
      const SizedBox(height: AppSpace.s12),
      AuthSwitch(
        question: context.t('auth.login.new'),
        action: context.t('auth.login.create'),
        onTap: () => context.pushReplacement('/signup'), // back leads to the welcome
      ),
    ],
  );
}
