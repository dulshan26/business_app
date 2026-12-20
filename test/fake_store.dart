import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:own/core/notice.dart';
import 'package:own/features/courier/courier_controller.dart';
import 'package:own/features/customers/customer_service.dart';
import 'package:own/features/customers/customers_controller.dart';
import 'package:own/features/orders/order_service.dart';
import 'package:own/features/orders/orders_controller.dart';
import 'package:own/features/stock/stock_controller.dart';
import 'package:own/features/stock/stock_service.dart';

/// Opens the shared controllers on made-up data kept in memory.
Future<FakeFirebaseFirestore> openFakeStore() async {
  final db = FakeFirebaseFirestore();
  await db.doc('stock/router').set({
    'item_name': 'Router',
    'price': 9000,
    'balance': 10,
  });
  final orders = OrderService(firestore: db);
  final customers = CustomerService(firestore: db);
  Get.put(OrdersController(service: orders, customers: customers));
  Get.put(StockController(service: StockService(firestore: db)));
  Get.put(CustomersController(service: customers));
  Get.put(CourierController(orders: orders));
  addTearDown(() {
    Get.reset();
    notices.value = const [];
  });
  return db;
}

/// Shows a first page and opens [page] on top of it.
Future<void> openPage(WidgetTester tester, Widget page) async {
  await tester.binding.setSurfaceSize(const Size(1200, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    GetMaterialApp(
      builder: (context, child) => NoticeHost(child: child!),
      home: const Scaffold(body: Text('First page')),
    ),
  );
  Get.to<void>(() => page);
  await wait(tester);
}

/// Lets a page change or a save finish. Not `pumpAndSettle`: a loading
/// animation never settles.
Future<void> wait(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Waits until every notice has closed itself, as timers may not outlive a
/// test.
Future<void> letNoticesClose(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 11));
  await wait(tester);
}
