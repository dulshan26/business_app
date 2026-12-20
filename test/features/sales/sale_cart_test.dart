import 'package:flutter_test/flutter_test.dart';
import 'package:own/features/sales/sale_cart.dart';
import 'package:own/features/stock/item_model.dart';

void main() {
  final shirt = ItemModel.fromMap({
    'item_name': 'Shirt',
    'price': 100,
    'options': [
      {
        'name': 'Size',
        'variants': [
          {'name': 'Small', 'stock': 3},
          {'name': 'Large', 'price': 150, 'stock': 4},
        ],
      },
    ],
  }, id: 'shirt');
  final router = ItemModel.fromMap({
    'item_name': 'Router',
    'price': 9000,
    'balance': 2,
  }, id: 'router');

  SaleLine size(int index) => SaleLine.of(
    shirt,
    option: shirt.options.single,
    variant: shirt.options.single.variants[index],
  );

  test('the same item counts up, another variant gets its own line', () {
    final cart = SaleCart()
      ..add(size(0))
      ..add(size(1))
      ..add(size(1))
      ..add(SaleLine.of(router));

    expect(cart.lines.map((line) => line.quantity), [1, 2, 1]);
    expect(cart.total, 100 + 2 * 150 + 9000);
  });

  test('taking the last one away drops the line', () {
    final cart = SaleCart()..add(SaleLine.of(router));
    cart.removeOne(cart.lines.single);

    expect(cart.isEmpty, isTrue);
    expect(cart.total, 0);
  });

  test('stores the fields the order, stock and sheet code read', () {
    final cart = SaleCart()..add(size(1));

    expect(cart.toItems(), [
      {
        'id': 'shirt',
        'name': 'Shirt',
        'quantity': 1,
        'price': 150.0,
        'optionName': 'Size',
        'variantName': 'Large',
      },
    ]);
  });
}
