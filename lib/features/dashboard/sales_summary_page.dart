import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/core/live_view.dart';
import 'package:own/core/money.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/dashboard/dashboard_cards.dart';
import 'package:own/features/dashboard/sales_summary.dart';
import 'package:own/features/orders/orders_controller.dart';

class SalesSummaryPage extends StatelessWidget {
  const SalesSummaryPage({super.key});

  static void open() =>
      Get.to(() => const SalesSummaryPage(), routeName: '/summary');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sales summary')),
      body: LiveView(
        controller: Get.find<OrdersController>(),
        builder: (orders) {
          final summary = SalesSummary.of(orders);
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CardGrid(
                      cards: [
                        StatCard(
                          title: 'Total revenue',
                          value: money(summary.revenue),
                          icon: Icons.account_balance_wallet_outlined,
                          color: AppColors.green,
                        ),
                        StatCard(
                          title: 'Total orders',
                          value: '${summary.orders}',
                          icon: Icons.receipt_long_outlined,
                          color: AppColors.blue,
                        ),
                        StatCard(
                          title: 'Average per order',
                          value: money(summary.average),
                          icon: Icons.insights_outlined,
                          color: AppColors.amber,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Counts every order, including returned ones.',
                      style: TextStyle(color: AppColors.muted, fontSize: 13),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
