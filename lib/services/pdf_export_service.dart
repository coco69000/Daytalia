import 'export_service.dart';

/// Service de compatibilité redirigeant vers [ExportService]
class PdfExportService {
  static Future<void> exportAutobiographie({
    required String authorName,
    required List<Map<String, dynamic>> chapters,
  }) async {
    await ExportService.exportToPdf(authorName: authorName, chapters: chapters);
  }
}
