import 'dart:convert';
import 'dart:io';

import 'csv_export_helper.dart';

Future<CsvExportResult> exportCsvImpl({
  required String fileName,
  required String csvContent,
}) async {
  try {
    final sep = Platform.pathSeparator;
    final dirPath = Directory.systemTemp.path.endsWith(sep)
        ? Directory.systemTemp.path
        : '${Directory.systemTemp.path}$sep';
    final file = File('$dirPath$fileName');
    file.writeAsStringSync(csvContent, encoding: utf8, flush: true);
    return CsvExportResult(
      downloadedOnWeb: false,
      savedFilePath: file.path,
    );
  } catch (_) {
    return const CsvExportResult(downloadedOnWeb: false);
  }
}
