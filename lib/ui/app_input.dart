import 'package:flutter/material.dart' show InputBorder, InputDecoration, TextField;
import 'package:flutter/services.dart' show TextCapitalization, TextInputAction, TextInputFormatter;
import 'package:flutter/widgets.dart';

import '../theme/tokens.dart';
import '../theme/type.dart';

/// A text input: filled with `surface`, fully rounded, no icon, always a muted placeholder.
/// The only outline in the app: a 1.4 px ink ring while focused, a `missed` ring on error.
class AppInput extends StatefulWidget {
  const AppInput({
    super.key,
    required this.hint,
    this.onChanged,
    this.controller,
    this.autofocus = false,
    this.error = false,
    this.maxLines = 1,
    this.action,
    this.keyboard,
    this.obscure = false,
    this.formatters,
    this.capitalization = TextCapitalization.none,
    this.prefix,
    this.suffix,
    this.onSubmitted,
  });
  final String hint;
  final ValueChanged<String>? onChanged;
  final TextEditingController? controller;
  final bool autofocus, error;
  final int maxLines;
  final TextInputAction? action;
  final TextInputType? keyboard;
  final bool obscure; // a password: dots instead of letters
  final List<TextInputFormatter>? formatters;
  final TextCapitalization capitalization;
  final Widget? prefix, suffix; // inside the field, before and after the text
  final ValueChanged<String>? onSubmitted;

  @override
  State<AppInput> createState() => _AppInputState();
}

class _AppInputState extends State<AppInput> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ring = widget.error
        ? AppColors.missed
        : _focus.hasFocus
        ? AppColors.ink
        : AppColors.transparent;
    final single = widget.maxLines == 1;
    return AnimatedContainer(
      duration: AppMotion.base,
      curve: AppMotion.curve,
      constraints: const BoxConstraints(minHeight: AppSize.buttonHeight),
      padding: EdgeInsets.symmetric(horizontal: AppSpace.s20, vertical: single ? 0 : AppSpace.s6),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(single ? AppRadius.pill : AppRadius.card),
        border: Border.all(color: ring, width: 1.4),
      ),
      child: Row(
        children: [
          if (widget.prefix != null) ...[widget.prefix!, const SizedBox(width: AppSpace.s10)],
          Expanded(
            child: TextField(
              focusNode: _focus,
              controller: widget.controller,
              autofocus: widget.autofocus,
              maxLines: widget.maxLines,
              minLines: single ? 1 : 3,
              style: AppType.body.copyWith(color: AppColors.ink),
              cursorColor: AppColors.ink,
              textInputAction: widget.action,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              keyboardType: widget.keyboard,
              obscureText: widget.obscure,
              inputFormatters: widget.formatters,
              textCapitalization: widget.capitalization,
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: widget.hint,
                hintStyle: AppType.body.copyWith(color: AppColors.muted),
              ),
            ),
          ),
          if (widget.suffix != null) widget.suffix!,
        ],
      ),
    );
  }
}
