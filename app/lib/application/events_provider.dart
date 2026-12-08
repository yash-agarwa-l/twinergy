import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/failure.dart';
import '../domain/entities/live_message.dart';
import '../domain/entities/room_event.dart';
import 'live_hub.dart';
import 'repositories.dart';

class RoomEventsState {
  const RoomEventsState({
    required this.events,
    required this.nextBefore,
    this.loadingMore = false,
    this.loadMoreError,
  });

  /// Newest first, without duplicates.
  final List<RoomEvent> events;

  /// Pass to the next page; null when there are no older events.
  final int? nextBefore;
  final bool loadingMore;
  final Failure? loadMoreError;

  bool get hasMore => nextBefore != null;

  RoomEventsState copyWith({
    List<RoomEvent>? events,
    int? Function()? nextBefore,
    bool? loadingMore,
    Failure? Function()? loadMoreError,
  }) => RoomEventsState(
    events: events ?? this.events,
    nextBefore: nextBefore != null ? nextBefore() : this.nextBefore,
    loadingMore: loadingMore ?? this.loadingMore,
    loadMoreError: loadMoreError != null ? loadMoreError() : this.loadMoreError,
  );
}

final roomEventsProvider = AsyncNotifierProvider.autoDispose
    .family<RoomEventsNotifier, RoomEventsState, String>(
      RoomEventsNotifier.new,
    );

class RoomEventsNotifier extends AsyncNotifier<RoomEventsState> {
  RoomEventsNotifier(this.roomId);

  final String roomId;

  @override
  Future<RoomEventsState> build() async {
    final repo = ref.watch(roomRepositoryProvider);
    final subscription = ref.watch(liveHubProvider).messages.listen(_onMessage);
    ref.onDispose(subscription.cancel);
    final page = await repo.events(roomId);
    return RoomEventsState(
      events: _merge(const [], page.events),
      nextBefore: page.nextBefore,
    );
  }

  /// Loads the next older page. Check `hasMore` and `loadingMore` first.
  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) return;
    state = AsyncData(
      current.copyWith(loadingMore: true, loadMoreError: () => null),
    );
    try {
      final page = await ref
          .read(roomRepositoryProvider)
          .events(roomId, before: current.nextBefore);
      if (!ref.mounted) return;
      final latest = state.value ?? current;
      state = AsyncData(
        latest.copyWith(
          events: _merge(latest.events, page.events),
          nextBefore: () => page.nextBefore,
          loadingMore: false,
        ),
      );
    } on Failure catch (failure) {
      if (!ref.mounted) return;
      state = AsyncData(
        (state.value ?? current).copyWith(
          loadingMore: false,
          loadMoreError: () => failure,
        ),
      );
    }
  }

  Future<void> _onMessage(LiveMessage message) async {
    final current = state.value;
    if (current == null) return;
    if (message is LiveRoomEvent && message.event.roomId == roomId) {
      state = AsyncData(
        current.copyWith(events: _merge(current.events, [message.event])),
      );
    } else if (message is LiveStatus && message.connected) {
      await _catchUp();
    }
  }

  /// After a reconnect, fetches what was missed while the socket was down.
  Future<void> _catchUp() async {
    try {
      final page = await ref.read(roomRepositoryProvider).events(roomId);
      final current = state.value;
      if (!ref.mounted || current == null) return;
      state = AsyncData(
        current.copyWith(events: _merge(current.events, page.events)),
      );
    } on Failure {
      // The next reconnect tries again.
    }
  }

  List<RoomEvent> _merge(List<RoomEvent> a, List<RoomEvent> b) {
    final byId = {
      for (final e in [...a, ...b]) e.id: e,
    };
    return byId.values.toList()..sort((x, y) => y.id.compareTo(x.id));
  }
}
