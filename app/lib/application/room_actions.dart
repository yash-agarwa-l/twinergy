import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/room_snapshot.dart';
import '../domain/entities/thresholds.dart';
import 'history_provider.dart';
import 'clock_provider.dart';
import 'live_rooms_provider.dart';
import 'repositories.dart';
import 'settings_provider.dart';

final roomActionsProvider = Provider<RoomActions>(RoomActions.new);

/// Admin actions. Each throws a Failure on error, such as an unauthorized one when the admin key is wrong.
class RoomActions {
  RoomActions(this._ref);

  final Ref _ref;

  Future<RoomSnapshot> createRoom(NewRoom room) async {
    final created = await _ref.read(roomRepositoryProvider).createRoom(room);
    _ref.read(liveRoomsProvider.notifier).applyRoom(created);
    return created;
  }

  Future<RoomSnapshot> updateThresholds(
    String roomId,
    ThresholdsUpdate update,
  ) async {
    final room = await _ref
        .read(roomRepositoryProvider)
        .updateThresholds(roomId, update);
    _ref.read(liveRoomsProvider.notifier).applyRoom(room);
    return room;
  }

  /// Logged on the server with the display name from settings.
  Future<RoomSnapshot> resetCount(String roomId) async {
    final by = _ref.read(settingsProvider).actor;
    final room = await _ref
        .read(roomRepositoryProvider)
        .resetCount(roomId, by: by);
    _ref.read(liveRoomsProvider.notifier).applyRoom(room);
    return room;
  }

  /// Fetches the CSV for the selected range and opens the share sheet (a download on the web).
  Future<void> exportCsv(String roomId, HistorySelection selection) async {
    final window = historyWindow(selection, _ref.read(clockProvider));
    final file = await _ref
        .read(exportRepositoryProvider)
        .exportCsv(roomId, from: window.from, to: window.to);
    await _ref.read(csvSharerProvider).share(file);
  }
}
