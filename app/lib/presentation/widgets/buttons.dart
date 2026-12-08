import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../theme/app_tokens.dart';

class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.expand = false,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Shows a spinner and ignores taps.
  final bool loading;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final onBrand = Theme.of(context).colorScheme.onPrimary;
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: expand ? double.infinity : 0),
      child: FilledButton(
        onPressed: loading ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: tokens.brand,
          foregroundColor: onBrand,
          disabledBackgroundColor: tokens.brand.withValues(
            alpha: loading ? 0.7 : 0.35,
          ),
          disabledForegroundColor: onBrand.withValues(alpha: 0.8),
          minimumSize: const Size(AppSpace.touch, AppSpace.touch),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: context.text.bodyStrong,
        ),
        child: loading
            ? SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: onBrand,
                ),
              )
            : _Content(label: label, icon: icon),
      ),
    );
  }
}

class QuietButton extends StatelessWidget {
  const QuietButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.destructive = false,
    this.expand = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  /// Red text, for actions such as resetting a count.
  final bool destructive;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final color = destructive ? tokens.high.fg : tokens.textStrong;
    return ConstrainedBox(
      constraints: BoxConstraints(minWidth: expand ? double.infinity : 0),
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(
            color: destructive ? tokens.high.border : tokens.border,
          ),
          minimumSize: const Size(AppSpace.touch, AppSpace.touch),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: context.text.bodyStrong,
        ),
        child: _Content(label: label, icon: icon),
      ),
    );
  }
}

class _Content extends StatelessWidget {
  const _Content({required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      if (icon != null) ...[Icon(icon, size: 18), const SizedBox(width: 8)],
      Flexible(child: Text(label, textAlign: TextAlign.center)),
    ],
  );
}
