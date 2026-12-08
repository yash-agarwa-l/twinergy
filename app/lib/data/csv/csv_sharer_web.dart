import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../../domain/entities/csv_file.dart';
import '../../domain/repositories/export_repository.dart';

/// Saves the file as a normal browser download.
class PlatformCsvSharer implements CsvSharer {
  @override
  Future<void> share(CsvFile file) async {
    final blob = web.Blob(
      [utf8.encode(file.content).toJS].toJS,
      web.BlobPropertyBag(type: 'text/csv;charset=utf-8'),
    );
    final url = web.URL.createObjectURL(blob);
    final link = web.HTMLAnchorElement()
      ..href = url
      ..download = file.name;
    web.document.body!.append(link);
    link.click();
    link.remove();
    // Revoking at once can cancel the download in some browsers.
    Future.delayed(
      const Duration(minutes: 1),
      () => web.URL.revokeObjectURL(url),
    );
  }
}
