import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/clock_provider.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/room_snapshot.dart';
import '../../format/formatters.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../../widgets/freshness_label.dart';
import '../../widgets/section_header.dart';
import '../../widgets/state_chip.dart';

class EstimateTag extends StatelessWidget {
  const EstimateTag({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      label: 'Estimate. People walking together can be counted once.',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: tokens.neutralFill,
          borderRadius: BorderRadius.circular(AppRadius.tag),
          border: Border.all(color: tokens.border),
        ),
        child: Text('Estimate', style: context.text.microMedium),
      ),
    );
  }
}

class OccupancyPanel extends ConsumerWidget {
  const OccupancyPanel({super.key, required this.room});

  final RoomSnapshot room;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final occupancy = room.occupancy;
    final freshness = ref.watch(roomFreshnessProvider(room));
    final dimmed = freshness != Freshness.live;
    final tokens = context.tokens;
    final over = occupancy == null ? 0 : occupancy.count - room.capacity;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Occupancy', trailing: EstimateTag()),
        const SizedBox(height: AppSpace.header),
        AppCard(
          radius: AppRadius.hero,
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      roomLocation(room),
                      style: context.text.secondary,
                    ),
                  ),
                  StateChip(state: room.state, dimmed: dimmed),
                ],
              ),
              if (room.stateReason.trim().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(room.stateReason, style: context.text.bodyMuted),
              ],
              const SizedBox(height: 16),
              if (occupancy == null)
                Text(
                  room.hasCounter
                      ? 'Waiting for first reading'
                      : 'No sensor fitted',
                  style: context.text.bodyMuted,
                )
              else ...[
                Semantics(
                  label: '${peopleCount(occupancy.count)} inside, an estimate',
                  excludeSemantics: true,
                  child: Opacity(
                    opacity: dimmed ? 0.5 : 1,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text('${occupancy.count}', style: context.text.hero),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            occupancy.count == 1
                                ? 'person inside'
                                : 'people inside',
                            style: context.text.bodyMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    _Stat(
                      icon: SolarIconsOutline.login,
                      text: '${occupancy.entriesToday} entries today',
                    ),
                    _Stat(
                      icon: SolarIconsOutline.logout,
                      text: '${occupancy.exitsToday} exits today',
                    ),
                  ],
                ),
                if (room.state == RoomState.vacant)
                  _VacantFor(since: room.stateSince),
                if (over > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    over == 1
                        ? '1 person over capacity (${room.capacity})'
                        : '$over people over capacity (${room.capacity})',
                    style: context.text.bodyStrong.copyWith(
                      color: tokens.high.fg,
                    ),
                  ),
                ],
                if (occupancy.drifted) ...[
                  const SizedBox(height: 8),
                  Text(
                    'The count may have drifted. Check the room, then reset it below.',
                    style: context.text.body.copyWith(
                      color: tokens.elevated.fg,
                    ),
                  ),
                ],
              ],
              const SizedBox(height: 12),
              FreshnessLabel(
                updatedAt: occupancy?.updatedAt,
                thresholds: room.thresholds,
                noDataText: room.hasCounter
                    ? 'Waiting for first reading'
                    : 'No sensor fitted',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 16, color: context.tokens.textMuted),
      const SizedBox(width: 6),
      Flexible(child: Text(text, style: context.text.body)),
    ],
  );
}

class _VacantFor extends ConsumerWidget {
  const _VacantFor({required this.since});

  final DateTime since;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final minutes = ref.watch(
      clockProvider.select((now) => now.difference(since).inMinutes),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        'Vacant for ${formatDuration(Duration(minutes: minutes < 0 ? 0 : minutes))}',
        style: context.text.bodyStrong,
      ),
    );
  }
}
