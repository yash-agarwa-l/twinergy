import '../entities/device.dart';

abstract class DeviceRepository {
  Future<DeviceList> getDevices();

  Future<DeviceDetail> getDevice(String deviceId);

  /// A null [roomId] unassigns the device.
  Future<Device> assign(String deviceId, String? roomId);
}
