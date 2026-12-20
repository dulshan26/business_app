import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:own/features/customers/customer.dart';
import 'package:own/features/customers/customer_service.dart';

void main() {
  test('old placeholder words are read as empty', () {
    final customer = Customer.fromMap('1', {
      'name': 'Nimal',
      'phone': '0771234567',
      'phone2': 'No Phone 2',
      'address': 'No Address',
    });
    expect(customer.phone2, isEmpty);
    expect(customer.address, isEmpty);
  });

  test('markAsReturned finds the customer by number', () async {
    final db = FakeFirebaseFirestore();
    final service = CustomerService(firestore: db);
    await service.saveCustomer(
      const Customer(id: 'a', name: 'Nimal', phone: '0771234567'),
    );

    await service.markAsReturned('0771234567');
    await service.markAsReturned('0770000000'); // a web customer, not on file

    expect((await service.findByPhone('0771234567'))!.hasReturn, isTrue);
    expect((await db.collection('customers').get()).size, 1);
  });
}
