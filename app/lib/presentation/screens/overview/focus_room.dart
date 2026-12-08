import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/clock_provider.dart';
import '../../../application/live_rooms_provider.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/room_snapshot.dart';
import '../../../domain/services/room_rules.dart';

/// The room shown on the hero card. It sticks to the current choice while that room still
/// qualifies, so the card does not jump on every update.
final focusRoomIdProvider = NotifierProvider<FocusRoomNotifier, String?>(
  FocusRoomNotifier.new,
);

class FocusRoomNotifier extends Notifier<String?> {
  String? _current;
  bool _byAttention = false;

  @override
  String? build() {
    final rooms = ref.watch(liveRoomsProvider.select((s) => s.rooms));
    final now = ref.watch(clockProvider);
    if (rooms == null || rooms.isEmpty) {
      _current = null;
      return null;
    }
    _choose(rooms, now);
    return _current;
  }

  RoomSnapshot? _find(List<RoomSnapshot> rooms, String? id) {
    for (final room in rooms) {
      if (room.id == id) return room;
    }
    return null;
  }

  void _choose(List<RoomSnapshot> rooms, DateTime now) {
    final current = _find(rooms, _current);
    final urgent = rooms.where((r) => needsAttention(r, now)).toList();
    if (urgent.isNotEmpty) {
      if (current != null && _byAttention && needsAttention(current, now)) {
        return;
      }
      urgent.sort((a, b) {
        final c = _urgency(b).compareTo(_urgency(a));
        return c != 0 ? c : _people(b).compareTo(_people(a));
      });
      _current = urgent.first.id;
      _byAttention = true;
      return;
    }
    if (current != null && !_byAttention && _isOccupied(current)) return;
    final occupied = rooms.where(_isOccupied).toList()
      ..sort((a, b) => _people(b).compareTo(_people(a)));
    if (occupied.isNotEmpty) {
      _current = occupied.first.id;
      _byAttention = false;
      return;
    }
    if (current != null) {
      _byAttention = false;
      return;
    }
    _current = rooms.first.id;
    _byAttention = false;
  }

  bool _isOccupied(RoomSnapshot r) =>
      r.state == RoomState.occupied || r.state == RoomState.likelyOccupied;

  int _people(RoomSnapshot r) => r.occupancy?.count ?? 0;

  int _urgency(RoomSnapshot r) {
    var score = r.activeAlerts * 10;
    final occupancy = r.occupancy;
    if (occupancy != null) {
      if (occupancy.drifted) score += 5;
      if (occupancy.count > r.capacity) score += 5;
    }
    if (r.air?.co2Band == Co2Band.high) score += 3;
    return score;
  }
}
