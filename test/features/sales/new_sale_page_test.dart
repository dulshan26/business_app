import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:own/features/customers/customer.dart';
import 'package:own/features/sales/new_sale_page.dart';

import '../../fake_store.dart';

void main() {
  const customer = Customer(
    id: 'nimal',
    name: 'Nimal',
    phone: '0771234567',
    address: 'Kandy',
  );
  final saveButton = find.text('Complete & save sale');

  testWidgets('saves the sale and goes back to the first page', (tester) async {
    final db = await openFakeStore();
    await openPage(tester, const NewSalePage(customer: customer));

    await tester.tap(find.text('Router'));
    await tester.pump();
    await tester.tap(find.text('Router').first);
    await tester.pump();
    expect(find.text('18000.00'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '17500');
    // An impatient double press.
    await tester.tap(saveButton);
    await tester.tap(saveButton, warnIfMissed: false);
    await wait(tester);

    expect(find.text('First page'), findsOneWidget);
    expect(find.text('Sale saved and stock updated'), findsOneWidget);
    final order = (await db.collection('sales_new').get()).docs.single.data();
    expect(order['totalAmount'], 17500);
    expect(order['customerName'], 'Nimal');
    expect((order['items'] as List).single['quantity'], 2);
    expect((await db.doc('stock/router').get())['balance'], 8);
    await letNoticesClose(tester);
  });

  testWidgets('saves the note and shows both numbers', (tester) async {
    final db = await openFakeStore();
    await openPage(
      tester,
      const NewSalePage(
        customer: Customer(
          id: 'nimal',
          name: 'Nimal',
          phone: '0771234567',
          phone2: '0711234567',
        ),
      ),
    );
    expect(find.text('Nimal · 0771234567 · 0711234567'), findsOneWidget);

    await tester.tap(find.text('Router'));
    await tester.pump();
    await tester.tap(find.text('Add note'));
    await wait(tester);
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      'Gift wrap',
    );
    await tester.tap(find.text('Save note'));
    await wait(tester);
    expect(find.text('Gift wrap'), findsOneWidget);

    await tester.tap(saveButton);
    await wait(tester);
    final order = (await db.collection('sales_new').get()).docs.single.data();
    expect(order['note'], 'Gift wrap');
    expect(order['customerPhone2'], '0711234567');
    await letNoticesClose(tester);
  });

  testWidgets('a sale that fails keeps its items to try again', (tester) async {
    final db = await openFakeStore();
    await openPage(tester, const NewSalePage(customer: customer));
    await tester.tap(find.text('Router'));
    await tester.pump();

    await db.doc('stock/router').delete();
    await tester.tap(saveButton);
    await wait(tester);
    expect(find.text('Sale not saved'), findsOneWidget);
    expect(find.text('9000.00'), findsOneWidget);
    expect((await db.collection('sales_new').get()).docs, isEmpty);

    await db.doc('stock/router').set({'item_name': 'Router', 'balance': 1});
    await tester.tap(saveButton);
    await wait(tester);
    expect(find.text('First page'), findsOneWidget);
    expect((await db.collection('sales_new').get()).docs, hasLength(1));
    expect((await db.doc('stock/router').get())['balance'], 0);
    await letNoticesClose(tester);
  });

  testWidgets('an empty sale is not saved', (tester) async {
    final db = await openFakeStore();
    await openPage(tester, const NewSalePage(customer: customer));
    await tester.tap(saveButton);
    await wait(tester);

    expect(find.text('Add an item first'), findsOneWidget);
    expect((await db.collection('sales_new').get()).docs, isEmpty);
    await letNoticesClose(tester);
  });
}
