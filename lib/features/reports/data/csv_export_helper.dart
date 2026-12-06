import 'csv_export_io.dart'
    if (dart.library.js_interop) 'csv_export_web.dart' as platform;

class CsvExportResult {
  const CsvExportResult({
    required this.downloadedOnWeb,
    this.savedFilePath,
  });

  final bool downloadedOnWeb;
  final String? savedFilePath;
}

/// Mengekspor string CSV: langsung mengunduh file di Web,
/// atau menyimpan file `.csv` lokal sementara di Mobile/Desktop.
Future<CsvExportResult> exportCsvFile({
  required String fileName,
  required String csvContent,
}) {
  return platform.exportCsvImpl(
    fileName: fileName,
    csvContent: csvContent,
  );
}
