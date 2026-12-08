import '../domain/entities/csv_file.dart';
import '../domain/repositories/export_repository.dart';
import '../domain/services/ist.dart';
import 'api_client.dart';
import 'dto/json_utils.dart';

class ApiExportRepository implements ExportRepository {
  ApiExportRepository(this._api);

  final ApiClient _api;

  @override
  Future<CsvFile> exportCsv(
    String roomId, {
    required DateTime from,
    required DateTime to,
  }) async {
    final content = await _api.getText(
      '/api/export.csv',
      query: {'room': roomId, 'from': isoParam(from), 'to': isoParam(to)},
    );
    return CsvFile(
      name: 'twinergy-$roomId-${istDateKey(from)}-to-${istDateKey(to)}.csv',
      content: content,
    );
  }
}
