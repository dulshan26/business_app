import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:own/core/live_controller.dart';
import 'package:own/core/parse.dart';
import 'package:own/core/save.dart';
import 'package:own/features/orders/order_status.dart';
import 'package:own/features/orders/sales_order.dart';
import 'package:own/features/stock/stock_changes.dart';

/// Reads and writes orders. Saving, editing or deleting an order also moves
/// its stock and logs each stock move, all in one step, so they can never
/// disagree.
class OrderService {
  OrderService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _orders =>
      _db.collection('sales_new');
  CollectionReference<Map<String, dynamic>> get _stock =>
      _db.collection('stock');

  /// Every order, newest first.
  Stream<List<SalesOrder>> watchOrders() => _orders
      .orderBy('createdAt', descending: true)
      .snapshots()
      .fromServer
      .map((list) => list.docs.map(SalesOrder.fromSnapshot).toList());

  /// An ID for a new order. Make it once per sale, before the first save.
  String newOrderId() => _orders.doc().id;

  /// Saves a new order. Safe to call again for the same order: the second call
  /// only saves what changed since the first one.
  Future<void> saveNewOrder(SalesOrder order) {
    final orderRef = _orders.doc(order.id);
    return save(firestore: _db, (transaction) async {
      final saved = (await transaction.get(orderRef)).data();
      await _moveStock(
        transaction,
        stockChanges(
          saved == null ? const [] : asMaps(saved['items']),
          order.items,
        ),
        note: 'Sales Transaction (Order: ${order.id})',
      );
      if (saved == null) {
        transaction.set(orderRef, order.toNewDocument());
      } else {
        transaction.update(orderRef, {
          'items': order.items,
          'totalAmount': order.totalAmount,
          'note': order.note,
        });
      }
    });
  }

  /// Saves the [changes] made to an order.
  Future<void> updateOrder(String orderId, Map<String, dynamic> changes) {
    final orderRef = _orders.doc(orderId);
    return save(firestore: _db, (transaction) async {
      final saved = (await transaction.get(orderRef)).data();
      if (saved == null) throw StateError('This order was deleted.');

      if (changes.containsKey('items')) {
        await _moveStock(
          transaction,
          stockChanges(asMaps(saved['items']), asMaps(changes['items'])),
          note: 'Order Edited (Order ID: $orderId)',
        );
      }
      transaction.update(orderRef, {
        ...changes,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  /// Deletes an order and puts its items back in stock.
  Future<void> deleteOrder(String orderId) {
    final orderRef = _orders.doc(orderId);
    return save(firestore: _db, (transaction) async {
      final saved = (await transaction.get(orderRef)).data();
      // Already deleted, by an earlier try or by someone else.
      if (saved == null) return;

      await _moveStock(
        transaction,
        stockChanges(asMaps(saved['items']), const []),
        note: 'Order Deleted / Cancelled (Order ID: $orderId)',
      );
      transaction.delete(orderRef);
    });
  }

  Future<void> updateStatus(String orderId, OrderStatus status) =>
      save(firestore: _db, (transaction) async {
        transaction.update(_orders.doc(orderId), {'status': status.label});
      });

  /// Every order on its way to a customer.
  Future<List<SalesOrder>> sentOrders() async {
    final sent = await _orders
        .where('status', isEqualTo: OrderStatus.sent.label)
        .get()
        .timeout(saveTimeout);
    return sent.docs.map(SalesOrder.fromSnapshot).toList();
  }

  Future<void> updateCourierStatus(String orderId, String status) =>
      save(firestore: _db, (transaction) async {
        transaction.update(_orders.doc(orderId), {
          'courierStatus': status,
          'courierUpdatedAt': FieldValue.serverTimestamp(),
        });
      });

  /// Applies [changes] to stock and logs each one. Firestore wants every read
  /// before the first write, so call it before writing in [transaction].
  Future<void> _moveStock(
    Transaction transaction,
    List<StockChange> changes, {
    required String note,
  }) async {
    final products = <String, ProductStock>{};
    for (final change in changes) {
      if (products.containsKey(change.productId)) continue;
      final product = await transaction.get(_stock.doc(change.productId));
      final data = product.data();
      if (data != null) {
        products[change.productId] = ProductStock(data, change.productId);
      } else if (change.quantity < 0) {
        throw StateError(
          '"${change.itemName}" is no longer in the stock list.',
        );
      }
    }

    for (final change in changes) {
      final entry = products[change.productId]?.apply(change);
      // Coming back from an order, but removed from the stock list since.
      if (entry == null) continue;
      transaction.set(
        _stock.doc(change.productId).collection('transactions').doc(),
        {...entry, 'note': note, 'timestamp': FieldValue.serverTimestamp()},
      );
    }
    for (final product in products.entries) {
      transaction.update(_stock.doc(product.key), {
        ...product.value.update,
        'updated_at': FieldValue.serverTimestamp(),
      });
    }
  }
}
