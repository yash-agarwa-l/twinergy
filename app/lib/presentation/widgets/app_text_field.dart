import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_tokens.dart';

/// A text field with its label above, optional unit, default and one-line help below.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    required this.controller,
    this.help,
    this.unit,
    this.hint,
    this.errorText,
    this.numeric = false,
    this.signed = false,
    this.obscure = false,
    this.suffix,
    this.focusNode,
    this.textInputAction = TextInputAction.next,
    this.onChanged,
    this.onSubmitted,
    this.maxLength,
    this.autofocus = false,
  });

  final String label;
  final TextEditingController controller;

  /// Explanation under the field.
  final String? help;
  final String? unit;
  final String? hint;
  final String? errorText;

  /// Whole numbers only.
  final bool numeric;

  /// Allows a leading minus sign (with [numeric]).
  final bool signed;
  final bool obscure;
  final Widget? suffix;
  final FocusNode? focusNode;
  final TextInputAction textInputAction;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final int? maxLength;
  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: context.text.secondaryMedium),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          focusNode: focusNode,
          autofocus: autofocus,
          obscureText: obscure,
          enableSuggestions: !obscure,
          autocorrect: false,
          maxLength: maxLength,
          maxLengthEnforcement: MaxLengthEnforcement.enforced,
          keyboardType: numeric
              ? TextInputType.numberWithOptions(signed: signed)
              : TextInputType.text,
          inputFormatters: numeric
              ? [
                  FilteringTextInputFormatter.allow(
                    RegExp(signed ? r'[-0-9]' : r'[0-9]'),
                  ),
                ]
              : null,
          textInputAction: textInputAction,
          style: context.text.body.copyWith(color: tokens.textStrong),
          scrollPadding: const EdgeInsets.only(bottom: 120),
          onChanged: onChanged,
          onSubmitted: onSubmitted,
          decoration: InputDecoration(
            hintText: hint,
            counterText: '',
            errorMaxLines: 3,
            errorText: errorText,
            errorStyle: context.text.secondary.copyWith(color: tokens.high.fg),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: tokens.high.fg),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide(color: tokens.high.fg, width: 1.5),
            ),
            suffixText: unit,
            suffixStyle: context.text.bodyMuted,
            suffixIcon: suffix,
          ),
        ),
        if (help != null && errorText == null) ...[
          const SizedBox(height: 6),
          Text(help!, style: context.text.secondary),
        ],
      ],
    );
  }
}
