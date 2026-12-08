import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../application/live_rooms_provider.dart';
import '../../../domain/entities/enums.dart';
import '../../../domain/entities/thresholds.dart';

/// What the device screens need to know about a room. Equal values do not notify, so
/// live room updates do not rebuild the lists that use this.
@immutable
class RoomOption {
  const RoomOption({
    required this.id,
    required this.hostel,
    required this.floor,
    required this.name,
    required this.hasAir,
    required this.hasCounter,
  });

  final String id;
  final String hostel;
  final int floor;
  final String name;
  final bool hasAir;
  final bool hasCounter;

  bool has(DeviceType type) => switch (type) {
    DeviceType.air => hasAir,
    DeviceType.counter => hasCounter,
    DeviceType.unknown => false,
  };

  @override
  bool operator ==(Object other) =>
      other is RoomOption &&
      other.id == id &&
      other.hostel == hostel &&
      other.floor == floor &&
      other.name == name &&
      other.hasAir == hasAir &&
      other.hasCounter == hasCounter;

  @override
  int get hashCode => Object.hash(id, hostel, floor, name, hasAir, hasCounter);
}

@immutable
class RoomOptions {
  const RoomOptions(this.rooms);

  final List<RoomOption> rooms;

  RoomOption? byId(String? id) {
    for (final room in rooms) {
      if (room.id == id) return room;
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is RoomOptions && listEquals(other.rooms, rooms);

  @override
  int get hashCode => Object.hashAll(rooms);
}

final roomOptionsProvider = Provider.autoDispose<RoomOptions>((ref) {
  final rooms = ref.watch(liveRoomsProvider.select((s) => s.rooms)) ?? const [];
  final options =
      [
        for (final room in rooms)
          RoomOption(
            id: room.id,
            hostel: room.hostel,
            floor: room.floor,
            name: room.name,
            hasAir: room.hasAirNode,
            hasCounter: room.hasCounter,
          ),
      ]..sort((a, b) {
        final byHostel = a.hostel.compareTo(b.hostel);
        if (byHostel != 0) return byHostel;
        final byFloor = a.floor.compareTo(b.floor);
        return byFloor != 0 ? byFloor : a.name.compareTo(b.name);
      });
  return RoomOptions(options);
});

/// Thresholds of a room, or the defaults for a device that has no room.
final roomThresholdsProvider = Provider.autoDispose.family<Thresholds, String?>(
  (ref, roomId) {
    if (roomId == null) return const Thresholds();
    final found = ref.watch(
      liveRoomsProvider.select((s) {
        for (final room in s.rooms ?? const []) {
          if (room.id == roomId) return room.thresholds;
        }
        return null;
      }),
    );
    return found ?? const Thresholds();
  },
);
