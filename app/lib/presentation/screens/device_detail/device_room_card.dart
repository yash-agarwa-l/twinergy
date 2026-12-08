import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/devices_provider.dart';
import '../../../domain/entities/device.dart';
import '../../../domain/entities/failure.dart';
import '../../router/routes.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_card.dart';
import '../../widgets/buttons.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/failure_banner.dart';
import '../../widgets/toast.dart';
import '../devices/assign_room_sheet.dart';

class DeviceRoomCard extends ConsumerStatefulWidget {
  const DeviceRoomCard({super.key, required this.device});

  final Device device;

  @override
  ConsumerState<DeviceRoomCard> createState() => _DeviceRoomCardState();
}

class _DeviceRoomCardState extends ConsumerState<DeviceRoomCard> {
  bool _busy = false;
  Failure? _failure;

  Future<void> _move() async {
    final room = await showAssignSheet(context, widget.device);
    if (room != null && mounted) {
      setState(() => _failure = null);
      showToast(context, 'Assigned to $room');
    }
  }

  Future<void> _unassign() async {
    final device = widget.device;
    final roomName = device.roomName ?? 'its room';
    final ok = await confirmDialog(
      context,
      title: 'Unassign from $roomName?',
      message:
          'Past readings stay with $roomName. From now on this device\'s '
          'readings count for no room until you assign it again.',
      confirmLabel: 'Unassign',
    );
    if (!ok || !mounted) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      await ref.read(deviceActionsProvider).assign(device.deviceId, null);
      if (mounted) showToast(context, 'Unassigned from $roomName');
    } on Failure catch (failure) {
      if (mounted) _failure = failure;
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final device = widget.device;
    final tokens = context.tokens;
    final roomId = device.roomId;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (roomId == null)
            Text(
              'Not assigned to a room. Its readings are kept apart until you pick one.',
              style: context.text.body,
            )
          else
            Semantics(
              button: true,
              label: 'Open room ${device.roomName}',
              excludeSemantics: true,
              child: InkWell(
                onTap: () => context.push(Routes.room(roomId)),
                borderRadius: BorderRadius.circular(8),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          device.roomName ?? roomId,
                          style: context.text.sectionTitle,
                        ),
                      ),
                      Icon(
                        SolarIconsOutline.altArrowRight,
                        size: 18,
                        color: tokens.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (roomId == null)
                PrimaryButton(
                  label: 'Assign',
                  icon: SolarIconsOutline.mapPoint,
                  onPressed: _busy ? null : _move,
                )
              else ...[
                QuietButton(
                  label: 'Reassign',
                  icon: SolarIconsOutline.transferHorizontal,
                  onPressed: _busy ? null : _move,
                ),
                QuietButton(
                  label: 'Unassign',
                  icon: SolarIconsOutline.closeCircle,
                  destructive: true,
                  onPressed: _busy ? null : _unassign,
                ),
              ],
            ],
          ),
          if (_failure != null) ...[
            const SizedBox(height: 12),
            FailureBanner(failure: _failure!),
          ],
        ],
      ),
    );
  }
}
