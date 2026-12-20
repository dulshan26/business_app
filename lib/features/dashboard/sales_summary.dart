import 'package:own/features/orders/sales_order.dart';

/// What all the orders come to. Counted from the orders themselves, so it can
/// never differ from the order list.
class SalesSummary {
  final int orders;
  final double revenue;

  const SalesSummary({required this.orders, required this.revenue});

  factory SalesSummary.of(List<SalesOrder> orders) => SalesSummary(
    orders: orders.length,
    revenue: orders.fold(0, (sum, order) => sum + order.totalAmount),
  );

  double get average => orders == 0 ? 0 : revenue / orders;
}
