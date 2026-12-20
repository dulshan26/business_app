import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:own/core/money.dart';
import 'package:own/core/confirm.dart';
import 'package:own/core/notice.dart';
import 'package:own/core/parse.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/courier/courier_controller.dart';
import 'package:own/features/courier/destination_dialog.dart';
import 'package:own/features/orders/invoice_page.dart';
import 'package:own/features/orders/item_selection.dart';
import 'package:own/features/orders/order_edit_page.dart';
import 'package:own/features/orders/order_status_dialog.dart';
import 'package:own/features/orders/orders_controller.dart';
import 'package:own/features/orders/sales_order.dart';

/// One order in the list, with everything staff can do to it.
class OrderCard extends StatelessWidget {
  final SalesOrder order;

  const OrderCard({super.key, required this.order});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      clipBehavior: Clip.antiAlias,
      child: Container(
        decoration: BoxDecoration(
          border: Border(left: BorderSide(color: order.status.color, width: 5)),
        ),
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _CustomerDetails(order: order)),
                const SizedBox(width: 10),
                _StatusAndTotal(order: order),
              ],
            ),
            const SizedBox(height: 12),
            _CourierBox(order: order),
            const SizedBox(height: 12),
            for (final item in order.items) _ItemLine(item: item),
            const Divider(height: 18, color: AppColors.line),
            _Actions(order: order),
          ],
        ),
      ),
    );
  }
}

class _CustomerDetails extends StatelessWidget {
  final SalesOrder order;

  const _CustomerDetails({required this.order});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _CopyText(
          order.customerName ?? 'Unknown',
          what: 'Name',
          style: const TextStyle(
            color: AppColors.navy,
            fontWeight: FontWeight.w700,
            fontSize: 16,
          ),
        ),
        _CopyText(order.customerAddress ?? 'No address', what: 'Address'),
        _CopyText(order.customerPhone, what: 'Phone number'),
      ],
    );
  }
}

/// Text that is copied when tapped.
class _CopyText extends StatelessWidget {
  final String text;
  final String what;
  final TextStyle style;

  const _CopyText(
    this.text, {
    required this.what,
    this.style = const TextStyle(color: AppColors.body, fontSize: 13),
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(6),
      onTap: () {
        Clipboard.setData(ClipboardData(text: text));
        showNotice('$what copied', message: text);
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Text(
          text,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    );
  }
}

class _StatusAndTotal extends StatelessWidget {
  final SalesOrder order;

  const _StatusAndTotal({required this.order});

  @override
  Widget build(BuildContext context) {
    final color = order.status.color;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Material(
          color: color.withValues(alpha: 0.1),
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => showOrderStatusDialog(context, order),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    order.status.label,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Icon(Icons.edit, size: 12, color: color),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          money(order.totalAmount),
          style: const TextStyle(
            color: AppColors.navy,
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (order.paymentStatus != null) _payment(),
      ],
    );
  }

  Widget _payment() {
    final (text, color) = switch (order.paymentStatus) {
      'Paid' => ('Paid by card', AppColors.green),
      'Chargeback' => ('Card payment reversed', AppColors.red),
      _ => ('Cash on delivery', AppColors.body),
    };
    return Text(
      text,
      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
    );
  }
}

class _CourierBox extends StatelessWidget {
  final SalesOrder order;

  const _CourierBox({required this.order});

  @override
  Widget build(BuildContext context) {
    final waybill = order.trackingNumber;
    final updatedAt = order.courierUpdatedAt;
    const small = TextStyle(color: AppColors.body, fontSize: 12);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF4FB),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: waybill == null
                    ? const Text('No tracking number', style: small)
                    : _CopyText(waybill, what: 'Tracking number', style: small),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  order.courierStatus ?? 'Pending',
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.navy,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (updatedAt != null)
            Text(
              'Updated ${DateFormat('d MMM, h:mm a').format(updatedAt)}',
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
        ],
      ),
    );
  }
}

class _ItemLine extends StatelessWidget {
  final Map<String, dynamic> item;

  const _ItemLine({required this.item});

  @override
  Widget build(BuildContext context) {
    final selection = itemSelectionLabel(item);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text.rich(
        TextSpan(
          text:
              '${item['name'] ?? 'Unknown item'} × ${asInt(item['quantity'])}',
          children: [
            if (selection.isNotEmpty)
              TextSpan(
                text: '\n$selection',
                style: const TextStyle(color: AppColors.muted, fontSize: 12),
              ),
          ],
        ),
        style: const TextStyle(color: AppColors.navy, fontSize: 13),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  final SalesOrder order;

  const _Actions({required this.order});

  Future<void> _createCourier(BuildContext context) async {
    final destination = await showDestinationDialog(
      context,
      city: order.destinationCity,
    );
    if (destination == null) return;
    await Get.find<CourierController>().book(
      order,
      city: destination.city,
      state: destination.state,
    );
  }

  Future<void> _delete(BuildContext context) async {
    final sure = await confirm(
      context,
      title: 'Delete this order?',
      message:
          'The order of ${order.title} is removed and its items go back '
          'in stock.',
      action: 'Delete',
    );
    if (sure) await Get.find<OrdersController>().delete(order);
  }

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerRight,
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 2,
        children: [
          if (order.trackingNumber == null)
            TextButton(
              onPressed: () => _createCourier(context),
              child: const Text('Create courier'),
            )
          else
            IconButton(
              tooltip: 'Update courier status',
              icon: const Icon(Icons.refresh_rounded, color: AppColors.blue),
              onPressed: () => Get.find<CourierController>().sync(order),
            ),
          IconButton(
            tooltip: 'Invoice',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            color: AppColors.navy,
            onPressed: () => InvoicePage.open(order),
          ),
          TextButton(
            onPressed: () => OrderEditPage.open(order),
            child: const Text('Edit'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.red),
            onPressed: () => _delete(context),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }
}
