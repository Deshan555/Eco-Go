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
import '../../ui/toast.dart';
import 'auth_service.dart';
import 'auth_widgets.dart';

/// Create an account: name, mobile number, NIC, an optional email, and a password.
/// The details become the profile shown in My details.
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});
  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _name = TextEditingController(), _mobile = TextEditingController(), _nic = TextEditingController();
  final _email = TextEditingController(), _password = TextEditingController();
  final _errors = <String>{}; // the fields that failed the last check
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_name, _mobile, _nic, _email, _password]) {
      c.dispose();
    }
    super.dispose();
  }

  void _clear(String field) {
    if (_errors.contains(field)) setState(() => _errors.remove(field));
  }

  Future<void> _submit() async {
    if (_busy) return;
    final name = _name.text.trim(), email = _email.text.trim(), nic = _nic.text.trim().toUpperCase();
    final mobile = normaliseMobile(_mobile.text);
    setState(() {
      _errors
        ..clear()
        ..addAll([
          if (name.length < 2) 'name',
          if (mobile == null) 'mobile',
          if (!validNic(nic)) 'nic',
          if (email.isNotEmpty && !validEmail(email)) 'email',
          if (_password.text.length < minPasswordLength) 'password',
        ]);
    });
    if (_errors.isNotEmpty || mobile == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _busy = true);
    final toast = ToastHost.of(context), router = GoRouter.of(context), failed = context.t('auth.failed');
    var ok = false;
    try {
      ok = await ref
          .read(authServiceProvider)
          .signUp(name: name, mobile: mobile, nic: nic, email: email, password: _password.text);
    } on Object {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return toast.show(failed);
    ref.read(profileProvider.notifier).setIdentity(name: name, phone: formatMobile(mobile), nic: nic, email: email);
    // Next: choose the collection address, then the tour of the tabs (the first time on this phone).
    ref.read(sessionProvider.notifier).signUp();
    router.go('/home');
  }

  String? _error(String field, String key) => _errors.contains(field) ? context.t(key) : null;

  @override
  Widget build(BuildContext context) => AuthPage(
    skylineBehind: true,
    title: context.t('auth.signup.title'),
    subtitle: context.t('auth.signup.sub'),
    children: [
      AuthField(
        label: context.t('auth.name'),
        required: true,
        error: _error('name', 'auth.name.error'),
        input: AppInput(
          hint: context.t('auth.name.hint'),
          controller: _name,
          error: _errors.contains('name'),
          keyboard: TextInputType.name,
          capitalization: TextCapitalization.words,
          action: TextInputAction.next,
          onChanged: (_) => _clear('name'),
        ),
      ),
      AuthField(
        label: context.t('auth.mobile'),
        required: true,
        error: _error('mobile', 'auth.mobile.error'),
        input: AppInput(
          hint: context.t('auth.mobile.hint'),
          controller: _mobile,
          error: _errors.contains('mobile'),
          keyboard: TextInputType.phone,
          action: TextInputAction.next,
          prefix: const DialCode(),
          formatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d +]')), LengthLimitingTextInputFormatter(16)],
          onChanged: (_) => _clear('mobile'),
        ),
      ),
      AuthField(
        label: context.t('auth.nic'),
        required: true,
        error: _error('nic', 'auth.nic.error'),
        input: AppInput(
          hint: context.t('auth.nic.hint'),
          controller: _nic,
          error: _errors.contains('nic'),
          capitalization: TextCapitalization.characters,
          action: TextInputAction.next,
          formatters: [FilteringTextInputFormatter.allow(RegExp(r'[\dVvXx]')), LengthLimitingTextInputFormatter(12)],
          onChanged: (_) => _clear('nic'),
        ),
      ),
      AuthField(
        label: context.t('auth.email'),
        error: _error('email', 'auth.email.error'),
        input: AppInput(
          hint: context.t('auth.email.hint'),
          controller: _email,
          error: _errors.contains('email'),
          keyboard: TextInputType.emailAddress,
          action: TextInputAction.next,
          onChanged: (_) => _clear('email'),
        ),
      ),
      AuthField(
        label: context.t('auth.password'),
        required: true,
        error: _error('password', 'auth.password.short'),
        input: PasswordInput(
          controller: _password,
          hint: context.t('auth.password.new'),
          error: _errors.contains('password'),
          onSubmitted: _submit,
        ),
      ),
      const SizedBox(height: AppSpace.s20),
      AppButton(label: context.t('auth.signup.action'), onTap: _busy ? null : _submit),
      const SizedBox(height: AppSpace.s12),
      AppText(context.t('auth.signup.terms'), style: AppType.caption, color: AppColors.muted, align: TextAlign.center),
      AuthSwitch(
        question: context.t('auth.signup.have'),
        action: context.t('auth.signup.login'),
        onTap: () => context.canPop() ? context.pop() : context.go('/login'),
      ),
    ],
  );
}
