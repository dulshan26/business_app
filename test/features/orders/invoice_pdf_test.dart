import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:own/features/orders/invoice_pdf.dart';
import 'package:own/features/orders/sales_order.dart';

void main() {
  /// How many pictures the invoice of this order has.
  Future<int> pictures(
    WidgetTester tester, {
    required String customer,
    required String item,
  }) async {
    final order = SalesOrder(
      id: 'order-1',
      customerName: customer,
      customerPhone: '0771234567',
      items: [
        {'name': item, 'quantity': 1, 'price': 9000, 'optionName': 'Black'},
      ],
      totalAmount: 9000,
      createdAt: DateTime(2026, 12, 20),
    );
    final pdf = await tester.runAsync(() => buildInvoicePdf(order));
    return RegExp(r'/Subtype ?/Image').allMatches(latin1.decode(pdf!)).length;
  }

  testWidgets('names the PDF font has no letters for go in as pictures', (
    tester,
  ) async {
    expect(await pictures(tester, customer: 'Nimal', item: 'Router'), 0);
    final latinOnly = await pictures(
      tester,
      customer: 'José – “Nimal” · 5"',
      item: 'Router',
    );
    expect(latinOnly, 0);
    final sinhala = await pictures(
      tester,
      customer: 'N.A. නිමල් පෙරේරා',
      item: 'රවුටරය',
    );
    expect(sinhala, greaterThanOrEqualTo(2));
  });
}
