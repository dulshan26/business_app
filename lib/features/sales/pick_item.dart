import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/core/money.dart';
import 'package:own/core/live_view.dart';
import 'package:own/core/loading.dart';
import 'package:own/core/search_field.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/sales/sale_cart.dart';
import 'package:own/features/stock/item_model.dart';
import 'package:own/features/stock/stock_controller.dart';

/// The live stock list with a search box. Tapping an item calls [onPicked],
/// after asking for the variant when the item has any.
class StockPicker extends StatefulWidget {
  final ValueChanged<SaleLine> onPicked;

  const StockPicker({super.key, required this.onPicked});

  @override
  State<StockPicker> createState() => _StockPickerState();
}

class _StockPickerState extends State<StockPicker> {
  final _stock = Get.find<StockController>();
  String _query = '';

  Future<void> _pick(ItemModel item) async {
    final line = item.hasVariants
        ? await showDialog<SaleLine>(
            context: context,
            builder: (_) => _VariantDialog(item: item),
          )
        : SaleLine.of(item);
    if (line != null && mounted) widget.onPicked(line);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SearchField(
          hint: 'Search stock items',
          onChanged: (text) => setState(() => _query = text),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: LiveView(
            controller: _stock,
            builder: (_) {
              final items = _stock.search(_query);
              if (items.isEmpty) {
                return const EmptyMessage(
                  icon: Icons.inventory_2_outlined,
                  message: 'No matching items',
                );
              }
              return ListView.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 6),
                itemBuilder: (context, index) {
                  final item = ItemModel.fromMap(items[index]);
                  return _StockTile(item: item, onTap: () => _pick(item));
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

class _StockTile extends StatelessWidget {
  final ItemModel item;
  final VoidCallback onTap;

  const _StockTile({required this.item, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        onTap: onTap,
        dense: true,
        title: Text(
          item.name,
          style: const TextStyle(
            color: AppColors.navy,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          [
            money(item.price),
            item.stock > 0 ? '${item.stock} in stock' : 'Out of stock',
            if (item.hasVariants) '${item.variants.length} variants',
          ].join(' · '),
          style: TextStyle(
            color: item.stock > 0 ? AppColors.body : AppColors.red,
          ),
        ),
        trailing: const Icon(Icons.add_circle, color: AppColors.green),
      ),
    );
  }
}

/// Asks which variant of [item] was sold.
class _VariantDialog extends StatefulWidget {
  final ItemModel item;

  const _VariantDialog({required this.item});

  @override
  State<_VariantDialog> createState() => _VariantDialogState();
}

class _VariantDialogState extends State<_VariantDialog> {
  late final _options = [
    for (final option in widget.item.options)
      if (option.variants.isNotEmpty) option,
  ];
  late StockOptionModel? _option = _options.length == 1 ? _options.first : null;
  ProductOptionVariantModel? _variant;

  @override
  Widget build(BuildContext context) {
    final variant = _variant;
    return AlertDialog(
      title: Text(widget.item.name),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 6),
            DropdownButtonFormField<StockOptionModel>(
              initialValue: _option,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Option'),
              items: [
                for (final option in _options)
                  DropdownMenuItem(value: option, child: Text(option.name)),
              ],
              onChanged: (option) => setState(() {
                _option = option;
                _variant = null;
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<ProductOptionVariantModel>(
              // A new key per option clears the previous variant.
              key: ValueKey(_option?.name),
              initialValue: variant,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Variant'),
              items: [
                for (final variant in _option?.variants ?? const [])
                  DropdownMenuItem(
                    value: variant,
                    child: Text(_describe(variant)),
                  ),
              ],
              onChanged: (variant) => setState(() => _variant = variant),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: variant == null
              ? null
              : () => Navigator.of(context).pop(
                  SaleLine.of(widget.item, option: _option, variant: variant),
                ),
          child: const Text('Add item'),
        ),
      ],
    );
  }

  String _describe(ProductOptionVariantModel variant) {
    final price = money(variant.price ?? widget.item.price);
    return '${variant.name} · ${variant.stock} in stock · $price';
  }
}

/// Opens the stock list in a dialog. Returns the picked item, or null.
Future<SaleLine?> showStockPicker(BuildContext context) => showDialog<SaleLine>(
  context: context,
  builder: (context) => Dialog(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520, maxHeight: 620),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: StockPicker(onPicked: (line) => Navigator.of(context).pop(line)),
      ),
    ),
  ),
);
