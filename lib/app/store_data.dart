import 'package:get/get.dart';
import 'package:own/features/courier/courier_controller.dart';
import 'package:own/features/customers/customers_controller.dart';
import 'package:own/features/orders/orders_controller.dart';
import 'package:own/features/stock/stock_controller.dart';
import 'package:own/features/visitors/visitors_controller.dart';

/// Opens the live data every page shares. It stays open until sign-out, so
/// moving between pages never has to load it again.
void openStoreData() {
  Get.put(OrdersController(), permanent: true);
  Get.put(StockController(), permanent: true);
  Get.put(CustomersController(), permanent: true);
  Get.put(VisitorsController(), permanent: true);
  Get.put(CourierController(), permanent: true);
}

void closeStoreData() {
  Get.delete<OrdersController>(force: true);
  Get.delete<StockController>(force: true);
  Get.delete<CustomersController>(force: true);
  Get.delete<VisitorsController>(force: true);
  Get.delete<CourierController>(force: true);
}
