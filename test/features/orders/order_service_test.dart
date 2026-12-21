import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:own/features/orders/order_service.dart';
import 'package:own/features/orders/order_status.dart';
import 'package:own/features/orders/sales_order.dart';

void main() {
  late FakeFirebaseFirestore db;
  late OrderService service;

  setUp(() async {
    db = FakeFirebaseFirestore();
    service = OrderService(firestore: db);
    await db.doc('stock/router').set({'item_name': 'Router', 'balance': 10});
    await db.doc('stock/shirt').set({
      'item_name': 'Shirt',
      'balance': 7,
      'options': [
        {
          'name': 'Size',
          'variants': [
            {'name': 'Small', 'price': 100, 'stock': 3},
            {'name': 'Large', 'price': 150, 'stock': 4},
          ],
        },
      ],
    });
  });

  Future<int> balance(String id) async =>
      (await db.doc('stock/$id').get()).data()!['balance'] as int;

  Future<List<Map<String, dynamic>>> log(String id) async => [
    for (final entry
        in (await db.collection('stock/$id/transactions').get()).docs)
      entry.data(),
  ];

  Map<String, dynamic> router(int quantity) => {
    'id': 'router',
    'name': 'Router',
    'quantity': quantity,
    'price': 9000.0,
    'optionName': null,
    'variantName': null,
  };

  Map<String, dynamic> largeShirt(int quantity) => {
    'id': 'shirt',
    'name': 'Shirt',
    'quantity': quantity,
    'price': 150.0,
    'optionName': 'Size',
    'variantName': 'Large',
  };

  SalesOrder order(List<Map<String, dynamic>> items, {double total = 1}) =>
      SalesOrder(
        id: 'order-1',
        customerPhone: '0771234567',
        customerName: 'Nimal',
        items: items,
        totalAmount: total,
        createdAt: DateTime(2026, 12, 20),
      );

  test('a new order takes its items out of stock and logs it', () async {
    await service.saveNewOrder(order([router(2), largeShirt(1)], total: 500));

    final saved = (await db.doc('sales_new/order-1').get()).data()!;
    expect(saved['status'], 'Pending');
    expect(saved['totalAmount'], 500);
    expect(saved['smsSent'], isFalse);
    expect(await balance('router'), 8);
    expect(await balance('shirt'), 6);
    expect((await log('router')).single, containsPair('quantity', 2));
    expect(
      (await log('shirt')).single,
      allOf(
        containsPair('type', 'out'),
        containsPair('variant_name', 'Large'),
        containsPair('variant_balance_after', 3),
      ),
    );
  });

  test('saving the same order again changes nothing', () async {
    await service.saveNewOrder(order([router(2)]));
    await service.saveNewOrder(order([router(2)]));

    expect((await db.collection('sales_new').get()).docs, hasLength(1));
    expect(await balance('router'), 8);
    expect(await log('router'), hasLength(1));
  });

  test('a cart changed after a lost answer moves only the rest', () async {
    await service.saveNewOrder(order([router(2)], total: 18000));
    await service.saveNewOrder(order([router(3)], total: 27000));

    final saved = (await db.doc('sales_new/order-1').get()).data()!;
    expect(saved['totalAmount'], 27000);
    expect(await balance('router'), 7);
  });

  test('a note changed after a lost answer is saved too', () async {
    await service.saveNewOrder(order([router(1)]));
    final withNote = SalesOrder(
      id: 'order-1',
      customerPhone: '0771234567',
      items: [router(1)],
      totalAmount: 1,
      createdAt: DateTime(2026, 12, 20),
      note: 'Gift wrap',
    );
    await service.saveNewOrder(withNote);

    final saved = (await db.doc('sales_new/order-1').get()).data()!;
    expect(saved['note'], 'Gift wrap');
    expect(await balance('router'), 9);
  });

  test('editing items twice moves the stock once', () async {
    await service.saveNewOrder(order([router(2)]));
    final changes = {
      'items': [router(1), largeShirt(2)],
      'totalAmount': 9300.0,
    };
    await service.updateOrder('order-1', changes);
    await service.updateOrder('order-1', changes);

    expect(await balance('router'), 9);
    expect(await balance('shirt'), 5);
  });

  test('editing a name leaves everything else alone', () async {
    await service.saveNewOrder(order([router(2)]));
    await db.doc('sales_new/order-1').update({'trackingNumber': 'CA123'});
    await service.updateOrder('order-1', {'customerName': 'Kamal'});

    final saved = (await db.doc('sales_new/order-1').get()).data()!;
    expect(saved['customerName'], 'Kamal');
    expect(saved['trackingNumber'], 'CA123');
    expect(await balance('router'), 8);
  });

  test('deleting puts the stock back once, however often it runs', () async {
    await service.saveNewOrder(order([router(2)]));
    await service.deleteOrder('order-1');
    await service.deleteOrder('order-1');

    expect((await db.doc('sales_new/order-1').get()).exists, isFalse);
    expect(await balance('router'), 10);
  });

  test('an order can be deleted after its product is gone', () async {
    await service.saveNewOrder(order([router(2), largeShirt(1)]));
    await db.doc('stock/router').delete();
    await service.deleteOrder('order-1');

    expect((await db.doc('sales_new/order-1').get()).exists, isFalse);
    expect(await balance('shirt'), 7);
  });

  test('a product that is gone cannot be sold', () async {
    await db.doc('stock/router').delete();

    await expectLater(
      service.saveNewOrder(order([router(2)])),
      throwsStateError,
    );
    expect((await db.doc('sales_new/order-1').get()).exists, isFalse);
  });

  test('sentOrders returns only orders on their way', () async {
    await service.saveNewOrder(order([router(1)]));
    expect(await service.sentOrders(), isEmpty);

    await service.updateStatus('order-1', OrderStatus.sent);
    expect((await service.sentOrders()).single.status, OrderStatus.sent);
  });

  test('watchOrders lists the newest first and survives bad data', () async {
    await db.doc('sales_new/old').set({
      'createdAt': DateTime(2025),
      'totalAmount': '1500',
      'items': 'broken',
      'status': 'sent ',
      'destinationCity': 'No City',
    });
    await service.saveNewOrder(order([router(1)]));

    final orders = await service.watchOrders().first;
    expect(orders.map((order) => order.id), ['order-1', 'old']);
    expect(orders.last.totalAmount, 1500);
    expect(orders.last.items, isEmpty);
    expect(orders.last.status, OrderStatus.sent);
    expect(orders.last.destinationCity, isNull);
  });
}
