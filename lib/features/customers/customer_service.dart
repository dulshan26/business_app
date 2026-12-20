import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:own/core/live_controller.dart';
import 'package:own/core/save.dart';
import 'package:own/features/customers/customer.dart';

/// Reads and writes customers.
class CustomerService {
  CustomerService({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _customers =>
      _db.collection('customers');

  /// Every customer, by name.
  Stream<List<Customer>> watchCustomers() =>
      _customers.snapshots().fromServer.map(
        (list) => [
          for (final doc in list.docs) Customer.fromMap(doc.id, doc.data()),
        ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase())),
      );

  /// The customer with this number, or null. Asks the server, never the
  /// browser's memory, so a known customer is not taken for a new one.
  Future<Customer?> findByPhone(String phone) async {
    final found = await _customers
        .where('phone', isEqualTo: phone)
        .limit(1)
        .get(const GetOptions(source: Source.server))
        .timeout(saveTimeout);
    if (found.docs.isEmpty) return null;
    final doc = found.docs.first;
    return Customer.fromMap(doc.id, doc.data());
  }

  /// An ID for a new customer. Make it once, before the first save.
  String newId() => _customers.doc().id;

  Future<void> saveCustomer(Customer customer) =>
      save(firestore: _db, (transaction) async {
        transaction.set(
          _customers.doc(customer.id),
          customer.toMap(),
          SetOptions(merge: true),
        );
      });

  /// Remembers that the customer with this number sent an order back. Web
  /// customers have no record here, and then there is nothing to mark.
  Future<void> markAsReturned(String phone) async {
    final customer = await findByPhone(phone);
    if (customer == null || customer.hasReturn) return;
    await save(firestore: _db, (transaction) async {
      transaction.update(_customers.doc(customer.id), {'hasReturn': true});
    });
  }

  Future<void> deleteCustomer(String customerId) =>
      save(firestore: _db, (transaction) async {
        transaction.delete(_customers.doc(customerId));
      });
}
