import '../entities/daily_summary.dart';
import '../entities/heatmap.dart';
import '../entities/history.dart';
import '../entities/room_event.dart';
import '../entities/room_snapshot.dart';
import '../entities/thresholds.dart';

abstract class RoomRepository {
  Future<RoomList> getRooms();

  Future<RoomSnapshot> createRoom(NewRoom room);

  Future<History> history(
    String roomId, {
    required DateTime from,
    required DateTime to,
  });

  Future<List<DailySummary>> daily(
    String roomId, {
    required DateTime from,
    required DateTime to,
  });

  Future<Heatmap> heatmap(
    String roomId, {
    required DateTime from,
    required DateTime to,
  });

  Future<RoomEventPage> events(String roomId, {int limit = 100, int? before});

  Future<RoomSnapshot> updateThresholds(String roomId, ThresholdsUpdate update);

  Future<RoomSnapshot> resetCount(String roomId, {required String by});
}
