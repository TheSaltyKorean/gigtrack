import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/money.dart';
import '../../core/reports.dart';
import '../../core/summary.dart';

class ReceiptImage {
  const ReceiptImage(this.caption, this.bytes);

  final String caption;
  final Uint8List bytes;
}

/// The built-in PDF fonts only cover Latin-1; anything else would throw.
String latin1Safe(String s) =>
    String.fromCharCodes(s.runes.map((r) => r <= 0xFF ? r : 0x3F)); // '?'

/// A year-end report: summary, the business mileage log, expenses, and the
/// receipt images. Built on the phone; nothing is uploaded.
Future<Uint8List> buildReportPdf({
  required int year,
  required Summary summary,
  required List<LogTrip> trips,
  required List<LogExpense> expenses,
  List<ReceiptImage> receipts = const [],
}) async {
  final doc = pw.Document(title: 'gigtrack $year report');
  String t(String s) => latin1Safe(s);
  final business = trips.where((x) => x.purpose == 'business').toList();

  final images = <(String, pw.MemoryImage)>[];
  for (final r in receipts) {
    try {
      images.add((r.caption, pw.MemoryImage(r.bytes)));
    } catch (_) {
      // Unsupported or corrupt image: skip it rather than fail the report.
    }
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      margin: const pw.EdgeInsets.all(36),
      footer: (c) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Page ${c.pageNumber} of ${c.pagesCount}',
          style: const pw.TextStyle(fontSize: 8),
        ),
      ),
      build: (c) => [
        pw.Text(
          'Mileage and expense report $year',
          style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 12),
        pw.Text(
          'Summary',
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        pw.TableHelper.fromTextArray(
          data: [
            ['Business miles', summary.businessMiles.toStringAsFixed(1)],
            ['Personal miles', summary.personalMiles.toStringAsFixed(1)],
            if (summary.unclassifiedMiles > 0)
              [
                'Not classified miles',
                summary.unclassifiedMiles.toStringAsFixed(1),
              ],
            [
              'Mileage deduction (standard rate)',
              formatCents(summary.mileageDeductionCents),
            ],
            [
              'Other deductible expenses',
              formatCents(summary.otherExpensesCents),
            ],
            [
              'Estimated total deduction',
              formatCents(summary.totalDeductionCents),
            ],
            [
              'Vehicle costs covered by the standard rate',
              formatCents(summary.vehicleCostsCents),
            ],
          ],
          cellStyle: const pw.TextStyle(fontSize: 10),
          cellAlignments: {1: pw.Alignment.centerRight},
        ),
        pw.SizedBox(height: 4),
        pw.Text(
          'Estimate only, not tax advice.',
          style: const pw.TextStyle(fontSize: 8),
        ),
        pw.SizedBox(height: 16),
        pw.Text(
          'Business mileage log',
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        if (business.isEmpty)
          pw.Text('No business trips.')
        else
          pw.TableHelper.fromTextArray(
            headers: ['Date', 'Time', 'Miles', 'Business purpose'],
            data: [
              for (final x in business)
                [
                  ymd(x.startedAt),
                  hm(x.startedAt),
                  x.miles.toStringAsFixed(1),
                  t(x.purposeText),
                ],
            ],
            headerStyle: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignments: {2: pw.Alignment.centerRight},
            columnWidths: {
              0: const pw.FixedColumnWidth(64),
              1: const pw.FixedColumnWidth(40),
              2: const pw.FixedColumnWidth(44),
              3: const pw.FlexColumnWidth(),
            },
          ),
        pw.SizedBox(height: 16),
        pw.Text(
          'Expenses',
          style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 4),
        if (expenses.isEmpty)
          pw.Text('No expenses.')
        else
          pw.TableHelper.fromTextArray(
            headers: [
              'Date',
              'Vendor',
              'Category',
              'Amount',
              'Biz %',
              'Deductible',
            ],
            data: [
              for (final e in expenses)
                [
                  ymd(e.date),
                  t(e.vendor ?? ''),
                  t(e.category),
                  formatCents(e.amountCents),
                  e.businessPercent.toStringAsFixed(0),
                  formatCents(e.deductibleCents),
                ],
            ],
            headerStyle: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellAlignments: {
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
              5: pw.Alignment.centerRight,
            },
          ),
      ],
    ),
  );

  for (final (caption, image) in images) {
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.letter,
        margin: const pw.EdgeInsets.all(36),
        build: (c) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              t(caption),
              style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
            ),
            pw.SizedBox(height: 8),
            pw.Expanded(
              child: pw.Center(child: pw.Image(image, fit: pw.BoxFit.contain)),
            ),
          ],
        ),
      ),
    );
  }
  return doc.save();
}
