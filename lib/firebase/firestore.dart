import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:get/get_core/src/get_main.dart';
import 'package:get/get_navigation/src/snackbar/snackbar.dart';
import 'package:own/api_handler/curfox_api_service.dart';
import 'package:own/api_handler/royal.dart';
import 'package:own/getxpac/sales/sales_model.dart';
import 'package:own/getxpac/sales_item/item_model.dart';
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

  // 🔄 Update - Update sales order and adjust summary if totalAmount changed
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

      DocumentReference saleRef = salesCollection.doc(orderId);
      DocumentReference globalSalesSummaryRef = _db
          .collection('sales_summary')
          .doc('overall');

      WriteBatch batch = _db.batch();

      if (updates.containsKey('totalAmount')) {
        DocumentSnapshot oldDoc = await saleRef.get();
        if (oldDoc.exists) {
          var oldData = oldDoc.data() as Map<String, dynamic>;
          double oldAmount =
              double.tryParse(oldData['totalAmount'].toString()) ?? 0.0;
          double newAmount =
              double.tryParse(updates['totalAmount'].toString()) ?? 0.0;

          double amountDifference = newAmount - oldAmount;

          batch.set(globalSalesSummaryRef, {
            'total_revenue': FieldValue.increment(amountDifference),
            'last_updated': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      }

      batch.update(saleRef, updates);
      await batch.commit();
    } catch (e) {
      Get.snackbar("UPDATE ERROR", "Failed to update sales order: $e");
      throw Exception('Failed to update sales order: $e');
    }
  }

  // Delete - Delete sales order and restore stock
  Future<void> deleteSalesOrder(String orderId) async {
    try {
      final saleRef = _db.collection('sales_new').doc(orderId);
      final summaryRef = _db.collection('sales_summary').doc('overall');

      await _db.runTransaction((transaction) async {
        final saleSnapshot = await transaction.get(saleRef);
        final saleData = saleSnapshot.data();
        if (saleData == null) {
          throw StateError('Sales order not found.');
        }

        final rawItems = saleData['items'];
        if (rawItems is! Iterable) {
          throw StateError('Sales order has no valid item list.');
        }
        final items = rawItems
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        final productRefs = <String, DocumentReference<Map<String, dynamic>>>{};
        for (final item in items) {
          final productId = (item['id'] ?? item['item_id'] ?? item['productId'])
              ?.toString();
          if (productId == null || productId.isEmpty) {
            throw StateError('A sales order item is missing its product ID.');
          }
          productRefs.putIfAbsent(
            productId,
            () => _db.collection('stock').doc(productId),
          );
        }

        final productSnapshots =
            <String, DocumentSnapshot<Map<String, dynamic>>>{};
        for (final entry in productRefs.entries) {
          productSnapshots[entry.key] = await transaction.get(entry.value);
        }

        final updatedOptions = <String, List<Map<String, dynamic>>>{};
        final updatedBalances = <String, int>{};
        final stockTransactions = <(String, Map<String, dynamic>)>[];

        for (final item in items) {
          final productId = (item['id'] ?? item['item_id'] ?? item['productId'])
              .toString();
          final productData = productSnapshots[productId]?.data();
          if (productData == null) {
            throw StateError(
              'Cannot restore stock: product "${item['name'] ?? item['item_name'] ?? productId}" no longer exists.',
            );
          }

          final itemName = (item['name'] ?? item['item_name'] ?? 'Unknown Item')
              .toString();
          final rawQuantity = item['quantity'];
          final quantity = rawQuantity is num
              ? rawQuantity.toInt().abs()
              : int.tryParse(rawQuantity?.toString() ?? '')?.abs() ?? 0;
          if (quantity <= 0) continue;

          final selection = _readSalesItemOption(item);
          final optionName = selection.$1;
          final variantName = selection.$2;
          var variantBalanceAfter = 0;
          late int balanceAfter;

          if (optionName != null && variantName != null) {
            final options = updatedOptions.putIfAbsent(
              productId,
              () => _readStockOptions(productData, productId),
            );
            var variantFound = false;
            for (final option in options) {
              if (option['name']?.toString() != optionName) continue;
              final rawVariants = option['variants'];
              if (rawVariants is! Iterable) break;
              final variants = rawVariants
                  .whereType<Map>()
                  .map((variant) => Map<String, dynamic>.from(variant))
                  .toList();
              for (final variant in variants) {
                if (variant['name']?.toString() != variantName) continue;
                variantBalanceAfter = _readInt(variant['stock']) + quantity;
                variant['stock'] = variantBalanceAfter;
                variantFound = true;
                break;
              }
              option['variants'] = variants;
              break;
            }
            if (!variantFound) {
              throw StateError(
                'Cannot restore stock: $optionName / $variantName was not found for $itemName.',
              );
            }
            balanceAfter = options.fold<int>(0, (total, option) {
              final variants = option['variants'];
              if (variants is! Iterable) return total;
              return total +
                  variants.whereType<Map>().fold<int>(
                    0,
                    (subtotal, variant) =>
                        subtotal + _readInt(variant['stock']),
                  );
            });
            updatedBalances[productId] = balanceAfter;
          } else {
            final currentBalance = updatedBalances.putIfAbsent(
              productId,
              () => _readInt(productData['balance'] ?? productData['stock']),
            );
            balanceAfter = currentBalance + quantity;
            updatedBalances[productId] = balanceAfter;
          }

          stockTransactions.add((
            productId,
            {
              'quantity': quantity,
              'type': 'in',
              'note': 'Order Deleted / Cancelled (Order ID: $orderId)',
              'timestamp': FieldValue.serverTimestamp(),
              'item_name': itemName,
              'balance_after': balanceAfter,
              'option_name': optionName,
              'variant_name': variantName,
              'variant_balance_after': variantBalanceAfter,
            },
          ));
        }

        final totalAmount = _readDouble(saleData['totalAmount']);
        transaction.delete(saleRef);
        transaction.set(summaryRef, {
          'total_revenue': FieldValue.increment(-totalAmount),
          'total_orders': FieldValue.increment(-1),
          'last_updated': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        for (final entry in updatedBalances.entries) {
          final update = <String, dynamic>{
            'balance': entry.value,
            'updated_at': FieldValue.serverTimestamp(),
          };
          final options = updatedOptions[entry.key];
          if (options != null) update['options'] = options;
          transaction.update(productRefs[entry.key]!, update);
        }

        for (final stockTransaction in stockTransactions) {
          final productRef = productRefs[stockTransaction.$1]!;
          final transactionRef = productRef.collection('transactions').doc();
          transaction.set(transactionRef, stockTransaction.$2);
        }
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

  (String?, String?) _readSalesItemOption(Map<String, dynamic> item) {
    final directOptionName = item['option_name'] ?? item['optionName'];
    final directVariantName = item['variant_name'] ?? item['variantName'];
    if (directOptionName != null || directVariantName != null) {
      if (directOptionName == null || directVariantName == null) {
        throw StateError('The sales item has incomplete variant details.');
      }
      return (directOptionName.toString(), directVariantName.toString());
    }

    final attributes = item['selectedAttributes'] ?? item['attributes'];
    if (attributes is Map && attributes.length == 1) {
      final entry = attributes.entries.first;
      return (entry.key.toString(), entry.value.toString());
    }
    if (attributes is Map && attributes.isNotEmpty) {
      throw StateError(
        'Cannot restore stock for an order item with multiple selected option values.',
      );
    }
    return (null, null);
  }

  List<Map<String, dynamic>> _readStockOptions(
    Map<String, dynamic> productData,
    String productId,
  ) {
    return ItemModel.fromMap(
      productData,
      id: productId,
    ).options.map((option) => option.toMap()).toList();
  }

  int _readInt(dynamic value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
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
  /// when Curfox has no status yet.
  Future<String?> _pullCourierStatus(String orderId, String waybill) async {
    final status = await CurfoxService().getCurrentStatus(waybill.trim());
    if (status == null || status.isEmpty) return null;
    await salesCollection.doc(orderId).update({
      "courierStatus": status,
      "courierUpdatedAt": FieldValue.serverTimestamp(),
    });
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
  /// With [silent], shows no messages (used for automatic syncs).
  Future<void> syncAllCourierStatuses({bool silent = false}) async {
    if (_isSyncingCourier) return;
    _isSyncingCourier = true;
    if (!silent) Get.snackbar("Syncing...", "Updating courier statuses...");

    try {
      final snapshot = await salesCollection
          .where('status', isEqualTo: 'Sent')
          .get();
      final pending = <MapEntry<String, String>>[];
      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final waybill = data['trackingNumber']?.toString().trim() ?? '';
        final current = data['courierStatus']?.toString().toUpperCase();
        if (waybill.isEmpty || _finalCourierStatuses.contains(current)) {
          continue;
        }
        pending.add(MapEntry(doc.id, waybill));
      }

      final failures = <String>[];
      // A few at a time, to stay within Curfox's limits.
      const batchSize = 5;
      for (var i = 0; i < pending.length; i += batchSize) {
        await Future.wait(
          pending.skip(i).take(batchSize).map((entry) async {
            try {
              await _pullCourierStatus(entry.key, entry.value);
            } catch (e) {
              failures.add('${entry.value}: $e');
            }
          }),
        );
      }

      if (silent) {
        if (failures.isNotEmpty) debugPrint('Courier sync: $failures');
      } else if (failures.isEmpty) {
        Get.snackbar(
          "Success",
          pending.isEmpty
              ? "No courier orders to update."
              : "${pending.length} order(s) checked with the courier.",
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
      if (silent) {
        debugPrint('Courier sync failed: $e');
      } else {
        Get.snackbar(
          "Error",
          "Bulk sync failed: $e",
          backgroundColor: Colors.red,
          colorText: Colors.white,
        );
      }
    } finally {
      _isSyncingCourier = false;
    }
  }

  // Create single courier order.
  // token / tenant / merchantBusinessId are OPTIONAL now, so the old call
  //   createCourierOrder(order)
  // still works, and the new call with named params works too.
  static final Set<String> _creatingCourierOrders = {};

  Future<void> createCourierOrder(
    SalesModel order, {
    String? token,
    String? tenant,
    String? merchantBusinessId,
    String? destinationCity,
    String? destinationState,
  }) async {
    // Ignore repeat taps: each request books a real delivery.
    if (!_creatingCourierOrders.add(order.id!)) return;
    Get.snackbar("Please wait", "Creating courier order...");
    var bookedOnCourier = false;
    String? generatedWaybill;
    try {
      final useTenant = tenant ?? CurfoxService.tenantId;
      final docSnapshot = await salesCollection.doc(order.id).get();

      if (docSnapshot.exists) {
        final dbData = docSnapshot.data() as Map<String, dynamic>?;
        if (dbData != null &&
            dbData['trackingNumber'] != null &&
            dbData['trackingNumber'].toString().isNotEmpty) {
          Get.snackbar(
            "Already Created",
            "Courier order already exists. Tracking Number: ${dbData['trackingNumber']}",
            snackPosition: SnackPosition.BOTTOM,
            backgroundColor: Colors.amber[800],
            colorText: const Color.fromARGB(255, 73, 70, 70),
            icon: const Icon(Icons.warning_amber_rounded, color: Colors.white),
            duration: const Duration(seconds: 4),
            margin: const EdgeInsets.all(12),
          );
          return;
        }
        if (dbData?['courierOrderCreated'] == true) {
          throw StateError(
            'This order is already booked with the courier. Copy its waybill '
            'from the courier portal into Edit > Tracking Number.',
          );
        }
      }

      final targetCity = (destinationCity ?? order.destinationCity)?.trim();
      final targetState = (destinationState ?? order.destinationState)?.trim();
      if (targetCity == null ||
          targetCity.isEmpty ||
          targetState == null ||
          targetState.isEmpty) {
        throw StateError('Select a valid Curfox destination city and state.');
      }

      final suppliedToken = token?.trim();
      final suppliedMerchantId = merchantBusinessId?.trim();
      if (suppliedToken != null && suppliedToken.isNotEmpty) {
        CurfoxService.setSessionCredentials(
          token: suppliedToken,
          merchantBusinessId: suppliedMerchantId,
        );
      }
      final credentials = await CurfoxService.ensureAuthToken(
        tenant: useTenant,
      );
      final useMerchantId = suppliedMerchantId?.isNotEmpty == true
          ? suppliedMerchantId
          : credentials['merchant_business_id']?.toString();
      if (useMerchantId == null || useMerchantId.isEmpty) {
        throw StateError('Curfox merchant business ID is missing.');
      }

      final numericMerchantBusinessId = int.tryParse(useMerchantId);
      if (numericMerchantBusinessId == null) {
        throw StateError('Curfox merchant business ID must be numeric.');
      }

      final payload = CurfoxSingleOrderPayload(
        merchantBusinessId: numericMerchantBusinessId,
        originCityName: "Kotte",
        originStateName: "Colombo",
        orderNo: order.id.toString(),
        customerName: order.customerName ?? "Customer",
        customerAddress: order.customerAddress ?? "No Address Provided",
        customerPhone: order.customerPhone,
        customerSecondaryPhone: order.customerPhone2,
        destinationCityName: targetCity,
        destinationStateName: targetState,
        cod: order.totalAmount.round(),
        weight: 1.0,
        description: "if not Contact customer call me 0779833106",
        remark: "Please handle with care",
      );

      final response = await CurfoxApiService.createSingleOrder(
        payload: payload,
        token: CurfoxService.authToken,
        tenant: useTenant,
      );
      bookedOnCourier = true;
      generatedWaybill = CurfoxApiService.extractWaybill(response);

      await salesCollection.doc(order.id).update({
        "trackingNumber": generatedWaybill ?? "",
        "courierOrderCreated": true,
        // Stays Pending until Curfox reports a status.
        "courierStatus": "Pending",
        "courierPartner": "Royal Courier",
        "courierCost": 425.0,
        "destinationCity": targetCity,
        "destinationState": targetState,
        "status": "Sent",
        "courierUpdatedAt": FieldValue.serverTimestamp(),
      });

      Get.snackbar(
        "Success",
        generatedWaybill != null
            ? "Courier order created! Waybill: $generatedWaybill"
            : "Courier order created. Waybill number needs verification.",
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.green[800],
        colorText: Colors.white,
        duration: const Duration(seconds: 5),
      );

      if (generatedWaybill != null) {
        try {
          await _pullCourierStatus(order.id!, generatedWaybill);
        } catch (e) {
          // The order is booked; the next sync picks the status up.
          debugPrint('First courier sync failed: $e');
        }
      }
    } catch (e) {
      Get.snackbar(
        bookedOnCourier ? "Booked, but not saved" : "Submission Failed",
        bookedOnCourier
            ? "Do NOT create it again. Waybill: "
                  "${generatedWaybill ?? 'see courier portal'}. $e"
            : e
                  .toString()
                  .replaceFirst("Exception: ", "")
                  .replaceFirst("Bad state: ", ""),
        snackPosition: SnackPosition.BOTTOM,
        backgroundColor: Colors.red[900],
        colorText: Colors.white,
        duration: Duration(seconds: bookedOnCourier ? 30 : 8),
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
    String? trackingNumber,
    CurfoxMerchantStatus? courierStatus,
  }) async {
    await salesCollection.doc(orderId).update({'status': newStatus});
    if (courierStatus == null) return null;

    try {
      await CurfoxApiService.updateOrderStatus(
        waybillNumbers: [?trackingNumber],
        status: courierStatus,
      );
    } catch (e) {
      return e.toString().replaceFirst('Exception: ', '');
    }
    await salesCollection.doc(orderId).update({
      'courierStatus': courierStatus.label,
      'courierUpdatedAt': FieldValue.serverTimestamp(),
    });
    return null;
  }

  // Static because callers create a new FirestoreService each time.
  static List<Map<String, dynamic>> cachedCurfoxCities = [];

  Future<void> syncCurfoxCities() async {
    final cities = await CurfoxApiService.fetchCities();

    final collection = _db.collection('curfox_cities');
    final timestamp = FieldValue.serverTimestamp();
    var batch = _db.batch();
    var operations = 0;

    for (final city in cities) {
      final cityName = city['name'].toString();
      final stateName = city['state_name'].toString();
      final cityId = city['id'];
      final docId = cityId != null
          ? cityId.toString()
          : base64Url.encode(utf8.encode('$stateName/$cityName'));

      batch.set(collection.doc(docId), {
        'city_name': cityName,
        'state_name': stateName,
        'city_id': cityId,
        'updated_at': timestamp,
      }, SetOptions(merge: true));
      operations++;

      if (operations == 400) {
        await batch.commit();
        batch = _db.batch();
        operations = 0;
      }
    }

    if (operations > 0) {
      await batch.commit();
    }

    cachedCurfoxCities = cities;
  }

  /// All Curfox cities, fetched once per app session.
  Future<List<Map<String, dynamic>>> getCachedCities() async {
    if (cachedCurfoxCities.isEmpty) {
      cachedCurfoxCities = await CurfoxApiService.fetchCities();
    }
    return cachedCurfoxCities;
  }
}
