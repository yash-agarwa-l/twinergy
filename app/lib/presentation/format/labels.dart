import 'package:flutter/widgets.dart';
import 'package:solar_icons/solar_icons.dart';

import '../../domain/entities/alert.dart';
import '../../domain/entities/enums.dart';
import '../../domain/entities/room_event.dart';
import '../../domain/entities/room_snapshot.dart';
import '../../domain/services/room_rules.dart';

String roomStateLabel(RoomState state) => switch (state) {
  RoomState.occupied => 'Occupied',
  RoomState.likelyOccupied => 'Likely occupied',
  RoomState.vacant => 'Vacant',
  RoomState.likelyVacant => 'Likely vacant',
  RoomState.unknown => 'Unknown',
};

/// Label for room tiles: a drifted count says "Verify count" because it needs a person to check.
String roomTileLabel(RoomSnapshot room) =>
    shouldVerifyCount(room) ? 'Verify count' : roomStateLabel(room.state);

/// Why the count is missing or old; null when it is live.
String? counterNote(CounterHealth health) => switch (health) {
  CounterHealth.ok => null,
  CounterHealth.stale => 'Count is stale',
  CounterHealth.offline => 'Counter offline',
  CounterHealth.faulty => 'Counter fault',
  CounterHealth.uncalibrated => 'Counter not calibrated',
  CounterHealth.waiting => 'Waiting for count',
  CounterHealth.notFitted => 'No counter',
};

String co2BandLabel(Co2Band band) => switch (band) {
  Co2Band.good => 'Good',
  Co2Band.elevated => 'Elevated',
  Co2Band.high => 'High',
};

String trendLabel(Trend trend) => switch (trend) {
  Trend.rising => 'Rising',
  Trend.steady => 'Steady',
  Trend.falling => 'Falling',
};

IconData trendIcon(Trend trend) => switch (trend) {
  Trend.rising => SolarIconsOutline.arrowRightUp,
  Trend.steady => SolarIconsOutline.arrowRight,
  Trend.falling => SolarIconsOutline.arrowRightDown,
};

String deviceStatusLabel(DeviceStatus status) => switch (status) {
  DeviceStatus.online => 'Online',
  DeviceStatus.stale => 'Stale',
  DeviceStatus.offline => 'Offline',
  DeviceStatus.faulty => 'Faulty',
};

String deviceTypeLabel(DeviceType type) => switch (type) {
  DeviceType.air => 'Air node',
  DeviceType.counter => 'Door counter',
  DeviceType.unknown => 'Device',
};

IconData deviceTypeIcon(DeviceType type) => switch (type) {
  DeviceType.air => SolarIconsOutline.wind,
  DeviceType.counter => SolarIconsOutline.usersGroupRounded,
  DeviceType.unknown => SolarIconsOutline.cpu,
};

String alertTitle(AlertType type) => switch (type) {
  AlertType.co2High => 'CO2 is high',
  AlertType.deviceOffline => 'Device offline',
  AlertType.counterUncalibrated => 'Counter not calibrated',
  AlertType.countDrift => 'Count may be wrong',
  AlertType.overCapacity => 'Over capacity',
  AlertType.sensorFault => 'Sensor fault',
  AlertType.duplicateDevice => 'Duplicate device ID',
  AlertType.unknown => 'Alert',
};

IconData alertIcon(AlertType type) => switch (type) {
  AlertType.co2High => SolarIconsOutline.wind,
  AlertType.deviceOffline => SolarIconsOutline.wifiRouter,
  AlertType.counterUncalibrated => SolarIconsOutline.tuning,
  AlertType.countDrift => SolarIconsOutline.usersGroupRounded,
  AlertType.overCapacity => SolarIconsOutline.usersGroupTwoRounded,
  AlertType.sensorFault => SolarIconsOutline.dangerTriangle,
  AlertType.duplicateDevice => SolarIconsOutline.copy,
  AlertType.unknown => SolarIconsOutline.bell,
};

/// One sentence for the event log. Entries and exits carry no person, only the fact.
String eventSentence(RoomEvent event) {
  final detail = event.detail.trim();
  return switch (event.type) {
    EventType.entry => 'Someone came in',
    EventType.exit => 'Someone left',
    EventType.counterRestart =>
      detail.isEmpty ? 'Door counter restarted' : detail,
    EventType.calibrated => detail.isEmpty ? 'Door counter calibrated' : detail,
    EventType.countReset => detail.isEmpty ? 'Count reset to 0' : detail,
    EventType.deviceOffline =>
      detail.isEmpty ? 'A device went offline' : detail,
    EventType.deviceOnline =>
      detail.isEmpty ? 'A device came back online' : detail,
    EventType.alertRaised => detail.isEmpty ? 'An alert was raised' : detail,
    EventType.unknown => detail.isEmpty ? 'Something happened' : detail,
  };
}

IconData eventIcon(EventType type) => switch (type) {
  EventType.entry => SolarIconsOutline.login,
  EventType.exit => SolarIconsOutline.logout,
  EventType.counterRestart => SolarIconsOutline.restart,
  EventType.calibrated => SolarIconsOutline.tuning,
  EventType.countReset => SolarIconsOutline.refresh,
  EventType.deviceOffline => SolarIconsOutline.wifiRouter,
  EventType.deviceOnline => SolarIconsOutline.checkCircle,
  EventType.alertRaised => SolarIconsOutline.bellBing,
  EventType.unknown => SolarIconsOutline.infoCircle,
};

String alertSubtitle(Alert alert) => alert.roomName ?? alert.deviceId ?? '';
