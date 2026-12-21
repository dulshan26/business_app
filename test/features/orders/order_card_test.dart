import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:own/features/orders/order_card.dart';
import 'package:own/features/orders/sales_order.dart';

import '../../fake_store.dart';

void main() {
  Future<SalesOrder> addOrder(
    FirebaseFirestore db, [
    Map<String, dynamic> more = const {},
  ]) async {
    await db.doc('sales_new/order-1').set({
      'customerName': 'Nimal',
      'customerPhone': '0771234567',
      'totalAmount': 9000,
      'createdAt': DateTime(2026, 12, 21),
      'status': 'Sent',
      'courierStatus': 'PICKED UP',
      'items': [
        {'id': 'router', 'name': 'Router', 'quantity': 1, 'price': 9000},
      ],
      ...more,
    });
    return SalesOrder.fromSnapshot(await db.doc('sales_new/order-1').get());
  }

  Future<void> showCard(WidgetTester tester, SalesOrder order) => openPage(
    tester,
    Scaffold(
      body: ListView(children: [OrderCard(order: order)]),
    ),
  );

  Finder noteField() => find.descendant(
    of: find.byType(AlertDialog),
    matching: find.byType(TextField),
  );

  testWidgets('shows both phone numbers, but the same one only once', (
    tester,
  ) async {
    final db = await openFakeStore();
    await showCard(
      tester,
      await addOrder(db, {'custonerPhone2': '0711234567'}),
    );
    expect(find.text('0771234567'), findsOneWidget);
    expect(find.text('0711234567'), findsOneWidget);

    await showCard(
      tester,
      await addOrder(db, {'customerPhone2': '0771234567'}),
    );
    expect(find.text('0771234567'), findsOneWidget);
  });

  testWidgets('a note is added without touching the rest of the order', (
    tester,
  ) async {
    final db = await openFakeStore();
    await showCard(tester, await addOrder(db));

    await tester.tap(find.text('Add note'));
    await wait(tester);
    await tester.enterText(noteField(), '  Call before delivery ');
    await tester.tap(find.text('Save note'));
    await wait(tester);

    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Note saved'), findsOneWidget);
    final saved = (await db.doc('sales_new/order-1').get()).data()!;
    expect(saved['note'], 'Call before delivery');
    expect(saved['courierStatus'], 'PICKED UP');
    expect(saved['status'], 'Sent');
    await letNoticesClose(tester);
  });

  testWidgets('a note is shown on the order and can be removed', (
    tester,
  ) async {
    final db = await openFakeStore();
    await showCard(
      tester,
      await addOrder(db, {'note': 'Call before delivery'}),
    );
    expect(find.text('Call before delivery'), findsOneWidget);
    expect(find.text('Add note'), findsNothing);

    await tester.tap(find.text('Call before delivery'));
    await wait(tester);
    expect(find.text('Change note'), findsOneWidget);
    await tester.tap(find.text('Remove'));
    await wait(tester);

    expect(find.text('Note removed'), findsOneWidget);
    expect((await db.doc('sales_new/order-1').get())['note'], isNull);
    await letNoticesClose(tester);
  });

  testWidgets('cancelling or saving the same note saves nothing', (
    tester,
  ) async {
    final db = await openFakeStore();
    await showCard(tester, await addOrder(db, {'note': 'Call first'}));

    await tester.tap(find.text('Call first'));
    await wait(tester);
    await tester.enterText(noteField(), 'Something else');
    await tester.tap(find.text('Cancel'));
    await wait(tester);
    await tester.tap(find.text('Call first'));
    await wait(tester);
    await tester.tap(find.text('Save note'));
    await wait(tester);

    expect(find.text('Note saved'), findsNothing);
    final saved = (await db.doc('sales_new/order-1').get()).data()!;
    expect(saved['note'], 'Call first');
    expect(saved.containsKey('updatedAt'), isFalse);
  });
}
