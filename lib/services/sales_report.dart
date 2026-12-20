import 'package:flutter/services.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/flora_models.dart';
import '../widgets/common_widgets.dart' show formatMoney;

enum SalesPeriod {
  week('7 days', 7),
  month('30 days', 30),
  custom('Custom', null),
  all('All time', null);

  const SalesPeriod(this.label, this.days);
  final String label;
  final int? days;
}

String reportDate(DateTime date) => date.toIso8601String().split('T').first;

/// Report the same snapshot in the dashboard, order breakdown and export.
class SalesReport {
  SalesReport(
    List<FloraOrder> orders,
    this.period,
    this.asOf, {
    this.start,
    this.end,
  }) {
    final today = DateTime(asOf.year, asOf.month, asOf.day);
    final days = period.days;
    var rangeStart = start;
    var rangeEnd = end;
    rangeStart ??= days == null
        ? null
        : DateTime(today.year, today.month, today.day - days + 1);
    rangeEnd ??= period == SalesPeriod.all ? null : asOf;
    if (rangeStart != null) {
      rangeStart = DateTime(rangeStart.year, rangeStart.month, rangeStart.day);
    }
    if (rangeEnd != null) {
      rangeEnd = DateTime(
        rangeEnd.year,
        rangeEnd.month,
        rangeEnd.day,
        23,
        59,
        59,
        999,
        999,
      );
    }
    for (final order in orders) {
      if (order.status != OrderStatus.delivered) continue;
      if (rangeStart != null &&
          (order.salesDate.isBefore(rangeStart) ||
              order.salesDate.isAfter(rangeEnd ?? asOf))) {
        continue;
      }
      delivered.add(order);
      grossCents += (order.total * 100).round();
      for (final line in order.lines) {
        itemCount += line.quantity;
        productCents += (line.product.price * 100).round() * line.quantity;
        final name = line.product.name;
        sold[name] = (sold[name] ?? 0) + line.quantity;
      }
    }
    delivered.sort((a, b) => b.salesDate.compareTo(a.salesDate));
    label = rangeStart == null
        ? 'All time'
        : '${reportDate(rangeStart)} to ${reportDate(rangeEnd ?? asOf)}';
  }

  final DateTime asOf;
  final SalesPeriod period;
  final DateTime? start;
  final DateTime? end;
  final delivered = <FloraOrder>[];
  final sold = <String, int>{};
  late final String label;
  int grossCents = 0;
  int productCents = 0;
  int itemCount = 0;
  int get customers =>
      delivered.map((o) => o.customerId ?? o.customer).toSet().length;
  double get gross => grossCents / 100;
  double get merchandise => productCents / 100;
  double get fees => (grossCents - productCents) / 100;
  double get average => delivered.isEmpty ? 0 : gross / delivered.length;
  List<MapEntry<String, int>> get ranking =>
      sold.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
}

Future<Uint8List> buildSalesPdf(SalesReport report) async {
  final regular = pw.Font.ttf(
    await rootBundle.load('assets/fonts/roboto-regular.ttf'),
  );
  final bold = pw.Font.ttf(
    await rootBundle.load('assets/fonts/roboto-bold.ttf'),
  );
  final file = pw.Document(
    title: 'FloraLuxe sales report',
    theme: pw.ThemeData.withFont(base: regular, bold: bold),
  );
  const plum = PdfColor.fromInt(0xff38202e);
  const berry = PdfColor.fromInt(0xff932f59);
  const tint = PdfColor.fromInt(0xfff8eff3);
  final small = pw.TextStyle(fontSize: 10, color: plum);
  pw.Widget heading(String text) => pw.Padding(
    padding: const pw.EdgeInsets.only(top: 18, bottom: 8),
    child: pw.Text(
      text,
      style: pw.TextStyle(
        fontSize: 15,
        color: plum,
        fontWeight: pw.FontWeight.bold,
      ),
    ),
  );
  pw.Widget table(List<String> headings, List<List<String>> rows) =>
      pw.TableHelper.fromTextArray(
        headers: headings,
        data: rows,
        border: null,
        headerDecoration: const pw.BoxDecoration(color: plum),
        headerStyle: pw.TextStyle(
          fontWeight: pw.FontWeight.bold,
          color: PdfColors.white,
          fontSize: 10,
        ),
        headerAlignment: pw.Alignment.centerLeft,
        cellAlignment: pw.Alignment.centerLeft,
        cellAlignments: {headings.length - 1: pw.Alignment.centerRight},
        cellStyle: small,
        oddRowDecoration: const pw.BoxDecoration(color: tint),
        columnWidths: {
          0: const pw.FlexColumnWidth(3),
          for (int i = 1; i < headings.length; i++)
            i: const pw.FlexColumnWidth(2),
        },
        cellPadding: const pw.EdgeInsets.symmetric(vertical: 6, horizontal: 9),
      );
  final summary = {
    'Total collected': formatMoney(report.gross),
    'Flower sales': formatMoney(report.merchandise),
    'Delivery fees': formatMoney(report.fees),
    'Average order': formatMoney(report.average),
  };
  file.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(38),
      maxPages: 1000,
      footer: (context) => pw.Column(
        children: [
          pw.Divider(color: berry),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'FloraLuxe    /    ${report.label}    /    PHP',
                style: small,
              ),
              pw.Text(
                '${context.pageNumber} of ${context.pagesCount}',
                style: small,
              ),
            ],
          ),
        ],
      ),
      build: (context) => [
        pw.Text(
          'FLORALUXE',
          style: pw.TextStyle(
            color: berry,
            fontWeight: pw.FontWeight.bold,
            letterSpacing: 2,
            fontSize: 12,
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Text(
          'Sales report',
          style: pw.TextStyle(
            color: plum,
            fontSize: 28,
            fontWeight: pw.FontWeight.bold,
          ),
        ),
        pw.SizedBox(height: 5),
        pw.Text(
          'Delivered orders    /    ${report.label}    /    Generated ${reportDate(report.asOf)}',
          style: small,
        ),
        pw.SizedBox(height: 18),
        pw.Container(
          color: tint,
          padding: const pw.EdgeInsets.all(12),
          child: pw.Row(
            children: [
              for (final entry in summary.entries)
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(entry.key, style: small),
                      pw.SizedBox(height: 5),
                      pw.FittedBox(
                        fit: pw.BoxFit.scaleDown,
                        child: pw.Text(
                          entry.value,
                          style: pw.TextStyle(
                            color: berry,
                            fontWeight: pw.FontWeight.bold,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        pw.SizedBox(height: 12),
        pw.Text(
          'Delivered orders  ${report.delivered.length}      |      Items sold  ${report.itemCount}      |      Customers  ${report.customers}',
          style: small,
        ),
        if (report.delivered.isEmpty) ...[
          heading('No delivered orders'),
          pw.Text(
            'There were no completed deliveries for the selected period.',
            style: small,
          ),
        ] else ...[
          heading('Sales by product'),
          table(
            ['Product', 'Units sold'],
            [
              for (final item in report.ranking) [item.key, '${item.value}'],
            ],
          ),
          heading('Delivered orders'),
          table(
            ['Order', 'Date', 'Items', 'Collected'],
            [
              for (final order in report.delivered)
                [
                  order.id,
                  reportDate(order.salesDate),
                  '${order.lines.fold<int>(0, (n, line) => n + line.quantity)}',
                  formatMoney(order.total),
                ],
            ],
          ),
        ],
      ],
    ),
  );
  return file.save();
}
