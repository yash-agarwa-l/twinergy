import '../entities/csv_file.dart';

abstract class ExportRepository {
  Future<CsvFile> exportCsv(
    String roomId, {
    required DateTime from,
    required DateTime to,
  });
}

abstract class CsvSharer {
  Future<void> share(CsvFile file);
}
