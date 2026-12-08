import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/entities/device.dart';
import 'live_rooms_provider.dart';
import 'repositories.dart';

const _refreshEvery = Duration(seconds: 5);

/// All devices, refreshed every 5 s while a screen watches it (the old list stays visible meanwhile).
final devicesProvider = FutureProvider.autoDispose<List<Device>>((ref) async {
  final timer = Timer(_refreshEvery, ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return (await ref.watch(deviceRepositoryProvider).getDevices()).devices;
});

/// Devices that belong to no room, the ones shown as "New".
final unassignedDevicesProvider =
    Provider.autoDispose<AsyncValue<List<Device>>>((ref) {
      return ref
          .watch(devicesProvider)
          .whenData((devices) => devices.where((d) => !d.isAssigned).toList());
    });

/// One device with its last raw payload, refreshed every 5 s while watched.
final deviceDetailProvider = FutureProvider.autoDispose
    .family<DeviceDetail, String>((ref, deviceId) {
      final timer = Timer(_refreshEvery, ref.invalidateSelf);
      ref.onDispose(timer.cancel);
      return ref.watch(deviceRepositoryProvider).getDevice(deviceId);
    });

final deviceActionsProvider = Provider<DeviceActions>(DeviceActions.new);

class DeviceActions {
  DeviceActions(this._ref);

  final Ref _ref;

  /// A null [roomId] unassigns. Throws a Failure, for example a conflict when the room
  /// already has a device of that type.
  Future<void> assign(String deviceId, String? roomId) async {
    await _ref.read(deviceRepositoryProvider).assign(deviceId, roomId);
    _ref.invalidate(devicesProvider);
    _ref.invalidate(deviceDetailProvider(deviceId));
    await _ref.read(liveRoomsProvider.notifier).refresh();
  }
}
