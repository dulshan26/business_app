import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:own/core/money.dart';
import 'package:own/core/live_view.dart';
import 'package:own/core/loading.dart';
import 'package:own/core/search_field.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/courier/courier_controller.dart';
import 'package:own/features/orders/order_card.dart';
import 'package:own/features/orders/order_status.dart';
import 'package:own/features/orders/orders_controller.dart';
import 'package:own/features/orders/sales_order.dart';

/// Every order, in one tab per status and under the day it was made.
class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  static void open() => Get.to(() => const OrdersPage(), routeName: '/orders');

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  /// One tab each. Null is the tab with every order.
  static const List<OrderStatus?> _tabs = [
    OrderStatus.pending,
    OrderStatus.sent,
    OrderStatus.cashCollect,
    OrderStatus.returned,
    null,
    OrderStatus.webSales,
  ];

  final _orders = Get.find<OrdersController>();
  final _courier = Get.find<CourierController>();
  late final Timer _syncTimer;
  String _query = '';

  @override
  void initState() {
    super.initState();
    // Keep courier statuses current while this page is open.
    _courier.syncAll(quiet: true);
    _syncTimer = Timer.periodic(
      const Duration(minutes: 15),
      (_) => _courier.syncAll(quiet: true),
    );
  }

  @override
  void dispose() {
    _syncTimer.cancel();
    super.dispose();
  }

  static List<SalesOrder> _inTab(List<SalesOrder> orders, OrderStatus? tab) =>
      tab == null
      ? orders
      : orders.where((order) => order.status == tab).toList();

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: _tabs.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Sales orders'),
          actions: [
            IconButton(
              tooltip: 'Update all courier statuses',
              icon: const Icon(Icons.sync_rounded),
              onPressed: _courier.syncAll,
            ),
            const SizedBox(width: 8),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(112),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                  child: SearchField(
                    hint: 'Name, phone or tracking number',
                    onChanged: (text) => setState(() => _query = text),
                  ),
                ),
                Obx(() {
                  final found = _orders.search(_query);
                  return TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    dividerColor: Colors.transparent,
                    tabs: [
                      for (final tab in _tabs)
                        _StatusTab(tab, count: _inTab(found, tab).length),
                    ],
                  );
                }),
              ],
            ),
          ),
        ),
        body: LiveView(
          controller: _orders,
          builder: (_) {
            final found = _orders.search(_query);
            final counts = [for (final tab in _tabs) _inTab(found, tab).length];
            return TabBarView(
              children: [
                for (final (index, tab) in _tabs.indexed)
                  _OrderList(
                    status: tab,
                    orders: _inTab(found, tab),
                    isSearch: _query.isNotEmpty,
                    elsewhere: [
                      for (final (other, otherTab) in _tabs.indexed)
                        if (other != index &&
                            otherTab != null &&
                            counts[other] > 0)
                          (tab: other, status: otherTab, count: counts[other]),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StatusTab extends StatelessWidget {
  final OrderStatus? status;
  final int count;

  const _StatusTab(this.status, {required this.count});

  @override
  Widget build(BuildContext context) {
    return Tab(
      height: 44,
      child: Row(
        children: [
          Icon(
            status?.icon ?? Icons.all_inbox_rounded,
            size: 16,
            color: status?.color ?? AppColors.body,
          ),
          const SizedBox(width: 6),
          Text(status?.label ?? 'All'),
          const SizedBox(width: 6),
          Text('$count', style: const TextStyle(color: AppColors.muted)),
        ],
      ),
    );
  }
}

class _OrderList extends StatelessWidget {
  final OrderStatus? status;
  final List<SalesOrder> orders;
  final bool isSearch;

  /// The other tabs with orders, so a search can show where its orders are.
  final List<({int tab, OrderStatus status, int count})> elsewhere;

  const _OrderList({
    required this.status,
    required this.orders,
    required this.isSearch,
    this.elsewhere = const [],
  });

  @override
  Widget build(BuildContext context) {
    final status = this.status;
    if (orders.isEmpty) {
      return EmptyMessage(
        icon: status?.icon ?? Icons.all_inbox_rounded,
        message: !isSearch
            ? 'No ${status?.label ?? ''} orders'
            : status == null
            ? 'No matching orders'
            : 'No matching orders in ${status.label}',
        action: !isSearch || elsewhere.isEmpty
            ? null
            : Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final other in elsewhere)
                    OutlinedButton.icon(
                      onPressed: () =>
                          DefaultTabController.of(context).animateTo(other.tab),
                      icon: Icon(
                        other.status.icon,
                        size: 16,
                        color: other.status.color,
                      ),
                      label: Text(
                        'Show ${other.count} in ${other.status.label}',
                      ),
                    ),
                ],
              ),
      );
    }

    // The rows to draw: a total, then each day's name followed by its orders.
    final perDay = <String, int>{};
    for (final order in orders) {
      perDay.update(_dayName(order.createdAt), (n) => n + 1, ifAbsent: () => 1);
    }
    final rows = <Object>[
      for (final (index, order) in orders.indexed) ...[
        if (index == 0 ||
            _dayName(order.createdAt) != _dayName(orders[index - 1].createdAt))
          _dayName(order.createdAt),
        order,
      ],
    ];
    final hasTotal =
        status == OrderStatus.cashCollect ||
        status == OrderStatus.returned ||
        status == OrderStatus.webSales;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 900),
        child: ListView.builder(
          padding: const EdgeInsets.only(top: 8, bottom: 24),
          itemCount: rows.length + (hasTotal ? 1 : 0),
          itemBuilder: (context, index) {
            if (hasTotal && index == 0) {
              return _TotalBanner(status: status!, orders: orders);
            }
            return switch (rows[index - (hasTotal ? 1 : 0)]) {
              final SalesOrder order => OrderCard(
                key: ValueKey(order.id),
                order: order,
              ),
              final String day => _DayHeader(day: day, count: perDay[day]!),
              _ => const SizedBox.shrink(),
            };
          },
        ),
      ),
    );
  }

  static String _dayName(DateTime date) {
    final now = DateTime.now();
    final days = DateTime(
      now.year,
      now.month,
      now.day,
    ).difference(DateTime(date.year, date.month, date.day)).inDays;
    if (days == 0) return 'Today';
    if (days == 1) return 'Yesterday';
    if (days > 1 && days < 7) return DateFormat('EEEE').format(date);
    return DateFormat('d MMM yyyy').format(date);
  }
}

class _DayHeader extends StatelessWidget {
  final String day;
  final int count;

  const _DayHeader({required this.day, required this.count});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Row(
        children: [
          Text(
            day,
            style: const TextStyle(
              color: AppColors.body,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          const Expanded(child: Divider(color: AppColors.line)),
          const SizedBox(width: 8),
          Text(
            '$count',
            style: const TextStyle(color: AppColors.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _TotalBanner extends StatelessWidget {
  final OrderStatus status;
  final List<SalesOrder> orders;

  const _TotalBanner({required this.status, required this.orders});

  @override
  Widget build(BuildContext context) {
    final total = orders.fold(0.0, (sum, order) => sum + order.totalAmount);
    final title = switch (status) {
      OrderStatus.cashCollect => 'Total cash to collect',
      OrderStatus.returned => 'Total return value',
      _ => 'Total web sales',
    };
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: status.color,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Icon(status.icon, color: Colors.white, size: 24),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
                Text(
                  money(total),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${orders.length} ${orders.length == 1 ? 'order' : 'orders'}',
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
