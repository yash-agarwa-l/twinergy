import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../application/clock_provider.dart';
import '../../../application/room_provider.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/room_snapshot.dart';
import '../../format/formatters.dart';
import '../../format/labels.dart';
import '../../router/routes.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../../widgets/co2_band_tag.dart';
import '../../widgets/freshness_label.dart';
import '../../widgets/people_count.dart';

/// Latest of the room's readings, or null when nothing has arrived yet.
DateTime? latestUpdate(RoomSnapshot room) {
  final times = [?room.occupancy?.updatedAt, ?room.air?.updatedAt];
  if (times.isEmpty) return null;
  return times.reduce((a, b) => a.isAfter(b) ? a : b);
}

Color stateColor(AppTokens tokens, RoomState state) => switch (state) {
  RoomState.occupied => tokens.brand,
  RoomState.likelyOccupied || RoomState.likelyVacant => tokens.elevated.fg,
  RoomState.vacant => tokens.textBody,
  RoomState.unknown => tokens.textMuted,
};

class RoomTile extends ConsumerWidget {
  const RoomTile({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(roomProvider(roomId).select((v) => v.value));
    if (room == null) return const SizedBox.shrink();
    final freshness = ref.watch(roomFreshnessProvider(room));
    final attention = ref.watch(roomNeedsAttentionProvider(room));
    final tokens = context.tokens;
    final dimmed = freshness != Freshness.live;
    final occupancy = room.occupancy;
    final air = room.air;
    final airFreshness = ref.watch(
      freshnessProvider((air?.updatedAt, room.thresholds)),
    );
    final health = ref.watch(counterHealthProvider(room));
    final label = room.devices.isEmpty
        ? 'No devices'
        : freshness == Freshness.offline
        ? 'Offline'
        : roomTileLabel(room);
    final semantics = [
      room.name,
      label,
      if (occupancy != null && health.hasUsableCount)
        peopleCount(occupancy.count),
      ?counterNote(health),
      if (air != null && airFreshness == Freshness.offline)
        'Air node offline'
      else if (air != null)
        '${formatCo2(air.co2Ppm)}, ${co2BandLabel(air.co2Band)}',
      if (freshness == Freshness.stale) 'Stale data',
      if (attention) 'Needs attention',
    ].join(', ');
    return AppCard(
      highlight: attention,
      semanticLabel: semantics,
      onTap: () => context.push(Routes.room(room.id)),
      padding: const EdgeInsets.all(14),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              room.name,
              style: context.text.bodyStrong,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            PeopleCount(room: room),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: dimmed
                        ? tokens.textMuted
                        : stateColor(tokens, room.state),
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: context.text.secondaryMedium.copyWith(
                      color: dimmed
                          ? tokens.textMuted
                          : stateColor(tokens, room.state),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (air == null)
              Text(
                room.hasAirNode ? 'Waiting for air data' : 'No air node',
                style: context.text.secondary,
              )
            else if (airFreshness == Freshness.offline)
              Text('Air node offline', style: context.text.secondary)
            else
              Co2BandTag(
                band: air.co2Band,
                ppm: air.co2Ppm,
                dimmed: airFreshness != Freshness.live,
              ),
            const SizedBox(height: 8),
            FreshnessLabel(
              updatedAt: latestUpdate(room),
              thresholds: room.thresholds,
              noDataText: room.devices.isEmpty
                  ? 'No devices yet'
                  : 'Waiting for first reading',
            ),
          ],
        ),
      ),
    );
  }
}
