import '../entities/device.dart';
import '../entities/enums.dart';
import '../entities/thresholds.dart';

Freshness freshnessAt(DateTime? updatedAt, DateTime now, Thresholds t) {
  if (updatedAt == null) return Freshness.offline;
  final age = now.difference(updatedAt);
  if (age < Duration(seconds: t.staleAfterSec)) return Freshness.live;
  if (age < Duration(seconds: t.offlineAfterSec)) return Freshness.stale;
  return Freshness.offline;
}

/// A faulty device keeps that status while it keeps sending.
DeviceStatus deviceStatusAt(Device device, DateTime now, Thresholds t) {
  final freshness = freshnessAt(device.lastSeen, now, t);
  if (freshness == Freshness.offline) return DeviceStatus.offline;
  if (device.status == DeviceStatus.faulty) return DeviceStatus.faulty;
  return freshness == Freshness.live ? DeviceStatus.online : DeviceStatus.stale;
}
