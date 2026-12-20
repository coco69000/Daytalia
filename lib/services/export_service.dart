// File: lib/services/export_service.dart
import 'dart:convert';
import 'dart:typed_data';
import 'package:archive/archive.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

class ExportService {
  /// Nettoie les artefacts d'encodage courants (UTF-8 lu en ISO-8859-1)
  static String _cleanText(String input) {
    var text = input;
    final Map<String, String> mojibakeMap = {
      'Ã©': 'é',
      'Ã¨': 'è',
      'Ãª': 'ê',
      'Ã«': 'ë',
      'Ã\u00A0': 'à',
      'Ã ': 'à',
      'Ã¢': 'â',
      'Ã®': 'î',
      'Ã¯': 'ï',
      'Ã´': 'ô',
      'Ã¹': 'ù',
      'Ã»': 'û',
      'Ã§': 'ç',
      'Ã‰': 'É',
      'Ãˆ': 'È',
      'ÃŠ': 'Ê',
      'Ã€': 'À',
      'Ã‡': 'Ç',
      'â€™': "'",
      'â€˜': "'",
      'â€“': "–",
      'â€”': "—",
      'â€¦': "…",
      'Â«': "«",
      'Â»': "»",
      'Â°': "°",
      'Â ': " ",
    };

    mojibakeMap.forEach((corrupted, fixed) {
      text = text.replaceAll(corrupted, fixed);
    });

    return text;
  }

  // ==========================================
  // 1. EXPORT FORMAT PDF (Livre imprimable)
  // ==========================================
  static Future<void> exportToPdf({
    required String authorName,
    required List<Map<String, dynamic>> chapters,
  }) async {
    // Chargement de polices TrueType Google Fonts avec repli hors ligne
    pw.Font baseFont;
    pw.Font boldFont;
    pw.Font italicFont;
    try {
      baseFont = await PdfGoogleFonts.merriweatherRegular();
      boldFont = await PdfGoogleFonts.merriweatherBold();
      italicFont = await PdfGoogleFonts.merriweatherItalic();
    } catch (_) {
      baseFont = pw.Font.times();
      boldFont = pw.Font.timesBold();
      italicFont = pw.Font.timesItalic();
    }

    final pdf = pw.Document(
      theme: pw.ThemeData.withFont(
        base: baseFont,
        bold: boldFont,
        italic: italicFont,
      ),
    );

    final cleanAuthor = _cleanText(authorName);
    final safeAuthorFileName =
        cleanAuthor.replaceAll(RegExp(r'[^\w\-]+'), '_').replaceAll(RegExp(r'_+'), '_');
    final RegExp imgRegExp = RegExp(r'\[(?:IMAGE|PHOTO_FOR_PARAGRAPH_HERE):(.*?)\]');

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
                  cleanAuthor,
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
    for (var i = 0; i < chapters.length; i++) {
      final chap = chapters[i];
      final num = chap['number'] ?? (i + 1);
      final rawContent = chap['content'] as String? ?? '';

      final List<pw.Widget> contentWidgets = [];
      int lastEnd = 0;
      for (final match in imgRegExp.allMatches(rawContent)) {
        if (match.start > lastEnd) {
          final textPart = _cleanText(
            rawContent.substring(lastEnd, match.start).trim(),
          );
          for (final p
              in textPart
                  .split(RegExp(r'\r?\n'))
                  .map((s) => s.trim())
                  .where((s) => s.isNotEmpty)) {
            contentWidgets.add(
              pw.Paragraph(
                text: p,
                style: const pw.TextStyle(fontSize: 12, lineSpacing: 5),
              ),
            );
          }
        }

        final url = match.group(1)?.trim() ?? '';
        bool embedded = false;
        if (url.startsWith('http://') || url.startsWith('https://')) {
          try {
            final img = await networkImage(url).timeout(
              const Duration(seconds: 8),
            );
            contentWidgets.add(
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(vertical: 10),
                child: pw.Center(
                  child: pw.Image(
                    img,
                    fit: pw.BoxFit.contain,
                    height: 240,
                  ),
                ),
              ),
            );
            embedded = true;
          } catch (_) {}
        }
        if (!embedded) {
          contentWidgets.add(
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 6),
              child: pw.Text(
                '[Photo]',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontStyle: pw.FontStyle.italic,
                  color: PdfColors.grey600,
                ),
              ),
            ),
          );
        }
        lastEnd = match.end;
      }

      if (lastEnd < rawContent.length) {
        final remaining = _cleanText(rawContent.substring(lastEnd).trim());
        for (final p
            in remaining
                .split(RegExp(r'\r?\n'))
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)) {
          contentWidgets.add(
            pw.Paragraph(
              text: p,
              style: const pw.TextStyle(fontSize: 12, lineSpacing: 5),
            ),
          );
        }
      }

      pdf.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          maxPages: 200,
          margin: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 48),
          build:
              (context) => [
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
                ...contentWidgets,
              ],
        ),
      );
    }

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
      name: 'Autobiographie_$safeAuthorFileName.pdf',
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
    final cleanAuthor = _cleanText(authorName);

    // 1. [Content_Types].xml
    const contentTypesXml =
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
</Types>''';
    _addFileToArchive(archive, '[Content_Types].xml', contentTypesXml);

    // 2. _rels/.rels
    const rootRelsXml =
        '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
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
      <w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:b/><w:sz w:val="56"/></w:rPr><w:t xml:space="preserve">Mon Autobiographie</w:t></w:r>
    </w:p>
    <w:p>
      <w:pPr><w:jc w:val="center"/></w:pPr>
      <w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:i/><w:sz w:val="28"/><w:color w:val="555555"/></w:rPr><w:t xml:space="preserve">${_escapeXml(cleanAuthor)}</w:t></w:r>
    </w:p>
    <w:p><w:r><w:br w:type="page"/></w:r></w:p>
''');

    final RegExp imgRegExp = RegExp(r'\[(?:IMAGE|PHOTO_FOR_PARAGRAPH_HERE):(.*?)\]');
    for (var i = 0; i < chapters.length; i++) {
      final chap = chapters[i];
      final num = chap['number'] ?? (i + 1);
      final rawContent = chap['content'] as String? ?? '';
      final cleanContent = _cleanText(
        rawContent.replaceAllMapped(imgRegExp, (m) {
          final url = m.group(1)?.trim() ?? '';
          return url.isNotEmpty ? '\n[Photo : $url]\n' : '\n[Photo]\n';
        }).trim(),
      );

      // Titre Chapitre
      buffer.write('''
    <w:p>
      <w:pPr><w:spacing w:before="360" w:after="200"/></w:pPr>
      <w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:b/><w:sz w:val="36"/><w:color w:val="1E40AF"/></w:rPr><w:t xml:space="preserve">Chapitre $num</w:t></w:r>
    </w:p>
''');

      // Paragraphes du chapitre
      final paragraphs = cleanContent.split(RegExp(r'\r?\n'));
      for (final p in paragraphs) {
        final sanitized = _escapeXml(p.trim());
        if (sanitized.isNotEmpty) {
          buffer.write('''
    <w:p>
      <w:pPr><w:spacing w:after="160" w:line="320" w:lineRule="auto"/></w:pPr>
      <w:r><w:rPr><w:rFonts w:ascii="Calibri" w:hAnsi="Calibri"/><w:sz w:val="24"/></w:rPr><w:t xml:space="preserve">$sanitized</w:t></w:r>
    </w:p>
''');
        }
      }
    }

    buffer.write('''
  </w:body>
</w:document>''');

    _addFileToArchive(archive, 'word/document.xml', buffer.toString());

    final zipEncoder = ZipEncoder();
    final docxBytes = Uint8List.fromList(zipEncoder.encode(archive));
    final safeAuthorFileName =
        cleanAuthor.replaceAll(RegExp(r'[^\w\-]+'), '_').replaceAll(RegExp(r'_+'), '_');
    final filename = 'Autobiographie_$safeAuthorFileName.docx';

    await Share.shareXFiles([
      XFile.fromData(
        docxBytes,
        name: filename,
        mimeType:
            'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      ),
    ]);
  }

  static void _addFileToArchive(Archive archive, String path, String content) {
    final bytes = utf8.encode(content);
    archive.addFile(ArchiveFile(path, bytes.length, bytes));
  }

  /// Échappe uniquement les caractères réservés XML valides.
  /// ATTENTION : Ne JAMAIS échapper l'apostrophe (') en &apos; dans Word OpenXML !
  static String _escapeXml(String text) {
    return text
        .replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F]'), '')
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;');
  }
}
