import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/core/confirm.dart';
import 'package:own/core/live_controller.dart';
import 'package:own/core/money.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/banner/banner_page.dart';
import 'package:own/features/customers/customers_page.dart';
import 'package:own/features/dashboard/dashboard_cards.dart';
import 'package:own/features/dashboard/recent_orders.dart';
import 'package:own/features/dashboard/sales_summary.dart';
import 'package:own/features/dashboard/sales_summary_page.dart';
import 'package:own/features/orders/orders_controller.dart';
import 'package:own/features/orders/orders_page.dart';
import 'package:own/features/sales/start_sale_dialog.dart';
import 'package:own/features/stock/stock_controller.dart';
import 'package:own/features/stock/stock_page.dart';
import 'package:own/features/visitors/visitors_controller.dart';
import 'package:own/features/visitors/visitors_page.dart';

/// The first page after signing in.
class DashboardPage extends StatelessWidget {
  const DashboardPage({super.key});

  Future<void> _signOut(BuildContext context) async {
    final sure = await confirm(
      context,
      title: 'Sign out?',
      message:
          'You are signed in as '
          '${FirebaseAuth.instance.currentUser?.email ?? 'staff'}.',
      action: 'Sign out',
    );
    if (sure) await FirebaseAuth.instance.signOut();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 20,
        title: const Row(
          children: [
            Icon(Icons.grid_view_rounded, color: AppColors.teal),
            SizedBox(width: 10),
            Text('Techtonic Admin'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Sign out',
            icon: const Icon(Icons.logout_rounded),
            onPressed: () => _signOut(context),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, size) {
          final isWide = size.maxWidth >= 1050;
          final main = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _WelcomeBanner(),
              const _Heading('Business overview'),
              _buildStats(),
              const _Heading('Quick actions'),
              _buildActions(),
            ],
          );
          return SingleChildScrollView(
            padding: EdgeInsets.all(isWide ? 24 : 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1400),
                child: isWide
                    ? Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: main),
                          const SizedBox(width: 24),
                          const SizedBox(width: 360, child: RecentOrders()),
                        ],
                      )
                    : Column(
                        children: [
                          main,
                          const SizedBox(height: 24),
                          const RecentOrders(),
                        ],
                      ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildStats() {
    final orders = Get.find<OrdersController>();
    final stock = Get.find<StockController>();
    final visitors = Get.find<VisitorsController>();
    return CardGrid(
      cards: [
        _LiveStat(
          title: 'Total revenue',
          source: orders,
          value: () => money(SalesSummary.of(orders.value).revenue),
          icon: Icons.account_balance_wallet_outlined,
          color: AppColors.green,
          onTap: SalesSummaryPage.open,
        ),
        _LiveStat(
          title: 'Total orders',
          source: orders,
          value: () => '${orders.value.length}',
          icon: Icons.receipt_long_outlined,
          color: AppColors.blue,
          onTap: OrdersPage.open,
        ),
        _LiveStat(
          title: 'Inventory items',
          source: stock,
          value: () => '${stock.value.length}',
          icon: Icons.inventory_2_outlined,
          color: AppColors.amber,
          onTap: StockPage.open,
        ),
        _LiveStat(
          title: 'Website visitors today',
          source: visitors,
          value: () => '${visitors.today.visitors}',
          icon: Icons.travel_explore_rounded,
          color: AppColors.teal,
          onTap: VisitorsPage.open,
        ),
      ],
    );
  }

  Widget _buildActions() {
    return CardGrid(
      minWidth: 250,
      cards: [
        ActionCard(
          title: 'Sales orders',
          subtitle: 'Review and update orders',
          icon: Icons.receipt_long_outlined,
          color: AppColors.blue,
          onTap: OrdersPage.open,
        ),
        ActionCard(
          title: 'Inventory',
          subtitle: 'Products, variants, and stock',
          icon: Icons.inventory_2_outlined,
          color: AppColors.green,
          onTap: StockPage.open,
        ),
        ActionCard(
          title: 'Customers',
          subtitle: 'Customer records and details',
          icon: Icons.people_alt_outlined,
          color: const Color(0xFF9A5A9F),
          onTap: CustomersPage.open,
        ),
        ActionCard(
          title: 'Website visitors',
          subtitle: 'How many came, and from where',
          icon: Icons.travel_explore_rounded,
          color: AppColors.teal,
          onTap: VisitorsPage.open,
        ),
        ActionCard(
          title: 'Store banner',
          subtitle: 'The top of the online shop',
          icon: Icons.wallpaper_outlined,
          color: AppColors.amber,
          onTap: BannerPage.open,
        ),
        ActionCard(
          title: 'Sales summary',
          subtitle: 'Revenue and order totals',
          icon: Icons.insights_outlined,
          color: const Color(0xFF376A96),
          onTap: SalesSummaryPage.open,
        ),
      ],
    );
  }
}

/// A [StatCard] that follows live data.
class _LiveStat extends StatelessWidget {
  final String title;
  final LiveController<Object?> source;
  final String Function() value;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _LiveStat({
    required this.title,
    required this.source,
    required this.value,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Obx(
      () => StatCard(
        title: title,
        value: source.isLoading ? '…' : value(),
        icon: icon,
        color: color,
        onTap: onTap,
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;

  const _Heading(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 26, bottom: 12),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.navy,
          fontSize: 19,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.navy, AppColors.navyDark],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            right: -8,
            top: -12,
            child: Icon(
              Icons.memory_rounded,
              size: 125,
              color: Colors.white.withValues(alpha: 0.06),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Welcome back',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Manage sales, inventory, and customers from one place.',
                style: TextStyle(color: Color(0xFFC7D3E5), height: 1.5),
              ),
              const SizedBox(height: 18),
              FilledButton.icon(
                onPressed: () => showStartSaleDialog(context),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.teal,
                  foregroundColor: AppColors.navyDark,
                ),
                icon: const Icon(Icons.add_shopping_cart_rounded, size: 19),
                label: const Text('Create a sale'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
