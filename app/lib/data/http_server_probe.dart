import '../domain/repositories/settings_repository.dart';
import 'api_client.dart';
import 'dto/json_utils.dart';

class HttpServerProbe implements ServerProbe {
  @override
  Future<DateTime> check(String baseUrl) async {
    final api = ApiClient(baseUrl: baseUrl);
    try {
      final json = await api.getJson('/api/health');
      return ApiClient.decode(() => parseTime(json['serverTime']));
    } finally {
      api.close();
    }
  }
}
