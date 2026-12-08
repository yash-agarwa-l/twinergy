import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../theme/app_tokens.dart';

/// 48 px touch target; [label] is read by screen readers and shown as a tooltip.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: label,
    icon: Icon(icon, size: 22, color: color ?? context.tokens.textBody),
    constraints: const BoxConstraints.tightFor(
      width: AppSpace.touch,
      height: AppSpace.touch,
    ),
  );
}
