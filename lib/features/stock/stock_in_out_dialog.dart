import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:own/core/busy.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/stock/item_model.dart';
import 'package:own/features/stock/stock_changes.dart';
import 'package:own/features/stock/stock_controller.dart';

/// Adds stock to [item], or takes some out when [isIn] is false.
Future<void> showStockInOutDialog(
  BuildContext context, {
  required ItemModel item,
  required bool isIn,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (_) => _StockInOutDialog(item: item, isIn: isIn),
);

class _StockInOutDialog extends StatefulWidget {
  final ItemModel item;
  final bool isIn;

  const _StockInOutDialog({required this.item, required this.isIn});

  @override
  State<_StockInOutDialog> createState() => _StockInOutDialogState();
}

class _StockInOutDialogState extends State<_StockInOutDialog> with BusyState {
  final _service = Get.find<StockController>().service;

  /// Made once, so pressing Save again can never move the stock twice.
  late final String _moveId = _service.newId();
  final _form = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  final _note = TextEditingController();
  late final _options = [
    for (final option in widget.item.options)
      if (option.variants.isNotEmpty) option,
  ];
  late StockOptionModel? _option = _options.length == 1 ? _options.first : null;
  ProductOptionVariantModel? _variant;

  @override
  void dispose() {
    _quantity.dispose();
    _note.dispose();
    super.dispose();
  }

  int get _available => _variant?.stock ?? widget.item.stock;

  String? _checkQuantity(String? text) {
    final quantity = int.tryParse(text?.trim() ?? '') ?? 0;
    if (quantity <= 0) return 'Enter a number above 0';
    if (!widget.isIn && quantity > _available) return 'Only $_available left';
    return null;
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    final quantity = int.parse(_quantity.text.trim());
    final item = widget.item;
    final saved = await runBusy(
      () => _service.moveStock(
        _moveId,
        StockChange(
          productId: item.id,
          itemName: item.name,
          optionName: _option?.name,
          variantName: _variant?.name,
          quantity: widget.isIn ? quantity : -quantity,
        ),
        note: _note.text.trim(),
      ),
      done: widget.isIn
          ? '$quantity added to ${item.name}'
          : '$quantity taken out of ${item.name}',
      failed: 'Stock not changed',
    );
    if (saved && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    const gap = SizedBox(height: 14);
    return PopScope(
      canPop: !isBusy,
      child: AlertDialog(
        title: Text('${widget.isIn ? 'Stock in' : 'Stock out'} · ${item.name}'),
        content: SizedBox(
          width: 380,
          child: Form(
            key: _form,
            // A message goes away as soon as its field is right.
            autovalidateMode: AutovalidateMode.onUserInteractionIfError,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 6),
                  if (_options.isNotEmpty) ...[
                    DropdownButtonFormField<StockOptionModel>(
                      initialValue: _option,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Option'),
                      items: [
                        for (final option in _options)
                          DropdownMenuItem(
                            value: option,
                            child: Text(option.name),
                          ),
                      ],
                      validator: (option) =>
                          option == null ? 'Choose an option' : null,
                      onChanged: (option) => setState(() {
                        _option = option;
                        _variant = null;
                      }),
                    ),
                    gap,
                    DropdownButtonFormField<ProductOptionVariantModel>(
                      // A new key per option clears the previous variant.
                      key: ValueKey(_option?.name),
                      initialValue: _variant,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Variant'),
                      items: [
                        for (final variant in _option?.variants ?? const [])
                          DropdownMenuItem(
                            value: variant,
                            child: Text(
                              '${variant.name} · ${variant.stock} in stock',
                            ),
                          ),
                      ],
                      validator: (variant) =>
                          variant == null ? 'Choose a variant' : null,
                      onChanged: (variant) =>
                          setState(() => _variant = variant),
                    ),
                    gap,
                  ] else ...[
                    Text(
                      '${item.stock} in stock now',
                      style: const TextStyle(color: AppColors.body),
                    ),
                    gap,
                  ],
                  TextFormField(
                    controller: _quantity,
                    autofocus: _options.isEmpty,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Quantity'),
                    validator: _checkQuantity,
                  ),
                  gap,
                  TextFormField(
                    controller: _note,
                    decoration: const InputDecoration(
                      labelText: 'Note (optional)',
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: isBusy ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          BusyButton(
            label: 'Save',
            color: widget.isIn ? AppColors.green : AppColors.red,
            isBusy: isBusy,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
