import 'dart:async';

import 'package:get/get.dart';
import 'package:own/core/background_save.dart';
import 'package:own/core/live_controller.dart';
import 'package:own/features/courier/courier_controller.dart';
import 'package:own/features/courier/curfox_api.dart';
import 'package:own/features/customers/customer_service.dart';
import 'package:own/features/orders/order_service.dart';
import 'package:own/features/orders/order_status.dart';
import 'package:own/features/orders/sales_order.dart';

/// The live order list, and what staff can do to an order. Each action runs in
/// the background and reports how it went.
class OrdersController extends LiveController<List<SalesOrder>> {
  OrdersController({OrderService? service, CustomerService? customers})
    : service = service ?? OrderService(),
      _customers = customers ?? CustomerService(),
      super(const []);

  final OrderService service;
  final CustomerService _customers;

  @override
  Stream<List<SalesOrder>> watch() => service.watchOrders();

  List<SalesOrder> search(String query) =>
      value.where((order) => order.matches(query)).toList();

  Future<void> saveChanges(SalesOrder order, Map<String, dynamic> changes) =>
      saveInBackground(
        () => service.updateOrder(order.id, changes),
        saving: 'Saving order…',
        saved: 'Order saved',
        failed: 'Order of ${order.title} not saved',
      );

  /// Saves the order's note. An empty [note] removes it.
  Future<void> saveNote(SalesOrder order, String note) {
    final text = note.trim();
    return saveInBackground(
      () => service.updateOrder(order.id, {'note': text.isEmpty ? null : text}),
      saving: 'Saving note…',
      saved: text.isEmpty ? 'Note removed' : 'Note saved',
      failed: 'Note for ${order.title} not saved',
    );
  }

  Future<void> delete(SalesOrder order) => saveInBackground(
    () => service.deleteOrder(order.id),
    saving: 'Deleting order…',
    saved: 'Order deleted and its items put back in stock',
    failed: 'Order of ${order.title} not deleted',
  );

  /// Sets the order's [status] and, when given, the courier's after that. A
  /// returned order also marks the customer as someone who sends orders back.
  Future<void> changeStatus(
    SalesOrder order,
    OrderStatus status, {
    CurfoxMerchantStatus? courierStatus,
  }) => saveInBackground(
    () async {
      await service.updateStatus(order.id, status);
      if (status == OrderStatus.returned) {
        await _customers.markAsReturned(order.customerPhone);
      }
      if (courierStatus != null) {
        unawaited(
          Get.find<CourierController>().changeStatus(order, courierStatus),
        );
      }
    },
    saving: 'Changing status…',
    saved: 'Order is now ${status.label}',
    failed: 'Status of ${order.title} not changed',
  );
}
