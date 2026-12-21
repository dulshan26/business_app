import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:own/features/orders/orders_page.dart';

import '../../fake_store.dart';

void main() {
  testWidgets('finds a parcel by tracking number from any tab', (tester) async {
    final db = await openFakeStore();
    Map<String, dynamic> order(String name, String status) => {
      'customerName': name,
      'customerPhone': '0771234567',
      'totalAmount': 9000,
      'createdAt': DateTime(2026, 12, 21),
      'status': status,
      'items': const [],
    };
    await db.doc('sales_new/a').set(order('Nimal', 'Pending'));
    await db.doc('sales_new/b').set({
      ...order('Kamal', 'Sent'),
      'customerPhone': '0751234567',
      'custonerPhone2': '0711234567',
      'trackingNumber': 'CA12345678',
      // Finished at the courier, so opening the page asks the courier nothing.
      'courierStatus': 'DELIVERED',
    });
    await openPage(tester, const OrdersPage());
    expect(find.text('Nimal'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ca 1234');
    await wait(tester);
    expect(find.text('No matching orders in Pending'), findsOneWidget);
    await tester.tap(find.text('Show 1 in Sent'));
    await wait(tester);
    expect(find.text('Kamal'), findsOneWidget);
    expect(find.text('CA12345678'), findsOneWidget);
    expect(find.text('0711234567'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '071 123 4567');
    await wait(tester);
    expect(find.text('Kamal'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'CA999');
    await wait(tester);
    expect(find.text('No matching orders in Sent'), findsOneWidget);
    expect(find.textContaining('Show '), findsNothing);

    // Closes the page, which stops its courier timer.
    await tester.pumpWidget(const SizedBox());
  });
}
