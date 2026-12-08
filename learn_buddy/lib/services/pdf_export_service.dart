import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/flashcard_model.dart';

/// Converts a Learn Buddy Chapter Cheat Sheet into a clean, styled A4 printable PDF.
class PdfExportService {
  static Future<void> exportCheatSheetPdf(CheatSheetModel sheet) async {
    final doc = pw.Document();

    final deepLav = PdfColor.fromHex('#483F72');
    final lavSoft = PdfColor.fromHex('#EDE7F6');
    final marigold = PdfColor.fromHex('#F0C38E');
    final warmPaper = PdfColor.fromHex('#FFF9F5');
    final coral = PdfColor.fromHex('#E07A5F');
    final textDark = PdfColor.fromHex('#2D2342');
    final textMuted = PdfColor.fromHex('#6B6280');

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => [
          // Header Banner
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: deepLav,
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'LEARN BUDDY • 1-PAGE EXAM CHEAT SHEET',
                        style: pw.TextStyle(
                          color: marigold,
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        sheet.title,
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: pw.BoxDecoration(
                    color: marigold,
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Text(
                    'Class ${sheet.studentClass} • ${sheet.subject}',
                    style: pw.TextStyle(
                      color: textDark,
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),

          // Key Formulas Box
          if (sheet.keyFormulas.isNotEmpty) ...[
            _sectionTitle('KEY FORMULAS & EQUATIONS', deepLav),
            pw.SizedBox(height: 6),
            ...sheet.keyFormulas.map(
              (f) => pw.Container(
                margin: const pw.EdgeInsets.only(bottom: 6),
                padding: const pw.EdgeInsets.all(10),
                decoration: pw.BoxDecoration(
                  color: lavSoft,
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(color: deepLav, width: 0.6),
                ),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Row(
                      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                      children: [
                        pw.Text(
                          f['name'] ?? 'Formula',
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 10.5,
                            color: deepLav,
                          ),
                        ),
                        pw.Text(
                          f['formula'] ?? '',
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 11,
                            color: textDark,
                          ),
                        ),
                      ],
                    ),
                    if ((f['note'] ?? '').isNotEmpty) ...[
                      pw.SizedBox(height: 3),
                      pw.Text(
                        f['note']!,
                        style: pw.TextStyle(fontSize: 9, color: textMuted),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            pw.SizedBox(height: 10),
          ],

          // Important Definitions
          if (sheet.definitions.isNotEmpty) ...[
            _sectionTitle('IMPORTANT DEFINITIONS', deepLav),
            pw.SizedBox(height: 6),
            ...sheet.definitions.map(
              (d) => pw.Padding(
                padding: const pw.EdgeInsets.only(bottom: 5),
                child: pw.RichText(
                  text: pw.TextSpan(
                    children: [
                      pw.TextSpan(
                        text: '• ${d['term'] ?? ''}: ',
                        style: pw.TextStyle(
                          fontWeight: pw.FontWeight.bold,
                          fontSize: 10,
                          color: textDark,
                        ),
                      ),
                      pw.TextSpan(
                        text: d['meaning'] ?? '',
                        style: pw.TextStyle(fontSize: 10, color: textMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            pw.SizedBox(height: 10),
          ],

          // Board High-Yield Points
          if (sheet.highYieldPoints.isNotEmpty) ...[
            _sectionTitle('BOARD-IMPORTANT HIGH-YIELD POINTS', deepLav),
            pw.SizedBox(height: 6),
            pw.Container(
              padding: const pw.EdgeInsets.all(10),
              decoration: pw.BoxDecoration(
                color: warmPaper,
                borderRadius: pw.BorderRadius.circular(6),
                border: pw.Border.all(color: marigold, width: 0.8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: sheet.highYieldPoints
                    .map(
                      (pt) => pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 4),
                        child: pw.Text('✓  $pt', style: pw.TextStyle(fontSize: 10, color: textDark)),
                      ),
                    )
                    .toList(),
              ),
            ),
            pw.SizedBox(height: 10),
          ],

          // Common Mistakes & Quick Mnemonics
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              if (sheet.commonMistakes.isNotEmpty)
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      color: PdfColor.fromHex('#FFF5F2'),
                      borderRadius: pw.BorderRadius.circular(6),
                      border: pw.Border.all(color: coral, width: 0.7),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'COMMON MISTAKES TO AVOID',
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 9.5,
                            color: coral,
                          ),
                        ),
                        pw.SizedBox(height: 5),
                        ...sheet.commonMistakes.map(
                          (m) => pw.Padding(
                            padding: const pw.EdgeInsets.only(bottom: 3),
                            child: pw.Text('! $m', style: pw.TextStyle(fontSize: 9.2, color: textDark)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              if (sheet.commonMistakes.isNotEmpty && sheet.quickMnemonics.isNotEmpty)
                pw.SizedBox(width: 10),
              if (sheet.quickMnemonics.isNotEmpty)
                pw.Expanded(
                  child: pw.Container(
                    padding: const pw.EdgeInsets.all(10),
                    decoration: pw.BoxDecoration(
                      color: lavSoft,
                      borderRadius: pw.BorderRadius.circular(6),
                      border: pw.Border.all(color: deepLav, width: 0.7),
                    ),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'MEMORY TRICKS & MNEMONICS',
                          style: pw.TextStyle(
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 9.5,
                            color: deepLav,
                          ),
                        ),
                        pw.SizedBox(height: 5),
                        ...sheet.quickMnemonics.map(
                          (m) => pw.Padding(
                            padding: const pw.EdgeInsets.only(bottom: 3),
                            child: pw.Text('★ $m', style: pw.TextStyle(fontSize: 9.2, color: textDark)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => doc.save(),
      name: '${sheet.subject}_${sheet.chapter}_CheatSheet.pdf'.replaceAll(' ', '_'),
    );
  }

  static pw.Widget _sectionTitle(String text, PdfColor color) {
    return pw.Text(
      text,
      style: pw.TextStyle(
        fontSize: 10.5,
        fontWeight: pw.FontWeight.bold,
        color: color,
        letterSpacing: 0.5,
      ),
    );
  }
}
