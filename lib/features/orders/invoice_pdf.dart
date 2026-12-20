import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:own/core/money.dart';
import 'package:own/core/parse.dart';
import 'package:own/features/orders/item_selection.dart';
import 'package:own/features/orders/sales_order.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

const _navy = PdfColor.fromInt(0xFF102A43);
const _lightBlue = PdfColor.fromInt(0xFFE6EEF5);
const _grey = PdfColor.fromInt(0xFFB8C2CC);

Future<Uint8List> buildInvoicePdf(
  SalesOrder order, {
  PdfPageFormat pageFormat = PdfPageFormat.a4,
}) async {
  final regular = await rootBundle.load('asset/fonts/Roboto-Regular.ttf');
  final bold = await rootBundle.load('asset/fonts/Roboto-Bold.ttf');
  final pdf = pw.Document(
    theme: pw.ThemeData.withFont(
      base: pw.Font.ttf(regular),
      bold: pw.Font.ttf(bold),
    ),
  );

  // Names come from customers, so they can be in any language.
  final known = TtfParser(regular).charToGlyphIndexMap;
  Future<pw.Widget> name(String text, double size, double maxWidth) async =>
      text.runes.every(known.containsKey)
      ? pw.Text(text, style: pw.TextStyle(fontSize: size))
      : await _drawn(text, size, maxWidth);
  final customerName = await name(order.customerName ?? 'N/A', 9, 230);
  final itemNames = [
    for (final item in order.items)
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          await name(item['name']?.toString() ?? 'Item', 8.5, 330),
          if (itemSelectionLabel(item).isNotEmpty)
            await name(itemSelectionLabel(item), 8.5, 330),
        ],
      ),
  ];
  final itemsTotal = order.items.fold(
    0.0,
    (sum, item) => sum + asDouble(item['price']) * asInt(item['quantity']),
  );
  // A total above the items' prices includes delivery; one below, a discount.
  final difference = order.items.isEmpty ? 0.0 : order.totalAmount - itemsTotal;

  pdf.addPage(
    pw.Page(
      pageFormat: pageFormat,
      margin: const pw.EdgeInsets.symmetric(horizontal: 40, vertical: 32),
      build: (context) => pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [_heading('TECHTONIC', 22), _heading('INVOICE', 28)],
          ),
          pw.SizedBox(height: 8),
          pw.Container(height: 2, color: _navy),
          pw.SizedBox(height: 12),
          _details(order, customerName),
          pw.SizedBox(height: 16),
          _itemsTable(order, itemNames),
          pw.SizedBox(height: 16),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.SizedBox(
              width: 220,
              child: pw.Table(
                border: pw.TableBorder.all(color: _grey, width: 0.5),
                children: [
                  if (order.items.isNotEmpty)
                    _totalRow('Subtotal', money(itemsTotal)),
                  if (difference > 0) _totalRow('Shipping', money(difference)),
                  if (difference < 0)
                    _totalRow('Discount', '- ${money(-difference)}'),
                  _totalRow('TOTAL', money(order.totalAmount), isTotal: true),
                ],
              ),
            ),
          ),
          pw.SizedBox(height: 20),
          _heading('Notes / Terms', 10),
          pw.SizedBox(height: 4),
          pw.Text(
            'Please keep this invoice for your records and warranty/service '
            'purposes where applicable.',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
          pw.Spacer(),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
            children: [
              _signature('Authorized Signature'),
              _signature('Customer Signature'),
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Center(
            child: pw.Text(
              'This is a computer generated invoice. No signature is required.',
              style: pw.TextStyle(
                fontSize: 8,
                fontStyle: pw.FontStyle.italic,
                color: PdfColors.grey600,
              ),
            ),
          ),
        ],
      ),
    ),
  );
  return pdf.save();
}

/// [text] as a picture. The PDF's font has no Sinhala or Tamil letters, and the
/// PDF package can't join them, so Flutter draws them as it does on screen.
Future<pw.Widget> _drawn(String text, double size, double maxWidth) async {
  const sharpness = 6.0; // 432 dots per inch, for print.
  final painter = TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: 'Roboto',
        fontSize: size,
        color: const Color(0xFF000000),
      ),
    ),
    textDirection: ui.TextDirection.ltr,
  )..layout(maxWidth: maxWidth);
  final recorder = ui.PictureRecorder();
  painter.paint(Canvas(recorder)..scale(sharpness), Offset.zero);
  final picture = await recorder.endRecording().toImage(
    (painter.width * sharpness).ceil(),
    (painter.height * sharpness).ceil(),
  );
  final png = await picture.toByteData(format: ui.ImageByteFormat.png);
  return pw.Image(
    pw.MemoryImage(png!.buffer.asUint8List()),
    width: painter.width,
    height: painter.height,
  );
}

pw.Widget _heading(String text, double size) => pw.Text(
  text,
  style: pw.TextStyle(
    fontSize: size,
    fontWeight: pw.FontWeight.bold,
    color: _navy,
  ),
);

pw.Widget _details(SalesOrder order, pw.Widget customerName) {
  return pw.Row(
    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
    crossAxisAlignment: pw.CrossAxisAlignment.start,
    children: [
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          _detail('Customer Name:', customerName),
          _detail('Phone Number:', _small(order.customerPhone)),
          _detail(
            'Date:',
            _small(DateFormat('dd / MM / yyyy').format(order.createdAt)),
          ),
          _detail('Invoice No:', _small(order.id)),
        ],
      ),
      pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.end,
        children: [
          _detail('Brand:', _small('TECHTONIC')),
          _detail('Payment Status:', _small(order.status.label)),
          _detail('Warranty:', _small('12 Months')),
          _detail('Reference:', _small('#${order.id}')),
        ],
      ),
    ],
  );
}

pw.Widget _small(String text) =>
    pw.Text(text, style: const pw.TextStyle(fontSize: 9));

pw.Widget _detail(String label, pw.Widget value) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(vertical: 2),
    child: pw.Row(
      mainAxisSize: pw.MainAxisSize.min,
      children: [_heading('$label ', 9), value],
    ),
  );
}

pw.Widget _itemsTable(SalesOrder order, List<pw.Widget> names) {
  return pw.Table(
    border: pw.TableBorder.all(color: _grey, width: 0.5),
    columnWidths: const {
      0: pw.FixedColumnWidth(35),
      1: pw.FlexColumnWidth(3.5),
      2: pw.FixedColumnWidth(50),
      3: pw.FixedColumnWidth(80),
    },
    children: [
      pw.TableRow(
        decoration: const pw.BoxDecoration(color: _navy),
        children: [
          _cell('#', align: pw.TextAlign.center, isHeader: true),
          _cell('ITEM NAME', isHeader: true),
          _cell('QTY', align: pw.TextAlign.center, isHeader: true),
          _cell('PRICE', align: pw.TextAlign.right, isHeader: true),
        ],
      ),
      if (order.items.isEmpty)
        _itemRow(
          1,
          pw.Text('Sales Order Item', style: const pw.TextStyle(fontSize: 8.5)),
          1,
          money(order.totalAmount),
        ),
      for (final (index, item) in order.items.indexed)
        _itemRow(
          index + 1,
          names[index],
          asInt(item['quantity']),
          money(asDouble(item['price'])),
        ),
    ],
  );
}

pw.TableRow _itemRow(int number, pw.Widget name, int quantity, String price) =>
    pw.TableRow(
      children: [
        _cell('$number', align: pw.TextAlign.center),
        pw.Padding(padding: const pw.EdgeInsets.all(6), child: name),
        _cell('$quantity', align: pw.TextAlign.center),
        _cell(price, align: pw.TextAlign.right),
      ],
    );

pw.Widget _cell(
  String text, {
  bool isHeader = false,
  pw.TextAlign align = pw.TextAlign.left,
}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.all(6),
    child: pw.Text(
      text,
      textAlign: align,
      style: pw.TextStyle(
        fontSize: isHeader ? 9 : 8.5,
        fontWeight: isHeader ? pw.FontWeight.bold : pw.FontWeight.normal,
        color: isHeader ? PdfColors.white : PdfColors.black,
      ),
    ),
  );
}

pw.TableRow _totalRow(String label, String amount, {bool isTotal = false}) {
  final style = pw.TextStyle(
    fontSize: isTotal ? 10 : 9,
    fontWeight: isTotal ? pw.FontWeight.bold : pw.FontWeight.normal,
  );
  return pw.TableRow(
    decoration: isTotal ? const pw.BoxDecoration(color: _lightBlue) : null,
    children: [
      pw.Padding(
        padding: const pw.EdgeInsets.all(6),
        child: pw.Text(label, style: style),
      ),
      pw.Padding(
        padding: const pw.EdgeInsets.all(6),
        child: pw.Text(amount, textAlign: pw.TextAlign.right, style: style),
      ),
    ],
  );
}

pw.Widget _signature(String label) {
  return pw.Column(
    children: [
      pw.Container(width: 140, height: 0.8, color: PdfColors.black),
      pw.SizedBox(height: 4),
      _small(label),
    ],
  );
}
