import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'csv_export_helper.dart';

Future<CsvExportResult> exportCsvImpl({
  required String fileName,
  required String csvContent,
}) async {
  final bytes = utf8.encode(csvContent);
  final blob = web.Blob(
    <JSUint8Array>[bytes.toJS].toJS,
    web.BlobPropertyBag(type: 'text/csv;charset=utf-8'),
  );
  final objectUrl = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = objectUrl
    ..download = fileName;
  anchor.click();
  web.URL.revokeObjectURL(objectUrl);

  return const CsvExportResult(downloadedOnWeb: true);
}
