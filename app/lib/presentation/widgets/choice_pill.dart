import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../theme/app_tokens.dart';

/// Selectable pill for filters and range pickers. The visible pill is 36 px high inside a
/// 48 px touch target.
class ChoicePill extends StatelessWidget {
  const ChoicePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.semanticLabel,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel ?? label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: AppSpace.touch,
          child: Center(
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                color: selected ? tokens.brandFill : tokens.card,
                shape: StadiumBorder(
                  side: BorderSide(
                    color: selected
                        ? tokens.brand.withValues(alpha: 0.5)
                        : tokens.border,
                  ),
                ),
              ),
              child: Text(
                label,
                style: context.text.secondaryMedium.copyWith(
                  color: selected ? tokens.brand : tokens.textBody,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
