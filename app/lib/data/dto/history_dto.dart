import '../../domain/entities/alert.dart';
import '../../domain/entities/daily_summary.dart';
import '../../domain/entities/enums.dart';
import '../../domain/entities/heatmap.dart';
import '../../domain/entities/history.dart';
import '../../domain/entities/room_event.dart';
import 'json_utils.dart';

RoomEvent eventFromJson(Json j) => RoomEvent(
  id: asInt(j['id']),
  roomId: j['roomId'] as String,
  at: parseTime(j['at']),
  type: EventType.parse(j['type']),
  detail: j['detail'] as String? ?? '',
);

RoomEventPage eventPageFromJson(Json j) => RoomEventPage(
  events: asObjects(j['events']).map(eventFromJson).toList(),
  nextBefore: asIntOrNull(j['nextBefore']),
);

History historyFromJson(Json j) => History(
  from: parseTime(j['from']),
  to: parseTime(j['to']),
  stepSeconds: asInt(j['stepSeconds']),
  points: [
    for (final p in asObjects(j['points']))
      HistoryPoint(
        t: parseTime(p['t']),
        co2: asIntOrNull(p['co2']),
        temperature: asDoubleOrNull(p['temperature']),
        humidity: asDoubleOrNull(p['humidity']),
        count: asIntOrNull(p['count']),
      ),
  ],
  events: asObjects(j['events']).map(eventFromJson).toList(),
);

DailySummary dailyFromJson(Json j) => DailySummary(
  date: j['date'] as String,
  peakCount: asIntOrNull(j['peakCount']),
  hoursOccupied: asDouble(j['hoursOccupied']),
  hoursVacant: asDouble(j['hoursVacant']),
  avgCo2: asDoubleOrNull(j['avgCo2']),
  peakCo2: asIntOrNull(j['peakCo2']),
  minutesHighCo2: asIntOrNull(j['minutesHighCo2']) ?? 0,
);

Heatmap heatmapFromJson(Json j) => Heatmap([
  for (final row in j['cells'] as List)
    [for (final cell in row as List) asDoubleOrNull(cell)],
]);

Alert alertFromJson(Json j) => Alert(
  id: asInt(j['id']),
  roomId: j['roomId'] as String?,
  roomName: j['roomName'] as String?,
  deviceId: j['deviceId'] as String?,
  type: AlertType.parse(j['type']),
  message: j['message'] as String? ?? '',
  startedAt: parseTime(j['startedAt']),
  endedAt: parseTimeOrNull(j['endedAt']),
  acknowledgedBy: j['acknowledgedBy'] as String?,
  acknowledgedAt: parseTimeOrNull(j['acknowledgedAt']),
);
