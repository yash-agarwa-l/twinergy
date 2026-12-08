import '../../domain/entities/device.dart';
import '../../domain/entities/enums.dart';
import '../../domain/entities/room_snapshot.dart';
import '../../domain/entities/thresholds.dart';
import 'json_utils.dart';

Thresholds thresholdsFromJson(Json j) {
  const d = Thresholds();
  return Thresholds(
    co2ElevatedPpm: asIntOrNull(j['co2ElevatedPpm']) ?? d.co2ElevatedPpm,
    co2HighPpm: asIntOrNull(j['co2HighPpm']) ?? d.co2HighPpm,
    staleAfterSec: asIntOrNull(j['staleAfterSec']) ?? d.staleAfterSec,
    offlineAfterSec: asIntOrNull(j['offlineAfterSec']) ?? d.offlineAfterSec,
    vacancyTimeoutMin:
        asIntOrNull(j['vacancyTimeoutMin']) ?? d.vacancyTimeoutMin,
    co2RisePpmPer5Min:
        asIntOrNull(j['co2RisePpmPer5Min']) ?? d.co2RisePpmPer5Min,
    driftMarginPpm: asIntOrNull(j['driftMarginPpm']) ?? d.driftMarginPpm,
    driftWindowMin: asIntOrNull(j['driftWindowMin']) ?? d.driftWindowMin,
  );
}

Map<String, Object?> thresholdsUpdateToJson(ThresholdsUpdate u) => {
  'capacity': u.capacity,
  'co2ElevatedPpm': u.co2ElevatedPpm,
  'co2HighPpm': u.co2HighPpm,
  'staleAfterSec': u.staleAfterSec,
  'offlineAfterSec': u.offlineAfterSec,
  'vacancyTimeoutMin': u.vacancyTimeoutMin,
  'co2RisePpmPer5Min': u.co2RisePpmPer5Min,
  'driftMarginPpm': u.driftMarginPpm,
  'driftWindowMin': u.driftWindowMin,
}..removeWhere((_, v) => v == null);

Device deviceFromJson(Json j) => Device(
  deviceId: j['deviceId'] as String,
  type: DeviceType.parse(j['type']),
  roomId: j['roomId'] as String?,
  roomName: j['roomName'] as String?,
  status: DeviceStatus.parse(j['status']),
  lastSeen: parseTimeOrNull(j['lastSeen']),
  uptimeMs: asIntOrNull(j['uptimeMs']),
  restarts24h: asIntOrNull(j['restarts24h']) ?? 0,
  timeSynced: j['timeSynced'] as bool?,
  sensorReady: j['sensorReady'] as bool?,
  baselineReady: j['baselineReady'] as bool?,
  calibrationSuspect: j['calibrationSuspect'] as bool? ?? false,
  firmware: j['firmware'] as String?,
  rssi: asIntOrNull(j['rssi']),
  restartDetection: RestartDetection.parse(j['restartDetection']),
);

DeviceDetail deviceDetailFromJson(Json j) => DeviceDetail(
  device: deviceFromJson(j),
  lastPayload: j['lastPayload'] as Json?,
);

DeviceList deviceListFromJson(Json j) => DeviceList(
  serverTime: parseTime(j['serverTime']),
  devices: asObjects(j['devices']).map(deviceFromJson).toList(),
);

OccupancyReading _occupancyFromJson(Json j) => OccupancyReading(
  count: asInt(j['count']),
  rawCount: asInt(j['rawCount']),
  entriesToday: asInt(j['entriesToday']),
  exitsToday: asInt(j['exitsToday']),
  drifted: j['drifted'] as bool? ?? false,
  freshness: Freshness.parse(j['freshness']),
  updatedAt: parseTime(j['updatedAt']),
);

AirReading _airFromJson(Json j) => AirReading(
  co2Ppm: asInt(j['co2Ppm']),
  temperatureC: asDouble(j['temperatureC']),
  humidityPct: asDouble(j['humidityPct']),
  co2Band: Co2Band.parse(j['co2Band']),
  co2Trend: Trend.parse(j['co2Trend']),
  co2Slope: asDoubleOrNull(j['co2Slope']) ?? 0,
  emptyLevelPpm: asIntOrNull(j['emptyLevelPpm']),
  highSince: parseTimeOrNull(j['highSince']),
  outOfRange: j['outOfRange'] as bool? ?? false,
  freshness: Freshness.parse(j['freshness']),
  updatedAt: parseTime(j['updatedAt']),
);

RoomSnapshot roomFromJson(Json j) => RoomSnapshot(
  id: j['id'] as String,
  hostel: j['hostel'] as String,
  floor: asInt(j['floor']),
  name: j['name'] as String,
  capacity: asInt(j['capacity']),
  state: RoomState.parse(j['state']),
  stateSince: parseTime(j['stateSince']),
  stateReason: j['stateReason'] as String? ?? '',
  occupancy: j['occupancy'] == null
      ? null
      : _occupancyFromJson(j['occupancy'] as Json),
  air: j['air'] == null ? null : _airFromJson(j['air'] as Json),
  activeAlerts: asIntOrNull(j['activeAlerts']) ?? 0,
  devices: asObjects(j['devices']).map(deviceFromJson).toList(),
  thresholds: thresholdsFromJson(j['thresholds'] as Json? ?? const {}),
);

RoomList roomListFromJson(Json j) => RoomList(
  serverTime: parseTime(j['serverTime']),
  rooms: asObjects(j['rooms']).map(roomFromJson).toList(),
);
