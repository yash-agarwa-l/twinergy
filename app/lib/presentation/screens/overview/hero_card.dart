import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../application/clock_provider.dart';
import '../../../application/events_provider.dart';
import '../../../application/history_provider.dart';
import '../../../application/room_provider.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/room_snapshot.dart';
import '../../format/formatters.dart';
import '../../format/labels.dart';
import '../../router/routes.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../../widgets/event_tile.dart';
import '../../widgets/freshness_label.dart';
import '../../widgets/metric_tile.dart';
import '../../widgets/occupancy_bars.dart';
import '../../widgets/section_header.dart';
import '../../widgets/state_chip.dart';
import 'focus_room.dart';
import 'room_tile.dart';

class FocusRoomSection extends ConsumerWidget {
  const FocusRoomSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = ref.watch(focusRoomIdProvider);
    if (id == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.section),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeader('Focus room'),
          const SizedBox(height: AppSpace.header),
          HeroCard(roomId: id),
        ],
      ),
    );
  }
}

class HeroCard extends ConsumerWidget {
  const HeroCard({super.key, required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final room = ref.watch(roomProvider(roomId).select((v) => v.value));
    if (room == null) return const SizedBox.shrink();
    final freshness = ref.watch(roomFreshnessProvider(room));
    final dimmed = freshness != Freshness.live;
    final tokens = context.tokens;
    final occupancy = room.occupancy;
    return AppCard(
      radius: AppRadius.hero,
      padding: const EdgeInsets.all(16),
      highlight: ref.watch(roomNeedsAttentionProvider(room)),
      semanticLabel:
          '${room.name}, ${roomStateLabel(room.state)}. ${room.stateReason}. '
          '${occupancy == null ? 'No people count' : '${peopleCount(occupancy.count)} inside'}'
          '${freshness == Freshness.live
              ? ''
              : freshness == Freshness.stale
              ? '. Data is stale'
              : '. Offline'}',
      onTap: () => context.push(Routes.room(room.id)),
      child: ExcludeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(room.name, style: context.text.roomTitle),
                      const SizedBox(height: 2),
                      Text(roomLocation(room), style: context.text.secondary),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                StateChip(state: room.state, dimmed: dimmed),
              ],
            ),
            if (room.stateReason.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(room.stateReason, style: context.text.bodyMuted),
            ],
            const SizedBox(height: 20),
            _Count(room: room, dimmed: dimmed),
            const SizedBox(height: 16),
            _Metrics(room: room, dimmed: dimmed),
            const SizedBox(height: 16),
            _HourBars(roomId: room.id),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerRight,
              child: FreshnessLabel(
                updatedAt: latestUpdate(room),
                thresholds: room.thresholds,
              ),
            ),
            const SizedBox(height: 8),
            Divider(height: 1, color: tokens.hairline),
            _LastEvent(roomId: room.id),
          ],
        ),
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count({required this.room, required this.dimmed});

  final RoomSnapshot room;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final occupancy = room.occupancy;
    if (occupancy == null) {
      return Text(
        room.hasCounter ? 'Waiting for first reading' : 'No sensor fitted',
        style: context.text.bodyMuted,
      );
    }
    return Opacity(
      opacity: dimmed ? 0.5 : 1,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text('${occupancy.count}', style: context.text.hero),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              occupancy.count == 1 ? 'person inside' : 'people inside',
              style: context.text.bodyMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _Metrics extends StatelessWidget {
  const _Metrics({required this.room, required this.dimmed});

  final RoomSnapshot room;
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final air = room.air;
    if (air == null) {
      return Text(
        room.hasAirNode ? 'Waiting for first reading' : 'No sensor fitted',
        style: context.text.bodyMuted,
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            flex: 11,
            child: MetricTile(
              label: 'CO2',
              value: '${air.co2Ppm}',
              unit: 'ppm',
              band: air.co2Band,
              dimmed: dimmed,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 10,
            child: MetricTile(
              label: 'Temp',
              value: air.temperatureC.toStringAsFixed(1),
              unit: '°C',
              dimmed: dimmed,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 10,
            child: MetricTile(
              label: 'Humidity',
              value: '${air.humidityPct.round()}',
              unit: '%',
              dimmed: dimmed,
            ),
          ),
        ],
      ),
    );
  }
}

class _HourBars extends ConsumerWidget {
  const _HourBars({required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(
      liveHistoryProvider(roomId).select((v) => v.value),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Last hour', style: context.text.secondary),
        const SizedBox(height: 6),
        if (history == null)
          const SizedBox(height: 32)
        else
          OccupancyBars(history: history),
      ],
    );
  }
}

class _LastEvent extends ConsumerWidget {
  const _LastEvent({required this.roomId});

  final String roomId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final event = ref.watch(
      roomEventsProvider(roomId).select((v) => v.value?.events.firstOrNull),
    );
    if (event == null) {
      return ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSpace.touch),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text('No events yet', style: context.text.secondary),
        ),
      );
    }
    return EventTile(event: event);
  }
}
