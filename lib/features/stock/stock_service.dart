import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:own/core/live_controller.dart';
import 'package:own/core/parse.dart';
import 'package:own/core/save.dart';
import 'package:own/features/stock/stock_changes.dart';
import 'package:own/features/stock/stock_option_model.dart';

/// Reads and writes the stock items and the log of every stock move.
class StockService {
  StockService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _stock =>
      _db.collection('stock');
  CollectionReference<Map<String, dynamic>> _log(String productId) =>
      _stock.doc(productId).collection('transactions');

  /// Every stock item, sorted by name.
  Stream<List<Map<String, dynamic>>> watchItems() =>
      _stock.snapshots().fromServer.map((list) {
        String name(Map<String, dynamic> item) =>
            item['item_name'].toString().toLowerCase();
        return _withIds(list)..sort((a, b) => name(a).compareTo(name(b)));
      });

  /// The stock moves of one item, newest first.
  Stream<List<Map<String, dynamic>>> watchHistory(String productId) => _log(
    productId,
  ).orderBy('timestamp', descending: true).snapshots().fromServer.map(_withIds);

  static List<Map<String, dynamic>> _withIds(
    QuerySnapshot<Map<String, dynamic>> list,
  ) => [
    for (final doc in list.docs) {...doc.data(), 'id': doc.id},
  ];

  /// An ID for a new item or stock move. Make it once, before the first save.
  String newId() => _stock.doc().id;

  /// Adds [change] to the stock, or takes it out when its quantity is negative.
  /// Safe to call again with the same [moveId]: the stock moves only once.
  Future<void> moveStock(
    String moveId,
    StockChange change, {
    required String note,
  }) {
    final itemRef = _stock.doc(change.productId);
    final moveRef = _log(change.productId).doc(moveId);
    return save(firestore: _db, (transaction) async {
      final earlier = (await transaction.get(moveRef)).data();
      final data = (await transaction.get(itemRef)).data();
      if (data == null) throw StateError('This item was deleted.');
      if (earlier != null) {
        final isSame =
            asInt(earlier['quantity']) == change.quantity.abs() &&
            earlier['variant_name'] == change.variantName;
        if (isSame) return;
        throw StateError(
          'The first try was saved after all, with a quantity of '
          '${earlier['quantity']}. Check the stock before changing it again.',
        );
      }

      final stock = ProductStock(data, change.productId);
      final entry = stock.apply(change);
      final left = change.variantName == null
          ? entry['balance_after']
          : entry['variant_balance_after'];
      if (change.quantity < 0 && asInt(left) < 0) {
        throw StateError('Not enough stock.');
      }
      transaction
        ..set(moveRef, {
          ...entry,
          'note': note,
          'timestamp': FieldValue.serverTimestamp(),
        })
        ..update(itemRef, {
          ...stock.update,
          'updated_at': FieldValue.serverTimestamp(),
        });
    });
  }

  /// Saves a new item with its first stock. Both records have fixed IDs, so
  /// saving again only replaces them.
  Future<void> addItem(String productId, StockItemForm form) {
    final stock = stockFields(form.balance, form.options);
    return save(firestore: _db, (transaction) async {
      transaction
        ..set(_stock.doc(productId), {
          ...form.details,
          ...stock,
          'created_at': FieldValue.serverTimestamp(),
          'updated_at': FieldValue.serverTimestamp(),
        })
        ..set(_log(productId).doc('initial'), {
          'quantity': stock['balance'],
          'balance_after': stock['balance'],
          'type': 'in',
          'note': 'Initial stock registration',
          'timestamp': FieldValue.serverTimestamp(),
          'item_name': form.details['item_name'],
        });
    });
  }

  /// Saves the edited item. [opened] is the item as the form first showed it.
  /// Stock counts the user left alone keep their newest value, so a sale made
  /// while the form was open is not undone.
  Future<void> updateItem(
    String productId,
    StockItemForm form, {
    required Map<String, dynamic> opened,
  }) {
    final itemRef = _stock.doc(productId);
    return save(firestore: _db, (transaction) async {
      final current = (await transaction.get(itemRef)).data();
      if (current == null) throw StateError('This item was deleted.');
      transaction.update(itemRef, {
        ...form.details,
        ...keepNewestStock(
          balance: form.balance,
          options: form.options,
          opened: opened,
          current: current,
        ),
        'updated_at': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> deleteItem(String productId) =>
      save(firestore: _db, (transaction) async {
        transaction.delete(_stock.doc(productId));
      });
}

/// What the user typed for an item. [details] holds everything but the stock.
class StockItemForm {
  final Map<String, dynamic> details;
  final int balance;
  final List<StockOptionModel> options;

  const StockItemForm({
    required this.details,
    required this.balance,
    required this.options,
  });
}
