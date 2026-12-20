import 'package:own/core/parse.dart';
import 'package:own/features/stock/item_model.dart';

/// Stock to move for one product or variant: positive puts stock back,
/// negative takes it out.
class StockChange {
  final String productId;
  final String itemName;
  final String? optionName;
  final String? variantName;
  final int quantity;

  const StockChange({
    required this.productId,
    required this.itemName,
    required this.quantity,
    this.optionName,
    this.variantName,
  });
}

/// The stock moves needed when an order's items change from [before] to
/// [after]. Unchanged lines are ignored.
List<StockChange> stockChanges(
  List<Map<String, dynamic>> before,
  List<Map<String, dynamic>> after,
) {
  final samples = <String, Map<String, dynamic>>{};
  final quantities = <String, int>{};

  void count(List<Map<String, dynamic>> items, int sign) {
    for (final item in items) {
      final key = [
        _productId(item),
        item['option_name'] ?? item['optionName'],
        item['variant_name'] ?? item['variantName'],
        item['selectedAttributes'] ?? item['attributes'],
      ].join('|');
      samples.putIfAbsent(key, () => item);
      quantities[key] =
          (quantities[key] ?? 0) + sign * asInt(item['quantity']).abs();
    }
  }

  count(before, 1);
  count(after, -1);

  return [
    for (final entry in quantities.entries)
      if (entry.value != 0) _change(samples[entry.key]!, entry.value),
  ];
}

StockChange _change(Map<String, dynamic> item, int quantity) {
  final productId = _productId(item);
  if (productId.isEmpty) {
    throw StateError('A sales order item is missing its product ID.');
  }
  final (optionName, variantName) = _readOption(item);
  return StockChange(
    productId: productId,
    itemName: (item['name'] ?? item['item_name'] ?? 'Unknown Item').toString(),
    optionName: optionName,
    variantName: variantName,
    quantity: quantity,
  );
}

/// Applies changes to one product's stock and records what to save.
class ProductStock {
  ProductStock(Map<String, dynamic> data, String productId)
    : _balance = asInt(data['balance'] ?? data['stock']),
      _options = ItemModel.fromMap(
        data,
        id: productId,
      ).options.map((option) => option.toMap()).toList();

  int _balance;
  final List<Map<String, dynamic>> _options;
  bool _optionsChanged = false;

  /// Fields to write on the stock document.
  Map<String, dynamic> get update => {
    'balance': _balance,
    if (_optionsChanged) 'options': _options,
  };

  /// Applies [change] and returns the fields of its stock log entry.
  Map<String, dynamic> apply(StockChange change) {
    var variantBalance = 0;
    if (change.optionName != null) {
      final variant = _options
          .where((option) => option['name']?.toString() == change.optionName)
          .expand((option) => option['variants'] as List)
          .cast<Map<String, dynamic>>()
          .where((variant) => variant['name']?.toString() == change.variantName)
          .firstOrNull;
      if (variant == null) {
        throw StateError(
          '${change.optionName} / ${change.variantName} was not found for '
          '${change.itemName}.',
        );
      }
      variantBalance = asInt(variant['stock']) + change.quantity;
      variant['stock'] = variantBalance;
      _optionsChanged = true;
      _balance = _options
          .expand((option) => option['variants'] as List)
          .fold(
            0,
            (total, variant) => total + asInt((variant as Map)['stock']),
          );
    } else {
      _balance += change.quantity;
    }

    return {
      'quantity': change.quantity.abs(),
      'type': change.quantity > 0 ? 'in' : 'out',
      'item_name': change.itemName,
      'balance_after': _balance,
      'option_name': change.optionName,
      'variant_name': change.variantName,
      'variant_balance_after': variantBalance,
    };
  }
}

String _productId(Map<String, dynamic> item) =>
    (item['id'] ?? item['item_id'] ?? item['productId'] ?? '').toString();

(String?, String?) _readOption(Map<String, dynamic> item) {
  final optionName = item['option_name'] ?? item['optionName'];
  final variantName = item['variant_name'] ?? item['variantName'];
  if (optionName != null || variantName != null) {
    if (optionName == null || variantName == null) {
      throw StateError('The sales item has incomplete variant details.');
    }
    return (optionName.toString(), variantName.toString());
  }

  final attributes = item['selectedAttributes'] ?? item['attributes'];
  if (attributes is! Map || attributes.isEmpty) return (null, null);
  if (attributes.length > 1) {
    throw StateError(
      'Cannot change stock for an order item with multiple selected options.',
    );
  }
  final entry = attributes.entries.first;
  return (entry.key.toString(), entry.value.toString());
}

/// The stock fields to save for an item: its options, and a balance that is
/// the sum of their stock when there are any.
Map<String, dynamic> stockFields(int balance, List<StockOptionModel> options) {
  final variants = options.expand((option) => option.variants);
  return {
    'balance': variants.isEmpty
        ? balance
        : variants.fold<int>(0, (total, variant) => total + variant.stock),
    'options': options.map((option) => option.toMap()).toList(),
  };
}

/// The stock fields to save after editing an item. A count the user changed is
/// saved as typed. A count they left alone keeps its [current] value, because
/// a sale may have lowered it since the form was [opened].
Map<String, dynamic> keepNewestStock({
  required int balance,
  required List<StockOptionModel> options,
  required Map<String, dynamic> opened,
  required Map<String, dynamic> current,
}) {
  final openedItem = ItemModel.fromMap(opened);
  final currentItem = ItemModel.fromMap(current);

  return stockFields(
    balance == openedItem.stock ? currentItem.stock : balance,
    [
      for (final option in options)
        StockOptionModel(
          name: option.name,
          variants: [
            for (final variant in option.variants)
              ProductOptionVariantModel(
                name: variant.name,
                price: variant.price,
                stock:
                    variant.stock ==
                        openedItem.stockOf(option.name, variant.name)
                    ? currentItem.stockOf(option.name, variant.name) ??
                          variant.stock
                    : variant.stock,
              ),
          ],
        ),
    ],
  );
}
