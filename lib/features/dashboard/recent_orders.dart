import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/core/live_view.dart';
import 'package:own/core/loading.dart';
import 'package:own/core/money.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/orders/order_status.dart';
import 'package:own/features/orders/orders_controller.dart';
import 'package:own/features/orders/orders_page.dart';
import 'package:own/features/orders/sales_order.dart';

/// The newest orders that still need work.
class RecentOrders extends StatelessWidget {
  const RecentOrders({super.key});

  static const _open = {OrderStatus.pending, OrderStatus.sent};

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(18, 14, 12, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Recent orders',
                    style: TextStyle(
                      color: AppColors.navy,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                TextButton(onPressed: OrdersPage.open, child: Text('View all')),
              ],
            ),
          ),
          LiveView(
            controller: Get.find<OrdersController>(),
            loading: const SizedBox(height: 180, child: Loading()),
            builder: (orders) {
              final recent = orders
                  .where((order) => _open.contains(order.status))
                  .take(5);
              if (recent.isEmpty) {
                return const EmptyMessage(
                  icon: Icons.receipt_long_outlined,
                  message: 'No pending or sent orders',
                );
              }
              return Column(
                children: [for (final order in recent) _OrderTile(order)],
              );
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  final SalesOrder order;

  const _OrderTile(this.order);

  @override
  Widget build(BuildContext context) {
    final items = order.items.length;
    return ListTile(
      onTap: OrdersPage.open,
      leading: CircleAvatar(
        backgroundColor: order.status.color.withValues(alpha: 0.1),
        foregroundColor: order.status.color,
        child: Icon(order.status.icon, size: 19),
      ),
      title: Text(
        order.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: AppColors.navy,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
      subtitle: Text(
        '${order.status.label} · $items ${items == 1 ? 'item' : 'items'}\n'
        'Courier: ${order.courierStatus ?? 'Pending'}',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: AppColors.body, fontSize: 12),
      ),
      trailing: Text(
        money(order.totalAmount),
        style: const TextStyle(
          color: AppColors.green,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
