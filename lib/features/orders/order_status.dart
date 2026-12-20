import 'package:flutter/material.dart';

/// The steps an order goes through. [label] is what Firestore stores.
enum OrderStatus {
  webSales('Web Sales', Icons.language_rounded, Color(0xFF8E24AA)),
  pending('Pending', Icons.hourglass_top_rounded, Color(0xFFC77700)),
  sent('Sent', Icons.local_shipping_rounded, Color(0xFF1976D2)),
  cashCollect('Cash Collect', Icons.payments_rounded, Color(0xFF2E7D32)),
  returned('Return', Icons.assignment_return_rounded, Color(0xFFC62828));

  const OrderStatus(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;

  /// The step with this label. Anything unknown counts as pending.
  static OrderStatus of(String label) => values.firstWhere(
    (status) => status.label.toLowerCase() == label.trim().toLowerCase(),
    orElse: () => pending,
  );
}
