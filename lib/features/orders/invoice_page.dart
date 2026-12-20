import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/features/orders/invoice_pdf.dart';
import 'package:own/features/orders/sales_order.dart';
import 'package:printing/printing.dart';

/// The order's invoice, ready to print or share.
class InvoicePage extends StatefulWidget {
  final SalesOrder order;

  const InvoicePage({super.key, required this.order});

  static void open(SalesOrder order) =>
      Get.to(() => InvoicePage(order: order), routeName: '/orders/invoice');

  @override
  State<InvoicePage> createState() => _InvoicePageState();
}

class _InvoicePageState extends State<InvoicePage> {
  @override
  void initState() {
    super.initState();
    PaintingBinding.instance.systemFonts.addListener(_drawAgain);
  }

  @override
  void dispose() {
    PaintingBinding.instance.systemFonts.removeListener(_drawAgain);
    super.dispose();
  }

  /// On the web, Sinhala letters arrive a moment after they are first needed.
  void _drawAgain() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final order = widget.order;
    return Scaffold(
      appBar: AppBar(title: Text('Invoice for ${order.title}')),
      body: PdfPreview(
        build: (format) => buildInvoicePdf(order, pageFormat: format),
        pdfFileName: 'Invoice ${order.id}.pdf',
        canChangeOrientation: false,
        canDebug: false,
      ),
    );
  }
}
