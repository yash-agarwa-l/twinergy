import '../domain/entities/device.dart';
import '../domain/repositories/device_repository.dart';
import 'api_client.dart';
import 'dto/room_dto.dart';

class ApiDeviceRepository implements DeviceRepository {
  ApiDeviceRepository(this._api);

  final ApiClient _api;

  @override
  Future<DeviceList> getDevices() async {
    final json = await _api.getJson('/api/devices');
    return ApiClient.decode(() => deviceListFromJson(json));
  }

  @override
  Future<DeviceDetail> getDevice(String deviceId) async {
    final json = await _api.getJson(
      '/api/devices/${Uri.encodeComponent(deviceId)}',
    );
    return ApiClient.decode(() => deviceDetailFromJson(json));
  }

  @override
  Future<Device> assign(String deviceId, String? roomId) async {
    final json = await _api.putJson(
      '/api/devices/${Uri.encodeComponent(deviceId)}',
      {'roomId': roomId},
    );
    return ApiClient.decode(() => deviceFromJson(json));
  }
}
