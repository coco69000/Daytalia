// File: lib/services/export_service.dart
import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class ExportService {
  // ==========================================
  // 1. EXPORT FORMAT PDF (Livre imprimable)
  // ==========================================
  static Future<void> exportToPdf({
    required String authorName,
    required List<Map<String, dynamic>> chapters,
  }) async {
    final pdf = pw.Document();

    // Page de garde
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (context) {
          return pw.Center(
            child: pw.Column(
              mainAxisAlignment: pw.MainAxisAlignment.center,
              children: [
                pw.Text(
                  'Mon Autobiographie',
                  style: pw.TextStyle(
                    fontSize: 32,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  textAlign: pw.TextAlign.center,
                ),
                pw.SizedBox(height: 20),
                pw.Text(
                  authorName,
                  style: const pw.TextStyle(
                    fontSize: 20,
                    color: PdfColors.grey800,
                  ),
                ),
                pw.SizedBox(height: 60),
                pw.Text(
                  'Récit de vie rédigé sur Daytalia',
                  style: const pw.TextStyle(
                    fontSize: 12,
                    color: PdfColors.grey600,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );

    // Chapitres
    final RegExp imgRegExp = RegExp(r'\[IMAGE:(.*?)\]');
    for (var i = 0; i < chapters.length; i++) {
      final chap = chapters[i];
      final num = chap['number'] ?? (i + 1);
      final rawContent = chap['content'] as String? ?? '';
      // Nettoyage des balises images pour le flux textuel PDF standard
      final cleanContent = rawContent.replaceAll(imgRegExp, '\n[Photo]\n').trim();

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 48),
          build: (context) => [
            pw.Header(
              level: 0,
              child: pw.Text(
                'Chapitre $num',
                style: pw.TextStyle(
                  fontSize: 22,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.blue800,
                ),
              ),
            ),
            pw.SizedBox(height: 16),
            pw.Paragraph(
              text: cleanContent,
              style: const pw.TextStyle(
                fontSize: 12,
                lineSpacing: 5,
              ),
            ),
          ],
        ),
      );
    }

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Autobiographie_${authorName.replaceAll(' ', '_')}.pdf',
    );
  }

  // ==========================================
  // 2. EXPORT FORMAT MICROSOFT WORD (.DOCX)
  // ==========================================
  static Future<void> exportToDocx({
    required String authorName,
    required List<Map<String, dynamic>> chapters,
  }) async {
    final archive = Archive();

    // 1. [Content_Types].xml
    const contentTypesXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
</Types>''';
    _addFileToArchive(archive, '[Content_Types].xml', contentTypesXml);

    // 2. _rels/.rels
    const rootRelsXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>''';
    _addFileToArchive(archive, '_rels/.rels', rootRelsXml);

    // 3. word/document.xml (Contenu textuel)
    final buffer = StringBuffer();
    buffer.write('''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>
    <w:p>
      <w:pPr><w:jc w:val="center"/></w:pPr>
      <w:r><w:rPr><w:b/><w:sz w:val="56"/></w:rPr><w:t>Mon Autobiographie</w:t></w:r>
    </w:p>
    <w:p>
      <w:pPr><w:jc w:val="center"/></w:pPr>
      <w:r><w:rPr><w:i/><w:sz w:val="28"/><w:color w:val="555555"/></w:rPr><w:t>$authorName</w:t></w:r>
    </w:p>
    <w:p><w:r><w:br w:type="page"/></w:r></w:p>
''');

    final RegExp imgRegExp = RegExp(r'\[IMAGE:(.*?)\]');
    for (var i = 0; i < chapters.length; i++) {
      final chap = chapters[i];
      final num = chap['number'] ?? (i + 1);
      final rawContent = chap['content'] as String? ?? '';
      final cleanContent = rawContent.replaceAll(imgRegExp, '').trim();

      // Titre Chapitre
      buffer.write('''
    <w:p>
      <w:pPr><w:spacing w:before="360" w:after="200"/></w:pPr>
      <w:r><w:rPr><w:b/><w:sz w:val="36"/><w:color w:val="1E40AF"/></w:rPr><w:t>Chapitre $num</w:t></w:r>
    </w:p>
''');

      // Paragraphes du chapitre
      final paragraphs = cleanContent.split('\n\n');
      for (final p in paragraphs) {
        final sanitized = _escapeXml(p.trim());
        if (sanitized.isNotEmpty) {
          buffer.write('''
    <w:p>
      <w:pPr><w:spacing w:after="160" w:line="320" w:lineRule="auto"/></w:pPr>
      <w:r><w:rPr><w:sz w:val="24"/></w:rPr><w:t>$sanitized</w:t></w:r>
    </w:p>
''');
        }
      }
    }

    buffer.write('''
  </w:body>
</w:document>''');

    _addFileToArchive(archive, 'word/document.xml', buffer.toString());

    // Compression Zip / Docx
    final zipEncoder = ZipEncoder();
    final docxBytes = Uint8List.fromList(zipEncoder.encode(archive)!);

    // Partage et sauvegarde du fichier .docx
    await Printing.sharePdf(
      bytes: docxBytes,
      filename: 'Autobiographie_${authorName.replaceAll(' ', '_')}.docx',
    );
  }

  static void _addFileToArchive(Archive archive, String path, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  static String _escapeXml(String text) {
    return text
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }
}