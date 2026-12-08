import 'dart:convert';

import 'package:share_plus/share_plus.dart';

import '../../domain/entities/csv_file.dart';
import '../../domain/repositories/export_repository.dart';

/// Opens the phone's share sheet with the file.
class PlatformCsvSharer implements CsvSharer {
  @override
  Future<void> share(CsvFile file) async {
    final bytes = utf8.encode(file.content);
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'text/csv', name: file.name)],
        fileNameOverrides: [file.name],
        subject: file.name,
      ),
    );
  }
}
