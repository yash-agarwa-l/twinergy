import 'package:flutter/material.dart';

import '../../domain/entities/enums.dart';
import '../format/formatters.dart';
import '../format/labels.dart';
import '../theme/app_spacing.dart';
import '../theme/app_tokens.dart';

/// CO2 band as a small tag. Always carries the word (Good, Elevated, High), never colour alone.
class Co2BandTag extends StatelessWidget {
  const Co2BandTag({
    super.key,
    required this.band,
    this.ppm,
    this.dimmed = false,
  });

  final Co2Band band;

  /// When set, the value is shown before the word: "812 ppm · Elevated".
  final int? ppm;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final colors = context.tokens.band(band);
    final word = co2BandLabel(band);
    final text = ppm == null ? word : '${formatCo2(ppm!)} · $word';
    return Opacity(
      opacity: dimmed ? 0.5 : 1,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: colors.fill,
          borderRadius: BorderRadius.circular(AppRadius.tag),
          border: Border.all(color: colors.border),
        ),
        child: Text(
          text,
          style: context.text.microMedium.copyWith(color: colors.fg),
        ),
      ),
    );
  }
}
