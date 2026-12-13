import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_navigation/src/snackbar/snackbar.dart';
import 'package:own/api_handler/curfox_api_service.dart';
import 'package:own/firebase/stock_changes.dart';
import 'package:own/getxpac/sales/sales_model.dart';
import 'package:own/utils/app_notification.dart';

class FirestoreService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  final CollectionReference salesCollection = FirebaseFirestore.instance
      .collection('sales_new');

  // Stream of all sales orders
  Stream<List<SalesModel>> getAllSalesOrders() {
    return salesCollection
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map((doc) => SalesModel.fromSnapshot(doc)).toList(),
        );
  }

  // 🔄 Update - Update sales order, its stock, and the sales summary
  Future<void> updateSalesOrder(
    String orderId,
    Map<String, dynamic> updates,
  ) async {
    try {
      // Keep the order's current status unless a new one is provided.
      if (updates['status']?.toString().trim().isEmpty ?? true) {
        updates.remove('status');
      }
      updates['updatedAt'] = FieldValue.serverTimestamp();

      final saleRef = _db.collection('sales_new').doc(orderId);
      await _db.runTransaction((transaction) async {
        final oldData = (await transaction.get(saleRef)).data();
        if (oldData == null) throw StateError('Sales order not found.');

        if (updates.containsKey('items')) {
          await _moveStock(
            transaction,
            stockChanges(_readItems(oldData), _readItems(updates)),
            note: 'Order Edited (Order ID: $orderId)',
          );
        }
        if (updates.containsKey('totalAmount')) {
          transaction.set(_summaryRef, {
            'total_revenue': FieldValue.increment(
              _readDouble(updates['totalAmount']) -
                  _readDouble(oldData['totalAmount']),
            ),
            'last_updated': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
        transaction.update(saleRef, updates);
      });
    } catch (e) {
      throw Exception('Failed to update sales order: $e');
    }
  }

  // Delete - Delete sales order and restore stock
  Future<void> deleteSalesOrder(String orderId) async {
    try {
      final saleRef = _db.collection('sales_new').doc(orderId);
      await _db.runTransaction((transaction) async {
        final saleData = (await transaction.get(saleRef)).data();
        if (saleData == null) throw StateError('Sales order not found.');

        await _moveStock(
          transaction,
          stockChanges(_readItems(saleData), const []),
          note: 'Order Deleted / Cancelled (Order ID: $orderId)',
        );
        transaction.delete(saleRef);
        transaction.set(_summaryRef, {
          'total_revenue': FieldValue.increment(
            -_readDouble(saleData['totalAmount']),
          ),
          'total_orders': FieldValue.increment(-1),
          'last_updated': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      });

      Get.snackbar(
        "Success",
        "Sales order deleted and stock restored successfully",
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      Get.snackbar(
        "Error",
        "Failed to delete order: $e",
        snackPosition: SnackPosition.BOTTOM,
      );
      throw Exception('Failed to delete sales order: $e');
    }
  }

  DocumentReference<Map<String, dynamic>> get _summaryRef =>
      _db.collection('sales_summary').doc('overall');

  List<Map<String, dynamic>> _readItems(Map<String, dynamic> data) {
    final items = data['items'];
    if (items is! Iterable) {
      throw StateError('Sales order has no valid item list.');
    }
    return items
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  /// Applies [changes] to stock and logs each one. Reads before it writes, so
  /// call it before any other write in [transaction].
  Future<void> _moveStock(
    Transaction transaction,
    List<StockChange> changes, {
    required String note,
  }) async {
    final products = <String, ProductStock>{};
    for (final change in changes) {
      if (products.containsKey(change.productId)) continue;
      final snapshot = await transaction.get(
        _db.collection('stock').doc(change.productId),
      );
      final data = snapshot.data();
      if (data == null) {
        throw StateError('Product "${change.itemName}" no longer exists.');
      }
      products[change.productId] = ProductStock(data, change.productId);
    }

    for (final change in changes) {
      final entry = products[change.productId]!.apply(change);
      transaction.set(
        _db
            .collection('stock')
            .doc(change.productId)
            .collection('transactions')
            .doc(),
        {...entry, 'note': note, 'timestamp': FieldValue.serverTimestamp()},
      );
    }
    for (final product in products.entries) {
      transaction.update(_db.collection('stock').doc(product.key), {
        ...product.value.update,
        'updated_at': FieldValue.serverTimestamp(),
      });
    }
  }

  double _readDouble(dynamic value) {
    if (value is num) return value.toDouble();
    return double.tryParse(value?.toString() ?? '') ?? 0;
  }

  // Dialog to trigger order deletion
  void deleteOrderShow(String orderId, BuildContext context) {
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Confirm Deletion'),
        content: const Text('Are you sure you want to delete this order?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () async {
              await deleteSalesOrder(orderId);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // Nothing changes on Curfox after these, so bulk sync skips them.
  static const _finalCourierStatuses = {
    'DELIVERED',
    'CANCELLED',
    'RECEIVED FAILED ORDER',
  };
  static bool _isSyncingCourier = false;

  /// Copies the current Curfox status onto the sale and returns it, or null
  /// when Curfox has no status yet. Writes only when it differs from [current],
  /// because every write also runs the Google Sheet sync.
  Future<String?> _pullCourierStatus(
    String orderId,
    String waybill, {
    String? current,
  }) async {
    final status = await CurfoxApiService.getCurrentStatus(waybill.trim());
    if (status == null || status.isEmpty) return null;
    if (status != current) {
      await salesCollection.doc(orderId).update({
        "courierStatus": status,
        "courierUpdatedAt": FieldValue.serverTimestamp(),
      });
    }
    return status;
  }

  Future<void> syncCourierStatus(String orderId, String waybill) async {
    try {
      final status = await _pullCourierStatus(orderId, waybill);
      Get.snackbar(
        "Courier status",
        status ?? "The courier has no updates yet.",
      );
    } catch (e) {
      Get.snackbar("Error", "Error syncing status: $e");
    }
  }

  /// Updates the courier status of every 'Sent' order from Curfox.
  /// With [silent], shows a message only when something fails.
  Future<void> syncAllCourierStatuses({bool silent = false}) async {
    if (_isSyncingCourier) return;
    _isSyncingCourier = true;
    if (!silent) Get.snackbar("Syncing...", "Updating courier statuses...");

    try {
      final snapshot = await salesCollection
          .where('status', isEqualTo: 'Sent')
          .get();
      final pending = <({String id, String waybill, String? status})>[];
      var missingWaybills = 0;
      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final waybill = data['trackingNumber']?.toString().trim() ?? '';
        final current = data['courierStatus']?.toString();
        if (waybill.isEmpty) {
          missingWaybills++;
          continue;
        }
        if (_finalCourierStatuses.contains(current?.toUpperCase())) continue;
        pending.add((id: doc.id, waybill: waybill, status: current));
      }

      final missingNote = missingWaybills == 0
          ? ''
          : '\n$missingWaybills Sent order(s) have no tracking number.';

      final failures = <String>[];
      // A few at a time, to stay within Curfox's limits.
      const batchSize = 5;
      for (var i = 0; i < pending.length; i += batchSize) {
        await Future.wait(
          pending.skip(i).take(batchSize).map((order) async {
            try {
              await _pullCourierStatus(
                order.id,
                order.waybill,
                current: order.status,
              );
            } catch (e) {
              failures.add('${order.waybill}: $e');
            }
          }),
        );
      }

      if (failures.isEmpty) {
        if (silent) return;
        Get.snackbar(
          "Success",
          pending.isEmpty
              ? "No courier orders to update.$missingNote"
              : "${pending.length} order(s) checked with the courier."
                    "$missingNote",
          backgroundColor: Colors.green,
          colorText: Colors.white,
        );
      } else {
        Get.snackbar(
          "Sync completed with errors",
          '${failures.length} of ${pending.length} order(s) failed:\n'
              '${failures.take(3).join('\n')}',
          backgroundColor: Colors.red,
          colorText: Colors.white,
          duration: const Duration(seconds: 8),
        );
      }
    } catch (e) {
      Get.snackbar(
        "Error",
        "Courier sync failed: $e",
        backgroundColor: Colors.red,
        colorText: Colors.white,
      );
    } finally {
      _isSyncingCourier = false;
    }
  }

  static final Set<String> _creatingCourierOrders = {};

  /// Books the order with the courier. The server saves the waybill and status.
  Future<void> createCourierOrder(
    SalesModel order, {
    required String destinationCity,
    required String destinationState,
  }) async {
    if (!_creatingCourierOrders.add(order.id!)) return;
    Get.snackbar("Please wait", "Creating courier order...");
    try {
      final result = await CurfoxApiService.createOrder(
        saleId: order.id!,
        destinationCity: destinationCity,
        destinationState: destinationState,
      );
      final waybill = result['waybill'];
      Get.snackbar(
        "Success",
        waybill != null
            ? "Courier order created! Waybill: $waybill"
            : "Booked, but no tracking number was found in Curfox's reply. Copy "
                  "it from the Curfox portal into Edit > Tracking Number.\n"
                  "Reply: ${result['reply']}",
        backgroundColor: waybill != null
            ? Colors.green[800]
            : Colors.orange[900],
        colorText: Colors.white,
        duration: Duration(seconds: waybill != null ? 5 : 30),
      );
    } catch (e) {
      Get.snackbar(
        "Courier order not created",
        e.toString().replaceFirst("Exception: ", ""),
        backgroundColor: Colors.red[900],
        colorText: Colors.white,
        duration: const Duration(seconds: 15),
      );
    } finally {
      _creatingCourierOrders.remove(order.id);
    }
  }

  /// Updates the sale's status, then the courier's when [courierStatus] is
  /// given. Returns the courier's error message if it refused the change; the
  /// sale's own status is saved either way.
  Future<String?> updateOrderStatus(
    String orderId,
    String newStatus, {
    CurfoxMerchantStatus? courierStatus,
  }) async {
    await salesCollection.doc(orderId).update({'status': newStatus});
    if (courierStatus == null) return null;

    try {
      await CurfoxApiService.updateOrderStatus(
        saleId: orderId,
        status: courierStatus,
      );
    } catch (e) {
      return e.toString().replaceFirst('Exception: ', '');
    }
    return null;
  }

  // Static because callers create a new FirestoreService each time.
  static List<Map<String, dynamic>> cachedCurfoxCities = [];

  /// All Curfox cities, fetched once per app session.
  Future<List<Map<String, dynamic>>> getCachedCities() async {
    if (cachedCurfoxCities.isEmpty) {
      cachedCurfoxCities = await CurfoxApiService.fetchCities();
    }
    return cachedCurfoxCities;
  }
}
