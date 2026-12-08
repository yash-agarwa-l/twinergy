import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/overview.dart';
import '../domain/entities/room_snapshot.dart';
import '../domain/services/room_rules.dart';
import 'clock_provider.dart';
import 'live_rooms_provider.dart';

class RoomFilterNotifier extends Notifier<RoomFilter> {
  @override
  RoomFilter build() => RoomFilter.all;

  void set(RoomFilter filter) => state = filter;
}

class RoomSortNotifier extends Notifier<RoomSort> {
  @override
  RoomSort build() => RoomSort.name;

  void set(RoomSort sort) => state = sort;
}

final roomFilterProvider = NotifierProvider<RoomFilterNotifier, RoomFilter>(
  RoomFilterNotifier.new,
);
final roomSortProvider = NotifierProvider<RoomSortNotifier, RoomSort>(
  RoomSortNotifier.new,
);

class OverviewData {
  const OverviewData({
    required this.groups,
    required this.summary,
    required this.counts,
    required this.totalRooms,
  });

  /// Rooms that pass the filter, sorted, grouped by hostel and floor.
  final List<HostelGroup> groups;

  /// Counted over all rooms, from the live list, so it never goes stale.
  final OverviewSummary summary;

  /// Rooms per filter, for the filter chips.
  final Map<RoomFilter, int> counts;
  final int totalRooms;

  bool get isEmpty => groups.isEmpty;
}

final overviewProvider = Provider.autoDispose<AsyncValue<OverviewData>>((ref) {
  final live = ref.watch(liveRoomsProvider);
  final filter = ref.watch(roomFilterProvider);
  final sort = ref.watch(roomSortProvider);
  final now = ref.watch(clockProvider);
  final rooms = live.rooms;
  if (rooms == null) {
    final error = live.error;
    return error == null
        ? const AsyncLoading()
        : AsyncError(error, StackTrace.empty);
  }
  final visible = sortRooms(
    rooms.where((r) => matchesFilter(r, filter, now)).toList(),
    sort,
  );
  return AsyncData(
    OverviewData(
      groups: groupRooms(visible),
      summary: summarize(rooms, now),
      counts: {for (final f in RoomFilter.values) f: _count(rooms, f, now)},
      totalRooms: rooms.length,
    ),
  );
});

int _count(List<RoomSnapshot> rooms, RoomFilter filter, DateTime now) =>
    rooms.where((r) => matchesFilter(r, filter, now)).length;
