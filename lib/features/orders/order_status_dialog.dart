import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/features/courier/curfox_api.dart';
import 'package:own/features/orders/order_status.dart';
import 'package:own/features/orders/orders_controller.dart';
import 'package:own/features/orders/sales_order.dart';

/// Lets staff pick the order's next status. It closes at once and the change
/// is saved in the background.
Future<void> showOrderStatusDialog(BuildContext context, SalesOrder order) =>
    showDialog<void>(
      context: context,
      builder: (_) => _OrderStatusDialog(order: order),
    );

class _OrderStatusDialog extends StatefulWidget {
  final SalesOrder order;

  const _OrderStatusDialog({required this.order});

  @override
  State<_OrderStatusDialog> createState() => _OrderStatusDialogState();
}

class _OrderStatusDialogState extends State<_OrderStatusDialog> {
  late OrderStatus _status = widget.order.status;
  CurfoxMerchantStatus? _courierStatus;

  void _save() {
    Navigator.of(context).pop();
    Get.find<OrdersController>().changeStatus(
      widget.order,
      _status,
      courierStatus: _courierStatus,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Change order status'),
      content: SizedBox(
        width: 340,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioGroup<OrderStatus>(
                groupValue: _status,
                onChanged: (status) => setState(() => _status = status!),
                child: Column(
                  children: [
                    for (final status in OrderStatus.values)
                      RadioListTile(
                        value: status,
                        title: Text(status.label),
                        secondary: Icon(status.icon, color: status.color),
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                      ),
                  ],
                ),
              ),
              if (widget.order.trackingNumber != null) ...[
                const SizedBox(height: 14),
                DropdownButtonFormField<CurfoxMerchantStatus?>(
                  initialValue: _courierStatus,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Courier status (Royal Express)',
                  ),
                  items: [
                    const DropdownMenuItem(child: Text("Don't change")),
                    for (final status in CurfoxMerchantStatus.values)
                      DropdownMenuItem(
                        value: status,
                        child: Text(status.label),
                      ),
                  ],
                  onChanged: (status) =>
                      setState(() => _courierStatus = status),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Update status')),
      ],
    );
  }
}
