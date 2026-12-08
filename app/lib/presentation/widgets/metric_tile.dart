import 'package:flutter/material.dart';

import '../../domain/entities/enums.dart';
import '../theme/app_spacing.dart';
import '../theme/app_tokens.dart';
import 'co2_band_tag.dart';

/// Label, value and unit in a rounded tile. Pass [band] to tint it by CO2 band
/// (the band word is added under the value).
class MetricTile extends StatelessWidget {
  const MetricTile({
    super.key,
    required this.label,
    required this.value,
    this.unit,
    this.icon,
    this.band,
    this.dimmed = false,
  });

  final String label;
  final String value;
  final String? unit;
  final IconData? icon;
  final Co2Band? band;

  /// Grey out the value when it is stale.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final colors = band == null ? null : tokens.band(band!);
    return Semantics(
      container: true,
      label: '$label ${unit == null ? value : '$value $unit'}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: colors?.fill ?? tokens.card,
          borderRadius: BorderRadius.circular(AppRadius.card),
          border: Border.all(color: colors?.border ?? tokens.border),
        ),
        child: Opacity(
          opacity: dimmed ? 0.5 : 1,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 14, color: tokens.textMuted),
                    const SizedBox(width: 4),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      style: context.text.secondary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Text.rich(
                TextSpan(
                  text: value,
                  style: context.text.metricValue.copyWith(color: colors?.fg),
                  children: [
                    if (unit != null)
                      TextSpan(text: ' $unit', style: context.text.secondary),
                  ],
                ),
              ),
              if (band != null) ...[
                const SizedBox(height: 6),
                Co2BandTag(band: band!),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
