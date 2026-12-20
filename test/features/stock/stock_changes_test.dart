import 'package:flutter_test/flutter_test.dart';
import 'package:own/features/stock/stock_changes.dart';

void main() {
  Map<String, dynamic> plug(int quantity) => {
    'id': 'plug',
    'name': 'Plug',
    'quantity': quantity,
  };
  Map<String, dynamic> gang(int quantity) => {
    'id': 'switch',
    'name': 'Switch',
    'quantity': quantity,
    'optionName': 'White',
    'variantName': '1 Gang',
  };
  Map<String, dynamic> switchStock() => {
    'balance': 5,
    'options': [
      {
        'name': 'White',
        'variants': [
          {'name': '1 Gang', 'price': 2900, 'stock': 3},
          {'name': '2 Gang', 'price': 3100, 'stock': 2},
        ],
      },
    ],
  };

  test('unchanged items move no stock', () {
    expect(stockChanges([plug(2), gang(1)], [plug(2), gang(1)]), isEmpty);
    final noId = {'name': 'Old item', 'quantity': 1};
    expect(stockChanges([noId], [noId]), isEmpty);
  });

  test('an edit moves only the difference', () {
    expect(stockChanges([plug(2)], [plug(5)]).single.quantity, -3);
    expect(stockChanges([plug(5)], [plug(2)]).single.quantity, 3);
    expect(
      stockChanges([plug(2), gang(1)], [plug(2)]).single.productId,
      'switch',
    );
    expect(stockChanges([plug(2), gang(4)], []).map((c) => c.quantity), [2, 4]);
  });

  test('a changed item without a product ID is rejected', () {
    expect(
      () => stockChanges([
        {'name': 'Old item', 'quantity': 1},
      ], []),
      throwsStateError,
    );
  });

  test('plain products change the balance only', () {
    final stock = ProductStock({'balance': 10}, 'plug');
    final log = stock.apply(stockChanges([plug(2)], [plug(5)]).single);
    expect(stock.update, {'balance': 7});
    expect(log['type'], 'out');
    expect(log['quantity'], 3);
    expect(log['balance_after'], 7);
  });

  test('variants change their own stock and the total', () {
    final stock = ProductStock(switchStock(), 'switch');
    final log = stock.apply(stockChanges([gang(1)], [gang(3)]).single);
    expect(log['variant_balance_after'], 1);
    expect(stock.update['balance'], 3);
    final variants =
        (stock.update['options'] as List).first['variants'] as List;
    expect(variants.map((v) => v['stock']), [1, 2]);
    expect(variants.first['price'], 2900);
  });

  test('a missing variant is rejected', () {
    final stock = ProductStock({'balance': 5, 'options': []}, 'switch');
    expect(
      () => stock.apply(stockChanges([gang(1)], []).single),
      throwsStateError,
    );
  });
}
