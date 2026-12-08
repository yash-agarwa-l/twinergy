import 'enums.dart';

class Device {
  const Device({
    required this.deviceId,
    required this.type,
    required this.roomId,
    required this.roomName,
    required this.status,
    required this.lastSeen,
    required this.uptimeMs,
    required this.restarts24h,
    required this.timeSynced,
    required this.sensorReady,
    required this.baselineReady,
    required this.calibrationSuspect,
    required this.firmware,
    required this.rssi,
    required this.restartDetection,
  });

  final String deviceId;
  final DeviceType type;
  final String? roomId;
  final String? roomName;
  final DeviceStatus status;
  final DateTime? lastSeen;
  final int? uptimeMs;
  final int restarts24h;
  final bool? timeSynced;
  final bool? sensorReady;
  final bool? baselineReady;
  final bool calibrationSuspect;
  final String? firmware;
  final int? rssi;
  final RestartDetection? restartDetection;

  bool get isAssigned => roomId != null;
}

class DeviceDetail {
  const DeviceDetail({required this.device, required this.lastPayload});

  final Device device;
  final Map<String, dynamic>? lastPayload;
}

class DeviceList {
  const DeviceList({required this.serverTime, required this.devices});

  final DateTime serverTime;
  final List<Device> devices;
}
