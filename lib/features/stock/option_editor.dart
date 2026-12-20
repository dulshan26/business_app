import 'package:flutter/material.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/stock/item_model.dart';

/// The text fields of one option, such as Size, and its variants.
class OptionFields {
  final TextEditingController name;
  final List<VariantFields> variants;

  OptionFields({String name = '', List<VariantFields>? variants})
    : name = TextEditingController(text: name),
      variants = variants ?? [];

  factory OptionFields.from(
    StockOptionModel option, {
    required double itemPrice,
  }) => OptionFields(
    name: option.name,
    variants: [
      for (final variant in option.variants)
        VariantFields(
          name: variant.name,
          price: '${variant.price ?? itemPrice}',
          stock: '${variant.stock}',
        ),
    ],
  );

  void dispose() {
    name.dispose();
    for (final variant in variants) {
      variant.dispose();
    }
  }
}

/// The text fields of one variant, such as Small.
class VariantFields {
  final TextEditingController name;
  final TextEditingController price;
  final TextEditingController stock;

  VariantFields({String name = '', String price = '0', String stock = '0'})
    : name = TextEditingController(text: name),
      price = TextEditingController(text: price),
      stock = TextEditingController(text: stock);

  void dispose() {
    name.dispose();
    price.dispose();
    stock.dispose();
  }
}

/// The options as typed. Throws a [FormatException] that says what is missing.
List<StockOptionModel> readOptions(List<OptionFields> fields) {
  void check(bool isGood, String problem) {
    if (!isGood) throw FormatException(problem);
  }

  final optionNames = <String>{};
  return [for (final option in fields) _readOption(option, optionNames, check)];
}

StockOptionModel _readOption(
  OptionFields option,
  Set<String> optionNames,
  void Function(bool isGood, String problem) check,
) {
  final name = option.name.text.trim();
  check(name.isNotEmpty, 'Every option needs a name.');
  check(option.variants.isNotEmpty, 'Add a variant to "$name".');
  check(optionNames.add(name.toLowerCase()), 'Two options are named "$name".');

  final variantNames = <String>{};
  final variants = <ProductOptionVariantModel>[];
  for (final fields in option.variants) {
    final variant = fields.name.text.trim();
    final price = double.tryParse(fields.price.text.trim());
    final stock = int.tryParse(fields.stock.text.trim());
    check(variant.isNotEmpty, 'Every variant of "$name" needs a name.');
    check(
      variantNames.add(variant.toLowerCase()),
      'Two variants of "$name" are named "$variant".',
    );
    check(price != null && price >= 0, 'Enter a price for "$variant".');
    check(stock != null, 'Enter the stock of "$variant".');
    variants.add(
      ProductOptionVariantModel(name: variant, price: price, stock: stock!),
    );
  }
  return StockOptionModel(name: name, variants: variants);
}

/// Edits the options of an item and the price and stock of each variant.
class OptionEditor extends StatelessWidget {
  final List<OptionFields> options;

  /// The item's own price, used for a new variant.
  final String Function() defaultPrice;
  final VoidCallback onChanged;

  const OptionEditor({
    super.key,
    required this.options,
    required this.defaultPrice,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Options and variants',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    options.add(OptionFields());
                    onChanged();
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add option'),
                ),
              ],
            ),
            const Text(
              'For items sold in sizes or colours. Each variant has its own '
              'stock.',
              style: TextStyle(color: AppColors.body, fontSize: 13),
            ),
            for (final option in options) _option(option),
          ],
        ),
      ),
    );
  }

  Widget _option(OptionFields option) {
    return Padding(
      key: ObjectKey(option),
      padding: const EdgeInsets.only(top: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: option.name,
                  decoration: const InputDecoration(
                    labelText: 'Option',
                    hintText: 'Size',
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Remove option',
                icon: const Icon(Icons.delete_outline, color: AppColors.red),
                onPressed: () {
                  options.remove(option);
                  onChanged();
                  _disposeLater(option.dispose);
                },
              ),
            ],
          ),
          for (final variant in option.variants) _variant(option, variant),
          TextButton.icon(
            onPressed: () {
              option.variants.add(VariantFields(price: defaultPrice()));
              onChanged();
            },
            icon: const Icon(Icons.add_rounded),
            label: const Text('Add variant'),
          ),
        ],
      ),
    );
  }

  Widget _variant(OptionFields option, VariantFields variant) {
    return Padding(
      key: ObjectKey(variant),
      padding: const EdgeInsets.only(top: 10, left: 14),
      child: Row(
        children: [
          Expanded(flex: 3, child: _field(variant.name, 'Variant')),
          const SizedBox(width: 8),
          Expanded(flex: 2, child: _field(variant.price, 'Price', true)),
          const SizedBox(width: 8),
          Expanded(flex: 2, child: _field(variant.stock, 'Stock', true)),
          IconButton(
            tooltip: 'Remove variant',
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: () {
              option.variants.remove(variant);
              onChanged();
              _disposeLater(variant.dispose);
            },
          ),
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, [
    bool isNumber = false,
  ]) {
    return TextField(
      controller: controller,
      keyboardType: isNumber
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      decoration: InputDecoration(labelText: label),
    );
  }

  /// The removed fields are still on screen until the next frame.
  static void _disposeLater(VoidCallback dispose) =>
      WidgetsBinding.instance.addPostFrameCallback((_) => dispose());
}
