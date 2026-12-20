import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:own/features/orders/order_edit_page.dart';
import 'package:own/features/orders/sales_order.dart';

import '../../fake_store.dart';

void main() {
  Future<SalesOrder> addOrder(FirebaseFirestore db) async {
    await db.doc('sales_new/order-1').set({
      'customerName': 'Nimal',
      'customerPhone': '0771234567',
      'totalAmount': 9000,
      'createdAt': DateTime(2026, 12, 20),
      'status': 'Pending',
      'items': [
        {'id': 'router', 'name': 'Router', 'quantity': 1, 'price': 9000},
      ],
    });
    return SalesOrder.fromSnapshot(await db.doc('sales_new/order-1').get());
  }

  testWidgets('closes at once and saves only what was edited', (tester) async {
    final db = await openFakeStore();
    final order = await addOrder(db);
    await openPage(tester, OrderEditPage(order: order));

    await tester.enterText(find.widgetWithText(TextField, 'Nimal'), 'Kamal');
    // Someone books the courier while this page is open.
    await db.doc('sales_new/order-1').update({'trackingNumber': 'CA123'});
    await tester.tap(find.text('Save changes'));
    await wait(tester);

    expect(find.text('First page'), findsOneWidget);
    expect(find.text('Order saved'), findsOneWidget);
    final saved = (await db.doc('sales_new/order-1').get()).data()!;
    expect(saved['customerName'], 'Kamal');
    expect(saved['trackingNumber'], 'CA123');
    expect(saved['totalAmount'], 9000);
    expect((await db.doc('stock/router').get())['balance'], 10);
    await letNoticesClose(tester);
  });

  testWidgets('an edited phone must be a number, an old one may stay', (
    tester,
  ) async {
    final db = await openFakeStore();
    await addOrder(db);
    await db.doc('sales_new/order-1').update({'customerPhone2': '9471123456'});
    final order = SalesOrder.fromSnapshot(
      await db.doc('sales_new/order-1').get(),
    );
    Future<Map<String, dynamic>> saved() async =>
        (await db.doc('sales_new/order-1').get()).data()!;

    await openPage(tester, OrderEditPage(order: order));
    await tester.enterText(find.widgetWithText(TextField, 'Nimal'), 'Kamal');
    await tester.tap(find.text('Save changes'));
    await wait(tester);
    expect((await saved())['customerName'], 'Kamal');
    expect((await saved())['customerPhone2'], '9471123456');

    await openPage(tester, OrderEditPage(order: order));
    final phone2 = find.widgetWithText(TextField, '9471123456');
    await tester.enterText(phone2, '07112345');
    await tester.tap(find.text('Save changes'));
    await wait(tester);
    expect(find.text('Check the phone number'), findsOneWidget);
    expect((await saved())['customerPhone2'], '9471123456');

    await tester.enterText(
      find.widgetWithText(TextField, '07112345'),
      '+94711234567',
    );
    await tester.tap(find.text('Save changes'));
    await wait(tester);
    expect((await saved())['customerPhone2'], '0711234567');
    await letNoticesClose(tester);
  });

  testWidgets('changing a quantity updates the total and stock', (
    tester,
  ) async {
    final db = await openFakeStore();
    final order = await addOrder(db);
    await openPage(tester, OrderEditPage(order: order));

    await tester.tap(find.byTooltip('One more'));
    await tester.pump();
    expect(find.text('18000.00'), findsOneWidget);
    await tester.tap(find.text('Add item'));
    await wait(tester);
    await tester.tap(find.byType(ListTile).last);
    await wait(tester);
    expect(find.text('27000.00'), findsOneWidget);

    await tester.tap(find.text('Save changes'));
    await wait(tester);
    final saved = (await db.doc('sales_new/order-1').get()).data()!;
    expect((saved['items'] as List).single['quantity'], 3);
    expect(saved['totalAmount'], 27000);
    expect((await db.doc('stock/router').get())['balance'], 8);
    await letNoticesClose(tester);
  });
}
