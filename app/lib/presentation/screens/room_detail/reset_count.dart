import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/room_actions.dart';
import '../../../domain/entities/failure.dart';
import '../../../domain/entities/room_snapshot.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/buttons.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/section_header.dart';

class ResetCountSection extends ConsumerStatefulWidget {
  const ResetCountSection({super.key, required this.room});

  final RoomSnapshot room;

  @override
  ConsumerState<ResetCountSection> createState() => _ResetCountSectionState();
}

class _ResetCountSectionState extends ConsumerState<ResetCountSection> {
  bool _busy = false;

  Future<void> _reset() async {
    final room = widget.room;
    final ok = await confirmDialog(
      context,
      title: 'Reset count to 0?',
      message:
          'This sets the people count of ${room.name} to 0. Entries and exits stay in the log. '
          'Do it only when the room is really empty. Your name is recorded with it.',
      confirmLabel: 'Reset count',
    );
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(roomActionsProvider).resetCount(room.id);
      messenger.showSnackBar(const SnackBar(content: Text('Count reset to 0')));
    } on Failure catch (failure) {
      messenger.showSnackBar(SnackBar(content: Text(failure.message)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    final occupancy = room.occupancy;
    if (occupancy == null) return const SizedBox.shrink();
    final tokens = context.tokens;
    final drifted = occupancy.drifted;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Count'),
        const SizedBox(height: AppSpace.header),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: drifted
              ? BoxDecoration(
                  color: tokens.elevated.fill,
                  borderRadius: BorderRadius.circular(AppRadius.card),
                  border: Border.all(color: tokens.elevated.border),
                )
              : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (drifted) ...[
                Row(
                  children: [
                    Icon(
                      SolarIconsOutline.dangerTriangle,
                      size: 18,
                      color: tokens.elevated.fg,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'The count has drifted',
                        style: context.text.bodyStrong.copyWith(
                          color: tokens.elevated.fg,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'The counter says ${occupancy.count}, but CO2 suggests nobody is inside. '
                  'If the room is empty, reset the count to 0.',
                  style: context.text.body,
                ),
                const SizedBox(height: 12),
                PrimaryButton(
                  label: 'Reset count',
                  icon: SolarIconsOutline.refresh,
                  loading: _busy,
                  onPressed: _reset,
                ),
              ] else ...[
                Text(
                  'If the count is wrong, for example after people walked in together, set it back to 0 when the room is empty.',
                  style: context.text.bodyMuted,
                ),
                const SizedBox(height: 12),
                QuietButton(
                  label: _busy ? 'Resetting' : 'Reset count',
                  icon: SolarIconsOutline.refresh,
                  destructive: true,
                  onPressed: _busy ? null : _reset,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
