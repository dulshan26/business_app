import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:own/features/stock/item_model.dart';
import 'package:own/features/stock/stock_changes.dart';
import 'package:own/features/stock/stock_service.dart';

void main() {
  late FakeFirebaseFirestore db;
  late StockService service;

  setUp(() {
    db = FakeFirebaseFirestore();
    service = StockService(firestore: db);
  });

  Future<Map<String, dynamic>> item(String id) async =>
      (await db.doc('stock/$id').get()).data()!;

  Future<int> moves(String id) async =>
      (await db.collection('stock/$id/transactions').get()).size;

  StockItemForm form({
    String name = 'Router',
    int balance = 10,
    List<StockOptionModel> options = const [],
  }) => StockItemForm(
    details: {'item_name': name, 'price': 9000.0},
    balance: balance,
    options: options,
  );

  StockChange change(int quantity) =>
      StockChange(productId: 'router', itemName: 'Router', quantity: quantity);

  test('a new item saved twice stays one item with one log entry', () async {
    await service.addItem('router', form());
    await service.addItem('router', form(balance: 12));

    expect((await db.collection('stock').get()).size, 1);
    expect((await item('router'))['balance'], 12);
    expect(await moves('router'), 1);
  });

  test('the same stock move runs once', () async {
    await service.addItem('router', form());
    await service.moveStock('move-1', change(5), note: '');
    await service.moveStock('move-1', change(5), note: '');

    expect((await item('router'))['balance'], 15);
    expect(await moves('router'), 2);
  });

  test('a move that was saved with another quantity is reported', () async {
    await service.addItem('router', form());
    await service.moveStock('move-1', change(5), note: '');

    await expectLater(
      service.moveStock('move-1', change(7), note: ''),
      throwsStateError,
    );
    expect((await item('router'))['balance'], 15);
  });

  test('stock cannot be taken below zero by hand', () async {
    await service.addItem('router', form(balance: 3));

    await expectLater(
      service.moveStock('move-1', change(-4), note: ''),
      throwsStateError,
    );
    expect((await item('router'))['balance'], 3);
  });

  test('editing details keeps stock sold while the form was open', () async {
    await service.addItem('router', form());
    final opened = {...await item('router'), 'id': 'router'};
    await service.moveStock('move-1', change(-4), note: '');

    await service.updateItem('router', form(name: 'Router 5G'), opened: opened);

    expect((await item('router'))['item_name'], 'Router 5G');
    expect((await item('router'))['balance'], 6);
  });

  test('a stock count typed by hand wins', () async {
    await service.addItem('router', form());
    final opened = {...await item('router'), 'id': 'router'};
    await service.moveStock('move-1', change(-4), note: '');

    await service.updateItem('router', form(balance: 20), opened: opened);

    expect((await item('router'))['balance'], 20);
  });

  test('the balance of an item with variants is the sum of theirs', () async {
    await service.addItem(
      'shirt',
      form(
        balance: 99,
        options: [
          StockOptionModel(
            name: 'Size',
            variants: [
              ProductOptionVariantModel(name: 'Small', price: 100, stock: 3),
              ProductOptionVariantModel(name: 'Large', price: 150, stock: 4),
            ],
          ),
        ],
      ),
    );

    expect((await item('shirt'))['balance'], 7);
  });
}
