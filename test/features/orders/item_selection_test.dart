import 'package:flutter_test/flutter_test.dart';
import 'package:own/features/orders/item_selection.dart';

void main() {
  test('reads option and variant saved by the admin sales page', () {
    expect(
      itemSelectionLabel({'optionName': 'Gold', 'variantName': '2 Gang'}),
      'Option: Gold · Variant: 2 Gang',
    );
  });

  test('reads snake_case names', () {
    expect(
      itemSelectionLabel({'option_name': 'White', 'variant_name': '1 Gang'}),
      'Option: White · Variant: 1 Gang',
    );
  });

  test('reads attributes from an online order', () {
    expect(
      itemSelectionLabel({
        'selectedAttributes': {'Gold': '2 Gang'},
      }),
      'Gold: 2 Gang',
    );
  });

  test('is empty when nothing was selected', () {
    expect(itemSelectionLabel({'name': 'Router'}), '');
    expect(itemSelectionLabel({'selectedAttributes': <String, String>{}}), '');
  });
}
