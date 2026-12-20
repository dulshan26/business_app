import 'package:flutter_test/flutter_test.dart';
import 'package:own/features/stock/item_model.dart';

void main() {
  test('treats default-only products as non-selectable', () {
    final item = ItemModel.fromMap({
      'item_name': 'Door Sensor',
      'price': 2500,
      'balance': 20,
    }, id: 'sensor-id');

    expect(item.hasVariants, isFalse);
    expect(item.variants, isEmpty);
    expect(item.totalVariantStock, 20);
  });

  test('saves option variants with their stock nested under options', () {
    final item = ItemModel.fromMap({
      'item_name': 'T-shirt',
      'price': 2500,
      'balance': 7,
      'options': [
        {
          'name': 'Size',
          'variants': [
            {'name': 'Small', 'price': 2800, 'stock': 3},
            {'name': 'Medium', 'price': 3100, 'stock': 4},
          ],
        },
      ],
    });

    expect(item.stockOf('Size', 'Medium'), 4);
    expect(item.stockOf('Size', 'Large'), isNull);
    expect(item.totalVariantStock, 7);
    expect(item.toMap()['options'], [
      {
        'name': 'Size',
        'variants': [
          {'name': 'Small', 'price': 2800.0, 'stock': 3},
          {'name': 'Medium', 'price': 3100.0, 'stock': 4},
        ],
      },
    ]);
    expect(item.toMap().containsKey('variants'), isFalse);
  });

  test('reads legacy option values and converts matching stock', () {
    final item = ItemModel.fromMap({
      'item_name': 'T-shirt',
      'price': 2500,
      'balance': 7,
      'options': [
        {
          'name': 'Size',
          'values': ['Small', 'Medium'],
        },
      ],
      'variants': [
        {
          'attributes': {'Size': 'Small'},
          'price': 2600,
          'stock': 3,
          'isActive': true,
        },
        {
          'attributes': {'Size': 'Medium'},
          'price': 2700,
          'stock': 4,
          'isActive': true,
        },
      ],
    });

    final variants = item.options.single.variants;
    expect(variants.map((variant) => variant.stock), [3, 4]);
    expect(variants.map((variant) => variant.price), [2600, 2700]);
    expect(item.toMap().containsKey('variants'), isFalse);
  });
}
