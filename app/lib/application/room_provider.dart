import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/failure.dart';
import '../domain/entities/room_snapshot.dart';
import 'live_rooms_provider.dart';

/// One room by id, taken from the live list so it updates with the socket.
final roomProvider = Provider.autoDispose
    .family<AsyncValue<RoomSnapshot>, String>((ref, id) {
      final live = ref.watch(liveRoomsProvider);
      final rooms = live.rooms;
      if (rooms != null) {
        for (final room in rooms) {
          if (room.id == id) return AsyncData(room);
        }
        if (live.error == null) {
          return AsyncError(
            const Failure(FailureKind.notFound, 'This room no longer exists.'),
            StackTrace.empty,
          );
        }
      }
      final error = live.error;
      if (error != null) return AsyncError(error, StackTrace.empty);
      return const AsyncLoading();
    });
