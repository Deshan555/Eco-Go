import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../i18n/strings.dart';
import '../../theme/tokens.dart';
import '../../ui/app_button.dart';
import '../../ui/app_input.dart';
import '../../ui/toast.dart';
import 'auth_service.dart';
import 'auth_widgets.dart';

/// Sign up: first name, last name, mobile number, and an optional email. Sign up sends the code;
/// after it come the terms, and agreeing to them creates the account.
/// Someone who came from Sign in with a new number has confirmed it already: no second code is sent.
class SignupScreen extends ConsumerStatefulWidget {
  const SignupScreen({super.key});
  @override
  ConsumerState<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends ConsumerState<SignupScreen> {
  final _first = TextEditingController(), _last = TextEditingController();
  final _mobile = TextEditingController(), _email = TextEditingController();
  final _errors = <String>{}; // the fields that failed the last check
  bool _busy = false;
  late final String? _confirmed; // the number confirmed on Sign in, if that is where this began

  @override
  void initState() {
    super.initState();
    final draft = ref.read(signupProvider);
    _confirmed = draft.verified ? draft.mobile : null;
    if (_confirmed != null) _mobile.text = formatMobile(_confirmed).substring(4); // after "+94 "
  }

  @override
  void dispose() {
    for (final c in [_first, _last, _mobile, _email]) {
      c.dispose();
    }
    super.dispose();
  }

  void _clear(String field) {
    if (_errors.contains(field)) setState(() => _errors.remove(field));
  }

  Future<void> _submit() async {
    if (_busy) return;
    final first = _first.text.trim(), last = _last.text.trim();
    final email = _email.text.trim();
    final mobile = normaliseMobile(_mobile.text);
    setState(() {
      _errors
        ..clear()
        ..addAll([
          if (first.isEmpty) 'first',
          if (last.isEmpty) 'last',
          if (mobile == null) 'mobile',
          if (email.isNotEmpty && !validEmail(email)) 'email',
        ]);
    });
    if (_errors.isNotEmpty || mobile == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    ref.read(signupProvider.notifier).setDetails(mobile: mobile, firstName: first, lastName: last, email: email);
    final router = GoRouter.of(context);
    if (ref.read(signupProvider).verified) {
      router.push('/signup/terms');
      return;
    }
    setState(() => _busy = true);
    final toast = ToastHost.of(context), failed = context.t('auth.code.failed');
    var ok = false;
    try {
      ok = await ref.read(authServiceProvider).sendCode(mobile: mobile);
    } on Object {
      ok = false;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (!ok) return toast.show(failed);
    router.push('/otp');
  }

  Widget _field(
    String id,
    TextEditingController controller, {
    bool required = true,
    TextInputType? keyboard,
    TextCapitalization capitalization = TextCapitalization.none,
    List<TextInputFormatter>? formatters,
    Widget? prefix,
    bool last = false,
  }) => AuthField(
    label: context.t('auth.$id'),
    required: required,
    error: _errors.contains(id) ? context.t('auth.$id.error') : null,
    input: AppInput(
      hint: context.t('auth.$id.hint'),
      controller: controller,
      onDeep: true,
      error: _errors.contains(id),
      keyboard: keyboard,
      capitalization: capitalization,
      formatters: formatters,
      prefix: prefix,
      action: last ? TextInputAction.done : TextInputAction.next,
      onChanged: (_) => _clear(id),
      onSubmitted: last ? (_) => _submit() : null,
    ),
  );

  @override
  Widget build(BuildContext context) => AuthPage(
    step: 1,
    title: context.t('auth.signup.title'),
    subtitle: _confirmed == null
        ? context.t('auth.signup.sub')
        : context.t('auth.signup.new', {'mobile': formatMobile(_confirmed)}),
    children: [
      _field('first', _first, keyboard: TextInputType.name, capitalization: TextCapitalization.words),
      _field('last', _last, keyboard: TextInputType.name, capitalization: TextCapitalization.words),
      _field(
        'mobile',
        _mobile,
        keyboard: TextInputType.phone,
        prefix: const DialCode(),
        formatters: [FilteringTextInputFormatter.allow(RegExp(r'[\d +]')), LengthLimitingTextInputFormatter(16)],
      ),
      _field('email', _email, required: false, keyboard: TextInputType.emailAddress, last: true),
      const SizedBox(height: AppSpace.s20),
      AppButton(label: context.t('auth.signup.action'), variant: ButtonVariant.deep, onTap: _busy ? null : _submit),
      const SizedBox(height: AppSpace.s12),
      AuthSwitch(
        question: context.t('auth.signup.have'),
        action: context.t('auth.signup.login'),
        onTap: () => context.pushReplacement('/login'), // back leads to the welcome
      ),
    ],
  );
}
