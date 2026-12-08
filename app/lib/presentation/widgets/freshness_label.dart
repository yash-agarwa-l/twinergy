import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/clock_provider.dart';
import '../../domain/entities/enums.dart';
import '../../domain/entities/thresholds.dart';
import '../format/formatters.dart';
import '../theme/app_tokens.dart';

/// "updated 5s ago", "Stale" or "Offline". Recomputed every second from the server-corrected
/// clock, so it changes by itself when updates stop. A null [updatedAt] means no reading yet.
class FreshnessLabel extends ConsumerWidget {
  const FreshnessLabel({
    super.key,
    required this.updatedAt,
    required this.thresholds,
    this.noDataText = 'Waiting for first reading',
  });

  final DateTime? updatedAt;
  final Thresholds thresholds;
  final String noDataText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    final at = updatedAt;
    if (at == null) return Text(noDataText, style: context.text.secondary);
    final freshness = ref.watch(freshnessProvider((at, thresholds)));
    final now = ref.watch(clockProvider);
    final (text, color) = switch (freshness) {
      Freshness.live => ('updated ${relativeTime(at, now)}', tokens.textMuted),
      Freshness.stale => ('Stale', tokens.goldText),
      Freshness.offline => ('Offline', tokens.high.fg),
    };
    return Text(text, style: context.text.secondary.copyWith(color: color));
  }
}
