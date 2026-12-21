import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/core/busy.dart';
import 'package:own/core/money.dart';
import 'package:own/core/loading.dart';
import 'package:own/core/notice.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/customers/customer.dart';
import 'package:own/features/orders/order_note.dart';
import 'package:own/features/orders/orders_controller.dart';
import 'package:own/features/orders/sales_order.dart';
import 'package:own/features/sales/pick_item.dart';
import 'package:own/features/sales/sale_cart.dart';

/// Picks the items of a new sale and saves it.
class NewSalePage extends StatefulWidget {
  final Customer customer;

  const NewSalePage({super.key, required this.customer});

  /// Takes the place of the page it is opened from.
  static void openInstead(Customer customer) =>
      Get.off(() => NewSalePage(customer: customer), routeName: '/sale');

  @override
  State<NewSalePage> createState() => _NewSalePageState();
}

class _NewSalePageState extends State<NewSalePage> with BusyState {
  final _orders = Get.find<OrdersController>().service;

  /// Made once, so pressing Save again can never make a second order.
  late final String _orderId = _orders.newOrderId();
  final _cart = SaleCart();
  final _total = TextEditingController();
  String _note = '';

  @override
  void dispose() {
    _total.dispose();
    super.dispose();
  }

  void _changeCart(VoidCallback change) {
    if (isBusy) return;
    setState(change);
    _total.text = _cart.total.toStringAsFixed(2);
  }

  Future<void> _changeNote() async {
    final note = await askForNote(context, note: _note);
    if (note != null && mounted && !isBusy) setState(() => _note = note);
  }

  Future<void> _save() async {
    final total = double.tryParse(_total.text.trim());
    if (_cart.isEmpty) {
      showNotice('Add an item first', kind: NoticeKind.warning);
      return;
    }
    if (total == null || total < 0) {
      showNotice('Enter the total amount', kind: NoticeKind.warning);
      return;
    }
    final customer = widget.customer;
    final order = SalesOrder(
      id: _orderId,
      customerPhone: customer.phone,
      customerPhone2: customer.phone2,
      customerName: customer.name,
      customerAddress: customer.address,
      items: _cart.toItems(),
      totalAmount: total,
      createdAt: DateTime.now(),
      note: _note.isEmpty ? null : _note,
    );
    final saved = await runBusy(
      () => _orders.saveNewOrder(order),
      done: 'Sale saved and stock updated',
      failed: 'Sale not saved',
    );
    if (saved) Get.until((route) => route.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final customer = widget.customer;
    return PopScope(
      // Stay until the save is done, so a failed sale is never lost.
      canPop: !isBusy,
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('New sale'),
              Text(
                [
                  customer.name,
                  customer.phone,
                  if (customer.phone2.isNotEmpty &&
                      customer.phone2 != customer.phone)
                    customer.phone2,
                ].join(' · '),
                style: const TextStyle(
                  color: AppColors.body,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        body: LayoutBuilder(
          builder: (context, size) {
            final picker = Padding(
              padding: const EdgeInsets.all(14),
              child: StockPicker(
                onPicked: (line) => _changeCart(() => _cart.add(line)),
              ),
            );
            return size.maxWidth >= 820
                ? Row(
                    children: [
                      Expanded(flex: 3, child: picker),
                      Expanded(flex: 2, child: _buildCart()),
                    ],
                  )
                : Column(
                    children: [
                      Expanded(child: picker),
                      Expanded(child: _buildCart()),
                    ],
                  );
          },
        ),
      ),
    );
  }

  /// "Add note", or the note itself to change it.
  Widget _noteButton() {
    final hasNote = _note.isNotEmpty;
    return TextButton.icon(
      onPressed: isBusy ? null : _changeNote,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.amber,
        backgroundColor: hasNote ? const Color(0xFFFFF5DC) : null,
        visualDensity: VisualDensity.compact,
      ),
      icon: Icon(
        hasNote ? Icons.sticky_note_2_outlined : Icons.note_add_outlined,
        size: 18,
      ),
      label: Text(
        hasNote ? _note : 'Add note',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: hasNote ? const TextStyle(color: AppColors.navy) : null,
      ),
    );
  }

  Widget _buildCart() {
    return Material(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Divider(height: 1, color: AppColors.line),
          // The note sits beside the heading, so phones keep room for items.
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 10, 0),
            child: Row(
              children: [
                const Text(
                  'Items in this sale',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: _noteButton(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _cart.isEmpty
                ? const EmptyMessage(
                    icon: Icons.shopping_cart_outlined,
                    message: 'Tap an item to add it',
                  )
                : ListView(
                    children: [
                      for (final line in _cart.lines)
                        _CartLine(
                          line: line,
                          onAdd: () => _changeCart(() => line.quantity++),
                          onRemove: () =>
                              _changeCart(() => _cart.removeOne(line)),
                        ),
                    ],
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: _total,
                  enabled: !isBusy,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    color: AppColors.green,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Total amount',
                    prefixText: 'Rs. ',
                  ),
                ),
                const SizedBox(height: 12),
                BusyButton(
                  label: 'Complete & save sale',
                  isBusy: isBusy,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CartLine extends StatelessWidget {
  final SaleLine line;
  final VoidCallback onAdd;
  final VoidCallback onRemove;

  const _CartLine({
    required this.line,
    required this.onAdd,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final isShort = line.quantity > line.inStock;
    return ListTile(
      dense: true,
      title: Text(
        line.variantName == null
            ? line.name
            : '${line.name} · ${line.variantName}',
        style: const TextStyle(
          color: AppColors.navy,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        isShort ? 'Only ${line.inStock} in stock' : '${money(line.price)} each',
        style: TextStyle(color: isShort ? AppColors.red : AppColors.body),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'One less',
            icon: const Icon(Icons.remove_circle_outline),
            onPressed: onRemove,
          ),
          Text(
            '${line.quantity}',
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
          ),
          IconButton(
            tooltip: 'One more',
            icon: const Icon(Icons.add_circle_outline),
            onPressed: onAdd,
          ),
        ],
      ),
    );
  }
}
