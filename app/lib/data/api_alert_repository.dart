import '../domain/entities/alert.dart';
import '../domain/entities/enums.dart';
import '../domain/repositories/alert_repository.dart';
import 'api_client.dart';
import 'dto/history_dto.dart';
import 'dto/json_utils.dart';

class ApiAlertRepository implements AlertRepository {
  ApiAlertRepository(this._api);

  final ApiClient _api;

  @override
  Future<List<Alert>> getAlerts(AlertStatus status) async {
    final json = await _api.getJson(
      '/api/alerts',
      query: {'status': status.wire},
    );
    return ApiClient.decode(
      () => asObjects(json['alerts']).map(alertFromJson).toList(),
    );
  }

  @override
  Future<Alert> acknowledge(int id, {required String by}) async {
    final json = await _api.postJson('/api/alerts/$id/ack', {'by': by});
    return ApiClient.decode(() => alertFromJson(json));
  }
}
