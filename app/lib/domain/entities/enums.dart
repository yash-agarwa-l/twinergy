T _parse<T>(List<T> values, String Function(T) wire, Object? raw, T fallback) {
  for (final value in values) {
    if (wire(value) == raw) return value;
  }
  return fallback;
}

enum RoomState {
  occupied('occupied'),
  likelyOccupied('likely_occupied'),
  vacant('vacant'),
  likelyVacant('likely_vacant'),
  unknown('unknown');

  const RoomState(this.wire);
  final String wire;

  static RoomState parse(Object? raw) =>
      _parse(values, (v) => v.wire, raw, unknown);
}

enum Freshness {
  live('live'),
  stale('stale'),
  offline('offline');

  const Freshness(this.wire);
  final String wire;

  static Freshness parse(Object? raw) =>
      _parse(values, (v) => v.wire, raw, offline);
}

enum Co2Band {
  good('good'),
  elevated('elevated'),
  high('high');

  const Co2Band(this.wire);
  final String wire;

  static Co2Band parse(Object? raw) => _parse(values, (v) => v.wire, raw, good);
}

enum Trend {
  rising('rising'),
  steady('steady'),
  falling('falling');

  const Trend(this.wire);
  final String wire;

  static Trend parse(Object? raw) => _parse(values, (v) => v.wire, raw, steady);
}

enum DeviceType {
  air('air'),
  counter('counter'),
  unknown('unknown');

  const DeviceType(this.wire);
  final String wire;

  static DeviceType parse(Object? raw) =>
      _parse(values, (v) => v.wire, raw, unknown);
}

enum DeviceStatus {
  online('online'),
  stale('stale'),
  offline('offline'),
  faulty('faulty');

  const DeviceStatus(this.wire);
  final String wire;

  static DeviceStatus parse(Object? raw) =>
      _parse(values, (v) => v.wire, raw, offline);
}

enum AlertType {
  co2High('co2_high'),
  deviceOffline('device_offline'),
  counterUncalibrated('counter_uncalibrated'),
  countDrift('count_drift'),
  overCapacity('over_capacity'),
  sensorFault('sensor_fault'),
  duplicateDevice('duplicate_device'),
  unknown('unknown');

  const AlertType(this.wire);
  final String wire;

  static AlertType parse(Object? raw) =>
      _parse(values, (v) => v.wire, raw, unknown);
}

enum EventType {
  entry('entry'),
  exit('exit'),
  counterRestart('counter_restart'),
  calibrated('calibrated'),
  countReset('count_reset'),
  deviceOffline('device_offline'),
  deviceOnline('device_online'),
  alertRaised('alert_raised'),
  unknown('unknown');

  const EventType(this.wire);
  final String wire;

  static EventType parse(Object? raw) =>
      _parse(values, (v) => v.wire, raw, unknown);
}

enum AlertStatus {
  active('active'),
  past('past'),
  all('all');

  const AlertStatus(this.wire);
  final String wire;
}

/// `weak` means the counter is polled and sends no uptime, so a restart can be missed.
enum RestartDetection {
  reliable('reliable'),
  weak('weak');

  const RestartDetection(this.wire);
  final String wire;

  static RestartDetection? parse(Object? raw) => raw == null
      ? null
      : _parse<RestartDetection>(values, (v) => v.wire, raw, reliable);
}
