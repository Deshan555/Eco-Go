import 'dart:async';

import 'package:flutter/material.dart' show InputBorder, InputDecoration, TextField;
import 'package:flutter/services.dart';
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
import '../../ui/toast.dart';
import 'auth_service.dart';
import 'auth_widgets.dart';

/// The 6-digit code sent to the mobile number. It is checked as soon as the last digit is in.
/// A number with an account goes to Home, from Sign in or Sign up. A new one goes on with its account:
/// to the terms after Sign up, or to the sign-up form after Sign in, which then sends no second code.
class OtpScreen extends ConsumerStatefulWidget {
  const OtpScreen({super.key});
  @override
  ConsumerState<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends ConsumerState<OtpScreen> {
  final _code = TextEditingController();
  late final String _mobile = ref.read(signupProvider).mobile!; // the router opens this page only with a number
  String? _error; // a string key
  bool _busy = false;
  int _wait = 0; // seconds until another code can be asked for
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _countDown();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _countDown() {
    _timer?.cancel();
    _wait = resendAfter.inSeconds;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() => _wait--);
      if (_wait <= 0) timer.cancel();
    });
  }

  void _changed(String code) {
    if (_error != null) setState(() => _error = null);
    if (code.length == codeLength) _submit();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (_code.text.length < codeLength) return setState(() => _error = 'auth.code.short');
    setState(() => _busy = true);
    final toast = ToastHost.of(context), router = GoRouter.of(context), failed = context.t('auth.failed');
    final draft = ref.read(signupProvider), known = context.t('auth.signup.known');
    CodeResult? result;
    try {
      result = await ref.read(authServiceProvider).verifyCode(mobile: _mobile, code: _code.text);
    } on Object {
      result = null;
    }
    if (!mounted) return;
    setState(() => _busy = false);
    switch (result) {
      case null:
        toast.show(failed);
      case CodeResult.wrong:
        _code.clear();
        setState(() => _error = 'auth.code.wrong');
      case CodeResult.existing:
        FocusManager.instance.primaryFocus?.unfocus();
        ref.read(signupProvider.notifier).clear();
        ref.read(sessionProvider.notifier).signIn();
        router.go('/home');
        if (draft.hasDetails) toast.show(known); // they meant to sign up
      case CodeResult.newNumber:
        FocusManager.instance.primaryFocus?.unfocus();
        ref.read(signupProvider.notifier).verified();
        router.pushReplacement(draft.hasDetails ? '/signup/terms' : '/signup'); // back never returns here
    }
  }

  Future<void> _resend() async {
    if (_busy) return;
    setState(() => _busy = true);
    final toast = ToastHost.of(context), sent = context.t('auth.code.sent'), failed = context.t('auth.code.failed');
    var ok = false;
    try {
      ok = await ref.read(authServiceProvider).sendCode(mobile: _mobile);
    } on Object {
      ok = false;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (ok) {
        _error = null;
        _code.clear();
        _countDown();
      }
    });
    toast.show(ok ? sent : failed);
  }

  @override
  Widget build(BuildContext context) {
    final waiting = _wait > 0;
    return AuthPage(
      title: context.t('auth.code.title'),
      subtitle: context.t('auth.code.sub', {'mobile': formatMobile(_mobile)}),
      children: [
        AuthField(
          label: context.t('auth.code'),
          error: _error == null ? null : context.t(_error!),
          input: CodeInput(controller: _code, error: _error != null, onChanged: _changed),
        ),
        if (ref.watch(authServiceProvider) is DemoAuthService)
          Padding(
            padding: const EdgeInsets.only(left: AppSpace.s4, top: AppSpace.s10),
            child: AppText(
              context.t('auth.code.demo', {'code': DemoAuthService.code}),
              style: AppType.caption,
              color: AppColors.onDeepMuted,
            ),
          ),
        const SizedBox(height: AppSpace.s20),
        AppButton(label: context.t('auth.code.action'), variant: ButtonVariant.deep, onTap: _busy ? null : _submit),
        const SizedBox(height: AppSpace.s8),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            _Link(
              label: context.t('auth.code.change'),
              onTap: () => context.canPop() ? context.pop() : context.go('/login'),
            ),
            _Link(
              label: waiting ? context.t('auth.code.wait', {'n': _wait}) : context.t('auth.code.resend'),
              onTap: waiting || _busy ? null : _resend,
            ),
          ],
        ),
      ],
    );
  }
}

class _Link extends StatelessWidget {
  const _Link({required this.label, required this.onTap});
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.s4, vertical: AppSpace.s14),
      child: AppText(label, style: AppType.rowValue, color: onTap == null ? AppColors.onDeepMuted : AppColors.onDeep),
    ),
  );
}

/// One box per digit. A single, invisible text field lies over them, so typing, deleting, pasting and
/// the keyboard's own code suggestion all work as in any field.
class CodeInput extends StatefulWidget {
  const CodeInput({super.key, required this.controller, required this.onChanged, this.error = false});
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool error;

  @override
  State<CodeInput> createState() => _CodeInputState();
}

class _CodeInputState extends State<CodeInput> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  Color _ring(int i, int length) {
    if (widget.error) return AppColors.onDeepDanger;
    final next = length.clamp(0, codeLength - 1);
    return _focus.hasFocus && i == next ? AppColors.onDeep : AppColors.transparent;
  }

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      ExcludeSemantics(
        child: ListenableBuilder(
          listenable: Listenable.merge([widget.controller, _focus]),
          builder: (context, _) {
            final code = widget.controller.text;
            return Row(
              children: [
                for (var i = 0; i < codeLength; i++) ...[
                  if (i > 0) const SizedBox(width: AppSpace.s8),
                  Expanded(
                    child: AnimatedContainer(
                      duration: AppMotion.base,
                      curve: AppMotion.curve,
                      height: AppSize.buttonHeight,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppColors.deepGlass,
                        borderRadius: BorderRadius.circular(AppRadius.row),
                        border: Border.all(color: _ring(i, code.length), width: 1.4),
                      ),
                      child: AppText(
                        i < code.length ? code[i] : '',
                        style: AppType.sheetTitle,
                        color: AppColors.onDeep,
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
      Positioned.fill(
        child: TextField(
          controller: widget.controller,
          focusNode: _focus,
          autofocus: true,
          expands: true,
          maxLines: null,
          showCursor: false,
          keyboardType: TextInputType.number,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.oneTimeCode],
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(codeLength)],
          style: AppType.body.copyWith(color: AppColors.transparent),
          decoration: const InputDecoration(border: InputBorder.none),
          // Always types at the end, wherever the boxes were tapped.
          onTap: () => widget.controller.selection = TextSelection.collapsed(offset: widget.controller.text.length),
          onChanged: widget.onChanged,
        ),
      ),
    ],
  );
}
