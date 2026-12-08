import '../domain/entities/daily_summary.dart';
import '../domain/entities/heatmap.dart';
import '../domain/entities/history.dart';
import '../domain/entities/room_event.dart';
import '../domain/entities/room_snapshot.dart';
import '../domain/entities/thresholds.dart';
import '../domain/repositories/room_repository.dart';
import 'api_client.dart';
import 'dto/history_dto.dart';
import 'dto/json_utils.dart';
import 'dto/room_dto.dart';

class ApiRoomRepository implements RoomRepository {
  ApiRoomRepository(this._api);

  final ApiClient _api;

  Map<String, String> _range(DateTime from, DateTime to) => {
    'from': isoParam(from),
    'to': isoParam(to),
  };

  @override
  Future<RoomList> getRooms() async {
    final json = await _api.getJson('/api/rooms');
    return ApiClient.decode(() => roomListFromJson(json));
  }

  @override
  Future<RoomSnapshot> createRoom(NewRoom room) async {
    final json = await _api.postJson('/api/rooms', {
      'hostel': room.hostel,
      'floor': room.floor,
      'name': room.name,
      'capacity': room.capacity,
    });
    return ApiClient.decode(() => roomFromJson(json));
  }

  @override
  Future<History> history(
    String roomId, {
    required DateTime from,
    required DateTime to,
  }) async {
    final json = await _api.getJson(
      '/api/rooms/$roomId/history',
      query: _range(from, to),
    );
    return ApiClient.decode(() => historyFromJson(json));
  }

  @override
  Future<List<DailySummary>> daily(
    String roomId, {
    required DateTime from,
    required DateTime to,
  }) async {
    final json = await _api.getJson(
      '/api/rooms/$roomId/daily',
      query: _range(from, to),
    );
    return ApiClient.decode(
      () => asObjects(json['days']).map(dailyFromJson).toList(),
    );
  }

  @override
  Future<Heatmap> heatmap(
    String roomId, {
    required DateTime from,
    required DateTime to,
  }) async {
    final json = await _api.getJson(
      '/api/rooms/$roomId/heatmap',
      query: _range(from, to),
    );
    return ApiClient.decode(() => heatmapFromJson(json));
  }

  @override
  Future<RoomEventPage> events(
    String roomId, {
    int limit = 100,
    int? before,
  }) async {
    final json = await _api.getJson(
      '/api/rooms/$roomId/events',
      query: {'limit': '$limit', 'before': before?.toString()},
    );
    return ApiClient.decode(() => eventPageFromJson(json));
  }

  @override
  Future<RoomSnapshot> updateThresholds(
    String roomId,
    ThresholdsUpdate update,
  ) async {
    final json = await _api.putJson(
      '/api/rooms/$roomId/thresholds',
      thresholdsUpdateToJson(update),
    );
    return ApiClient.decode(() => roomFromJson(json));
  }

  @override
  Future<RoomSnapshot> resetCount(String roomId, {required String by}) async {
    final json = await _api.postJson('/api/rooms/$roomId/reset-count', {
      'by': by,
    });
    return ApiClient.decode(() => roomFromJson(json));
  }
}
