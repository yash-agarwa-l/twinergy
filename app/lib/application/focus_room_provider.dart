import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'clock_provider.dart';
import 'live_rooms_provider.dart';
import '../domain/entities/enums.dart';
import '../domain/entities/room_snapshot.dart';
import '../domain/services/room_rules.dart';

/// The room shown on the hero card. It sticks to the current choice while that room still
/// qualifies, so the card does not jump on every update.
final focusRoomIdProvider = NotifierProvider<FocusRoomNotifier, String?>(
  FocusRoomNotifier.new,
);

class FocusRoomNotifier extends Notifier<String?> {
  @override
  String? build() {
    final rooms = ref.watch(liveRoomsProvider.select((s) => s.rooms));
    final now = ref.watch(clockProvider);
    if (rooms == null || rooms.isEmpty) return null;
    final current = rooms.where((r) => r.id == stateOrNull).firstOrNull;

    final urgent = rooms.where((r) => needsAttention(r, now)).toList();
    if (urgent.isNotEmpty) {
      if (current != null && urgent.contains(current)) return current.id;
      urgent.sort((a, b) {
        final c = _urgency(b).compareTo(_urgency(a));
        return c != 0 ? c : _people(b).compareTo(_people(a));
      });
      return urgent.first.id;
    }
    if (current != null && _isOccupied(current)) return current.id;
    final occupied = rooms.where(_isOccupied).toList()
      ..sort((a, b) => _people(b).compareTo(_people(a)));
    return (occupied.firstOrNull ?? current ?? rooms.first).id;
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
