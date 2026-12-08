import 'device.dart';
import 'enums.dart';
import 'thresholds.dart';

class OccupancyReading {
  const OccupancyReading({
    required this.count,
    required this.rawCount,
    required this.entriesToday,
    required this.exitsToday,
    required this.drifted,
    required this.freshness,
    required this.updatedAt,
  });

  final int count;
  final int rawCount;
  final int entriesToday;
  final int exitsToday;
  final bool drifted;
  final Freshness freshness;
  final DateTime updatedAt;
}

class AirReading {
  const AirReading({
    required this.co2Ppm,
    required this.temperatureC,
    required this.humidityPct,
    required this.co2Band,
    required this.co2Trend,
    required this.co2Slope,
    required this.emptyLevelPpm,
    required this.highSince,
    required this.outOfRange,
    required this.freshness,
    required this.updatedAt,
  });

  final int co2Ppm;
  final double temperatureC;
  final double humidityPct;
  final Co2Band co2Band;
  final Trend co2Trend;
  final double co2Slope;
  final int? emptyLevelPpm;
  final DateTime? highSince;
  final bool outOfRange;
  final Freshness freshness;
  final DateTime updatedAt;
}

class RoomSnapshot {
  const RoomSnapshot({
    required this.id,
    required this.hostel,
    required this.floor,
    required this.name,
    required this.capacity,
    required this.state,
    required this.stateSince,
    required this.stateReason,
    required this.occupancy,
    required this.air,
    required this.activeAlerts,
    required this.devices,
    required this.thresholds,
  });

  final String id;
  final String hostel;
  final int floor;
  final String name;
  final int capacity;
  final RoomState state;
  final DateTime stateSince;
  final String stateReason;
  final OccupancyReading? occupancy;
  final AirReading? air;
  final int activeAlerts;
  final List<Device> devices;
  final Thresholds thresholds;

  bool get hasCounter => devices.any((d) => d.type == DeviceType.counter);
  bool get hasAirNode => devices.any((d) => d.type == DeviceType.air);
}

class RoomList {
  const RoomList({required this.serverTime, required this.rooms});

  final DateTime serverTime;
  final List<RoomSnapshot> rooms;
}

class NewRoom {
  const NewRoom({
    required this.hostel,
    required this.floor,
    required this.name,
    required this.capacity,
  });

  final String hostel;
  final int floor;
  final String name;
  final int capacity;
}
