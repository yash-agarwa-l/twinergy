import 'package:flutter/material.dart';

import '../../domain/entities/enums.dart';
import '../format/labels.dart';
import '../theme/app_tokens.dart';

/// Pill with a dot and the room state in words. [reason] adds the server's
/// one-sentence explanation under it, for the hero card and the room screen.
class StateChip extends StatelessWidget {
  const StateChip({
    super.key,
    required this.state,
    this.label,
    this.reason,
    this.dimmed = false,
  });

  final RoomState state;

  /// Defaults to the state's name; room tiles pass `roomTileLabel(room)`.
  final String? label;
  final String? reason;

  /// Grey out when the data behind the state is stale.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final (fg, fill, border) = switch (state) {
      RoomState.occupied => (
        tokens.brand,
        tokens.brandFill,
        tokens.brandBorder,
      ),
      RoomState.likelyOccupied || RoomState.likelyVacant => (
        tokens.elevated.fg,
        tokens.elevated.fill,
        tokens.elevated.border,
      ),
      RoomState.vacant => (tokens.textBody, tokens.neutralFill, tokens.border),
      RoomState.unknown => (
        tokens.textMuted,
        tokens.neutralFill,
        tokens.border,
      ),
    };
    final text = label ?? roomStateLabel(state);
    final reasonText = reason?.trim() ?? '';
    return Semantics(
      label: reasonText.isEmpty ? text : '$text. $reasonText',
      excludeSemantics: true,
      child: Opacity(
        opacity: dimmed ? 0.5 : 1,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: fill,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: border),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: fg,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    text,
                    style: context.text.secondaryMedium.copyWith(color: fg),
                  ),
                ],
              ),
            ),
            if (reasonText.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                reasonText,
                style: context.text.secondary,
                textAlign: TextAlign.end,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
