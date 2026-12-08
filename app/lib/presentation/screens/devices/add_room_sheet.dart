import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/room_actions.dart';
import '../../../domain/entities/failure.dart';
import '../../../domain/entities/room_snapshot.dart';
import '../../theme/app_tokens.dart';
import '../../widgets/app_text_field.dart';
import '../../widgets/buttons.dart';
import '../../widgets/failure_banner.dart';
import 'room_options.dart';
import 'sheet_frame.dart';

/// Returns the new room, or null when cancelled.
Future<RoomSnapshot?> showAddRoomSheet(BuildContext context) =>
    showAppSheet<RoomSnapshot>(context, (_) => const _AddRoomForm());

class _AddRoomForm extends ConsumerStatefulWidget {
  const _AddRoomForm();

  @override
  ConsumerState<_AddRoomForm> createState() => _AddRoomFormState();
}

class _AddRoomFormState extends ConsumerState<_AddRoomForm> {
  late final _hostel = TextEditingController(text: _commonHostel());
  final _floor = TextEditingController();
  final _name = TextEditingController();
  final _capacity = TextEditingController();
  bool _showErrors = false;
  bool _saving = false;
  Failure? _failure;

  String _commonHostel() {
    final counts = <String, int>{};
    for (final room in ref.read(roomOptionsProvider).rooms) {
      counts.update(room.hostel, (n) => n + 1, ifAbsent: () => 1);
    }
    if (counts.isEmpty) return '';
    return (counts.entries.toList()..sort((a, b) => b.value - a.value))
        .first
        .key;
  }

  @override
  void dispose() {
    _hostel.dispose();
    _floor.dispose();
    _name.dispose();
    _capacity.dispose();
    super.dispose();
  }

  String? _text(TextEditingController c, String what) {
    final value = c.text.trim();
    if (value.isEmpty) return 'Enter $what.';
    if (value.length > 64) return 'Use at most 64 characters.';
    return null;
  }

  bool _inRange(TextEditingController c, int min, int max) {
    final value = int.tryParse(c.text.trim());
    return value != null && value >= min && value <= max;
  }

  String? get _hostelError => _text(_hostel, 'a hostel name');
  String? get _floorError => _inRange(_floor, -5, 100)
      ? null
      : 'Enter a floor from -5 to 100. Use 0 for the ground floor.';
  String? get _nameError => _text(_name, 'a room name');
  String? get _capacityError => _inRange(_capacity, 1, 10000)
      ? null
      : 'Enter a whole number from 1 to 10,000.';

  Future<void> _save() async {
    setState(() => _showErrors = true);
    if (_hostelError != null ||
        _floorError != null ||
        _nameError != null ||
        _capacityError != null) {
      return;
    }
    setState(() {
      _saving = true;
      _failure = null;
    });
    try {
      final room = await ref
          .read(roomActionsProvider)
          .createRoom(
            NewRoom(
              hostel: _hostel.text.trim(),
              floor: int.parse(_floor.text.trim()),
              name: _name.text.trim(),
              capacity: int.parse(_capacity.text.trim()),
            ),
          );
      if (mounted) Navigator.pop(context, room);
    } on Failure catch (failure) {
      if (mounted) {
        setState(() {
          _saving = false;
          _failure = failure;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text('Add room', style: context.text.sectionTitle),
      const SizedBox(height: 4),
      Text(
        'Rooms group the devices that watch the same space.',
        style: context.text.bodyMuted,
      ),
      const SizedBox(height: 20),
      AppTextField(
        label: 'Hostel',
        controller: _hostel,
        hint: 'Block J',
        maxLength: 64,
        errorText: _showErrors ? _hostelError : null,
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 16),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: AppTextField(
              label: 'Floor',
              controller: _floor,
              hint: '0',
              numeric: true,
              signed: true,
              maxLength: 4,
              errorText: _showErrors ? _floorError : null,
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: AppTextField(
              label: 'Capacity',
              controller: _capacity,
              hint: '4',
              unit: 'people',
              numeric: true,
              maxLength: 5,
              errorText: _showErrors ? _capacityError : null,
              onChanged: (_) => setState(() {}),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      AppTextField(
        label: 'Room name',
        controller: _name,
        hint: 'J-101',
        maxLength: 64,
        textInputAction: TextInputAction.done,
        errorText: _showErrors ? _nameError : null,
        onChanged: (_) => setState(() {}),
        onSubmitted: (_) => _save(),
      ),
      if (_failure != null) ...[
        const SizedBox(height: 16),
        FailureBanner(
          failure: _failure!,
          beforeLeave: () => Navigator.pop(context),
        ),
      ],
      const SizedBox(height: 24),
      PrimaryButton(
        label: 'Create room',
        expand: true,
        loading: _saving,
        onPressed: _save,
      ),
    ],
  );
}
