import '../entities/enums.dart';
import '../entities/overview.dart';
import '../entities/room_snapshot.dart';
import 'freshness.dart';

enum RoomFilter { all, occupied, vacant, unconfirmed, alert, offline }

enum RoomSort { name, co2, count }

/// The freshest of the room's panels; a room with no data at all is offline.
Freshness roomFreshness(RoomSnapshot room, DateTime now) {
  final levels = [
    if (room.occupancy != null)
      freshnessAt(room.occupancy!.updatedAt, now, room.thresholds),
    if (room.air != null)
      freshnessAt(room.air!.updatedAt, now, room.thresholds),
  ];
  if (levels.isEmpty) return Freshness.offline;
  return levels.reduce((a, b) => a.index <= b.index ? a : b);
}

enum CounterHealth {
  ok,
  stale,
  offline,
  faulty,
  uncalibrated,
  waiting,
  notFitted;

  /// The last number may be shown, greyed out unless it is [ok].
  bool get hasUsableCount => this == ok || this == stale || this == offline;
}

CounterHealth counterHealth(RoomSnapshot room, DateTime now) {
  final counter = room.devices
      .where((d) => d.type == DeviceType.counter)
      .firstOrNull;
  if (counter == null) return CounterHealth.notFitted;
  final occupancy = room.occupancy;
  if (occupancy == null) return CounterHealth.waiting;
  if (counter.sensorReady == false) return CounterHealth.faulty;
  if (counter.baselineReady == false) return CounterHealth.uncalibrated;
  return switch (freshnessAt(occupancy.updatedAt, now, room.thresholds)) {
    Freshness.live => CounterHealth.ok,
    Freshness.stale => CounterHealth.stale,
    Freshness.offline => CounterHealth.offline,
  };
}

bool needsAttention(RoomSnapshot room, DateTime now) {
  if (room.activeAlerts > 0) return true;
  final occupancy = room.occupancy;
  if (occupancy != null) {
    if (occupancy.drifted) return true;
    if (occupancy.count > room.capacity) return true;
  }
  final air = room.air;
  if (air != null &&
      air.co2Band == Co2Band.high &&
      freshnessAt(air.updatedAt, now, room.thresholds) != Freshness.offline) {
    return true;
  }
  return false;
}

/// Two situations share the "Likely vacant" state; a drifted count needs a person to check it.
bool shouldVerifyCount(RoomSnapshot room) =>
    room.state == RoomState.likelyVacant && (room.occupancy?.drifted ?? false);

bool matchesFilter(RoomSnapshot room, RoomFilter filter, DateTime now) =>
    switch (filter) {
      RoomFilter.all => true,
      RoomFilter.occupied =>
        room.state == RoomState.occupied ||
            room.state == RoomState.likelyOccupied,
      RoomFilter.vacant => room.state == RoomState.vacant,
      RoomFilter.unconfirmed =>
        room.state == RoomState.likelyVacant || room.state == RoomState.unknown,
      RoomFilter.alert => needsAttention(room, now),
      RoomFilter.offline => room.devices.any(
        (d) => deviceStatusAt(d, now, room.thresholds) == DeviceStatus.offline,
      ),
    };

int _compareNames(String a, String b) {
  final left = RegExp(r'\d+|\D+').allMatches(a.toLowerCase()).map((m) => m[0]!);
  final right = RegExp(
    r'\d+|\D+',
  ).allMatches(b.toLowerCase()).map((m) => m[0]!);
  final l = left.iterator;
  final r = right.iterator;
  while (l.moveNext()) {
    if (!r.moveNext()) return 1;
    final x = int.tryParse(l.current);
    final y = int.tryParse(r.current);
    final c = x != null && y != null
        ? x.compareTo(y)
        : l.current.compareTo(r.current);
    if (c != 0) return c;
  }
  return r.moveNext() ? -1 : 0;
}

/// Name ascending; CO2 and count descending, rooms without a value last.
List<RoomSnapshot> sortRooms(List<RoomSnapshot> rooms, RoomSort sort) {
  int byName(RoomSnapshot a, RoomSnapshot b) => _compareNames(a.name, b.name);
  int byValue(num? a, num? b, RoomSnapshot x, RoomSnapshot y) {
    if (a == null && b == null) return byName(x, y);
    if (a == null) return 1;
    if (b == null) return -1;
    final c = b.compareTo(a);
    return c != 0 ? c : byName(x, y);
  }

  final sorted = [...rooms];
  switch (sort) {
    case RoomSort.name:
      sorted.sort(byName);
    case RoomSort.co2:
      sorted.sort((a, b) => byValue(a.air?.co2Ppm, b.air?.co2Ppm, a, b));
    case RoomSort.count:
      sorted.sort(
        (a, b) => byValue(a.occupancy?.count, b.occupancy?.count, a, b),
      );
  }
  return sorted;
}

/// Hostels by name, floors ascending; keeps the order of [rooms] within a floor.
List<HostelGroup> groupRooms(List<RoomSnapshot> rooms) {
  final byHostel = <String, Map<int, List<RoomSnapshot>>>{};
  for (final room in rooms) {
    byHostel
        .putIfAbsent(room.hostel, () => {})
        .putIfAbsent(room.floor, () => [])
        .add(room);
  }
  final hostels = byHostel.keys.toList()..sort(_compareNames);
  return [
    for (final hostel in hostels)
      HostelGroup(
        hostel: hostel,
        floors: [
          for (final floor in byHostel[hostel]!.keys.toList()..sort())
            FloorGroup(floor: floor, rooms: byHostel[hostel]![floor]!),
        ],
      ),
  ];
}

OverviewSummary summarize(List<RoomSnapshot> rooms, DateTime now) {
  var occupied = 0, vacant = 0, unconfirmed = 0, alerts = 0, offline = 0;
  for (final room in rooms) {
    switch (room.state) {
      case RoomState.occupied || RoomState.likelyOccupied:
        occupied++;
      case RoomState.vacant:
        vacant++;
      case RoomState.likelyVacant || RoomState.unknown:
        unconfirmed++;
    }
    alerts += room.activeAlerts;
    offline += room.devices
        .where(
          (d) =>
              deviceStatusAt(d, now, room.thresholds) == DeviceStatus.offline,
        )
        .length;
  }
  return OverviewSummary(
    occupied: occupied,
    vacant: vacant,
    unconfirmed: unconfirmed,
    activeAlerts: alerts,
    devicesOffline: offline,
  );
}
