import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../../application/devices_provider.dart';
import '../../../domain/entities/device.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/failure.dart';
import '../../format/labels.dart';
import '../../format/formatters.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/buttons.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/failure_banner.dart';
import 'add_room_sheet.dart';
import 'room_options.dart';
import 'sheet_frame.dart';

/// Lets the person pick the room for [device], or create one. Returns the name of the
/// room it was assigned to, or null when nothing changed.
Future<String?> showAssignSheet(BuildContext context, Device device) =>
    showAppSheet<String>(context, (_) => _AssignList(device: device));

class _AssignList extends ConsumerStatefulWidget {
  const _AssignList({required this.device});

  final Device device;

  @override
  ConsumerState<_AssignList> createState() => _AssignListState();
}

class _AssignListState extends ConsumerState<_AssignList> {
  String? _busyRoomId;
  Failure? _failure;

  Future<void> _assign(RoomOption room) async {
    final device = widget.device;
    if (device.isAssigned) {
      final ok = await confirmDialog(
        context,
        title: 'Move to ${room.name}?',
        message:
            'Past readings stay with ${device.roomName ?? 'the old room'}. '
            'New readings count for ${room.name}.'
            '${device.type == DeviceType.counter ? ' The door count of ${room.name} starts at 0.' : ''}',
        confirmLabel: 'Move device',
      );
      if (!ok || !mounted) return;
    }
    await _run(room.id, room.name);
  }

  Future<void> _create() async {
    final room = await showAddRoomSheet(context);
    if (room == null || !mounted) return;
    await _run(room.id, room.name);
  }

  Future<void> _run(String roomId, String roomName) async {
    setState(() {
      _busyRoomId = roomId;
      _failure = null;
    });
    try {
      await ref
          .read(deviceActionsProvider)
          .assign(widget.device.deviceId, roomId);
      if (mounted) Navigator.pop(context, roomName);
    } on Failure catch (failure) {
      if (mounted) {
        setState(() {
          _busyRoomId = null;
          _failure = failure;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final device = widget.device;
    final rooms = ref.watch(roomOptionsProvider).rooms;
    final busy = _busyRoomId != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          device.isAssigned ? 'Move device' : 'Assign to a room',
          style: context.text.sectionTitle,
        ),
        const SizedBox(height: 4),
        Text(
          '${device.deviceId} is ${deviceTypeLabel(device.type).toLowerCase()}. '
          'A room can have one of each kind.',
          style: context.text.bodyMuted,
        ),
        const SizedBox(height: 16),
        if (_failure != null) ...[
          FailureBanner(
            failure: _failure!,
            beforeLeave: () => Navigator.pop(context),
          ),
          const SizedBox(height: 12),
        ],
        QuietButton(
          label: 'Create a new room',
          icon: SolarIconsOutline.addCircle,
          expand: true,
          onPressed: busy ? null : _create,
        ),
        const SizedBox(height: 8),
        if (rooms.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'There are no rooms yet. Create the first one.',
              style: context.text.bodyMuted,
            ),
          ),
        for (final room in rooms)
          _RoomRow(
            room: room,
            type: device.type,
            current: room.id == device.roomId,
            busy: _busyRoomId == room.id,
            enabled: !busy,
            onTap: () => _assign(room),
          ),
      ],
    );
  }
}

class _RoomRow extends StatelessWidget {
  const _RoomRow({
    required this.room,
    required this.type,
    required this.current,
    required this.busy,
    required this.enabled,
    required this.onTap,
  });

  final RoomOption room;
  final DeviceType type;
  final bool current;
  final bool busy;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final taken = !current && room.has(type);
    final note = current
        ? 'Current room'
        : taken
        ? 'Already has ${type == DeviceType.air ? 'an air node' : 'a door counter'}'
        : null;
    return Semantics(
      button: true,
      enabled: enabled && !current,
      label:
          '${room.name}, ${room.hostel}, ${floorName(room.floor)}${note == null ? '' : ', $note'}',
      excludeSemantics: true,
      child: InkWell(
        onTap: enabled && !current ? onTap : null,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: tokens.hairline)),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      room.name,
                      style: current || taken
                          ? context.text.bodyMuted
                          : context.text.bodyStrong,
                    ),
                    Text(
                      '${room.hostel} • ${floorName(room.floor)}',
                      style: context.text.secondary,
                    ),
                  ],
                ),
              ),
              if (busy)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (note != null)
                Flexible(
                  child: Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: taken ? tokens.elevated.fill : tokens.neutralFill,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: taken ? tokens.elevated.border : tokens.border,
                      ),
                    ),
                    child: Text(
                      note,
                      style: context.text.microMedium.copyWith(
                        color: taken ? tokens.elevated.fg : tokens.textMuted,
                      ),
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
