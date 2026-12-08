import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/failure.dart';
import '../domain/entities/live_message.dart';
import '../domain/entities/room_snapshot.dart';
import 'app_active_provider.dart';
import 'clock_provider.dart';
import 'live_hub.dart';
import 'repositories.dart';

enum LiveLink { connecting, live, polling, offline }

class LiveRoomsState {
  const LiveRoomsState({
    this.rooms,
    this.error,
    this.link = LiveLink.connecting,
    this.lastDataAt,
  });

  /// Null until the first data arrives; kept as is when later requests fail.
  final List<RoomSnapshot>? rooms;
  final Failure? error;
  final LiveLink link;

  /// Server time of the newest data; shown as "Showing data from HH:MM".
  final DateTime? lastDataAt;

  bool get hasData => rooms != null;
  bool get isLoading => rooms == null && error == null;

  /// Show the "Showing data from ..." banner.
  bool get isShowingOldData => hasData && link == LiveLink.offline;

  LiveRoomsState copyWith({
    List<RoomSnapshot>? rooms,
    Failure? Function()? error,
    LiveLink? link,
    DateTime? lastDataAt,
  }) => LiveRoomsState(
    rooms: rooms ?? this.rooms,
    error: error != null ? error() : this.error,
    link: link ?? this.link,
    lastDataAt: lastDataAt ?? this.lastDataAt,
  );
}

final liveRoomsProvider = NotifierProvider<LiveRoomsNotifier, LiveRoomsState>(
  LiveRoomsNotifier.new,
);

class LiveRoomsNotifier extends Notifier<LiveRoomsState> {
  static const _pollEvery = Duration(seconds: 5);

  bool _socketUp = false;
  bool _pollFailed = false;
  bool _fetching = false;
  DateTime? _newestServerTime;

  @override
  LiveRoomsState build() {
    final hub = ref.watch(liveHubProvider);
    _socketUp = hub.connected;
    _pollFailed = false;
    _fetching = false;
    _newestServerTime = null;
    final messages = hub.messages.listen(_onMessage);
    final timer = Timer.periodic(_pollEvery, (_) {
      if (!_socketUp && ref.read(appActiveProvider)) refresh();
    });
    ref.listen(appActiveProvider, (_, active) {
      if (active) refresh();
    });
    ref.onDispose(() {
      messages.cancel();
      timer.cancel();
    });
    refresh();
    return LiveRoomsState(
      link: _socketUp ? LiveLink.live : LiveLink.connecting,
    );
  }

  /// Fetches all rooms; completes when done, so it fits pull to refresh.
  Future<void> refresh() async {
    if (_fetching) return;
    _fetching = true;
    // After a change of server this is the old ref, so a late reply is dropped.
    final ref = this.ref;
    try {
      final list = await ref.read(roomRepositoryProvider).getRooms();
      if (!ref.mounted) return;
      _pollFailed = false;
      final newer = _newestServerTime;
      if (newer != null && list.serverTime.isBefore(newer)) {
        state = state.copyWith(error: () => null, link: _link());
        return;
      }
      _observe(list.serverTime);
      state = state.copyWith(
        rooms: list.rooms,
        error: () => null,
        link: _link(),
        lastDataAt: list.serverTime,
      );
    } on Failure catch (failure) {
      if (!ref.mounted) return;
      _pollFailed = true;
      state = state.copyWith(error: () => failure, link: _link());
    } finally {
      if (ref.mounted) _fetching = false;
    }
  }

  /// Puts a room the server just returned (after an edit) into the list.
  void applyRoom(RoomSnapshot room) {
    final rooms = [...?state.rooms];
    final index = rooms.indexWhere((r) => r.id == room.id);
    if (index >= 0) {
      rooms[index] = room;
    } else {
      rooms.add(room);
    }
    state = state.copyWith(rooms: rooms);
  }

  void _onMessage(LiveMessage message) {
    switch (message) {
      case LiveStatus(:final connected):
        _socketUp = connected;
        state = state.copyWith(link: _link(hasData: state.hasData));
        if (!connected) refresh();
      case LiveRoomUpdate(:final room, :final serverTime):
        _observe(serverTime);
        final rooms = [...?state.rooms];
        final index = rooms.indexWhere((r) => r.id == room.id);
        if (index >= 0) {
          rooms[index] = room;
        } else {
          rooms.add(room);
        }
        state = state.copyWith(
          rooms: rooms,
          error: () => null,
          link: LiveLink.live,
          lastDataAt: serverTime,
        );
      case LiveAlertsChanged() || LiveRoomEvent():
        break;
    }
  }

  void _observe(DateTime serverTime) {
    _newestServerTime = serverTime;
    ref.read(serverOffsetProvider.notifier).observe(serverTime);
  }

  LiveLink _link({bool hasData = true}) {
    if (_socketUp) return LiveLink.live;
    if (_pollFailed) return LiveLink.offline;
    return hasData ? LiveLink.polling : LiveLink.connecting;
  }
}
