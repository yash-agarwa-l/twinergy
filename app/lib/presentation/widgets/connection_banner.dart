import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../application/live_rooms_provider.dart';
import '../format/formatters.dart';
import '../theme/app_spacing.dart';
import '../theme/app_tokens.dart';

/// "Showing data from HH:MM" while the app cannot reach the server but still has old data.
/// PageScaffold shows it on every screen.
class ConnectionBanner extends ConsumerWidget {
  const ConnectionBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (offline, since) = ref.watch(
      liveRoomsProvider.select((s) => (s.isShowingOldData, s.lastDataAt)),
    );
    if (!offline) return const SizedBox.shrink();
    final tokens = context.tokens;
    final text = since == null
        ? 'No connection. Showing old data'
        : 'Showing data from ${formatIstTime(since)}';
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.header),
      child: Semantics(
        liveRegion: true,
        container: true,
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: tokens.elevated.fill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tokens.elevated.border),
          ),
          child: Row(
            children: [
              Icon(
                SolarIconsOutline.wifiRouter,
                size: 18,
                color: tokens.elevated.fg,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$text. Pull down to retry.',
                  style: context.text.secondary.copyWith(
                    color: tokens.elevated.fg,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
