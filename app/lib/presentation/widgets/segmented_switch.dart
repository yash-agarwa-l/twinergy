import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';
import '../theme/app_tokens.dart';

/// Thin-line segmented control with 48 px segments.
class SegmentedSwitch<T> extends StatelessWidget {
  const SegmentedSwitch({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
  });

  /// Value and label of each segment.
  final List<(T, String)> options;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: tokens.neutralFill,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: tokens.border),
      ),
      child: Row(
        children: [
          for (final (option, label) in options)
            Expanded(
              child: Semantics(
                button: true,
                selected: option == value,
                label: label,
                excludeSemantics: true,
                child: InkWell(
                  borderRadius: BorderRadius.circular(11),
                  onTap: () => onChanged(option),
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: AppSpace.touch - 6,
                    ),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: option == value ? tokens.card : null,
                      borderRadius: BorderRadius.circular(11),
                      border: option == value
                          ? Border.all(color: tokens.border)
                          : null,
                    ),
                    child: Text(
                      label,
                      textAlign: TextAlign.center,
                      style: option == value
                          ? context.text.bodyStrong.copyWith(
                              color: tokens.brand,
                            )
                          : context.text.bodyMuted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
