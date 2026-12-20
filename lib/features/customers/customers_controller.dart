import 'package:get/get.dart';
import 'package:own/core/background_save.dart';
import 'package:own/core/live_controller.dart';
import 'package:own/features/customers/customer.dart';
import 'package:own/features/customers/customer_service.dart';

/// The live customer list, and what staff can do to a customer.
class CustomersController extends LiveController<List<Customer>> {
  CustomersController({CustomerService? service})
    : service = service ?? CustomerService(),
      super(const []);

  final CustomerService service;

  @override
  Stream<List<Customer>> watch() => service.watchCustomers();

  List<Customer> search(String query) =>
      value.where((customer) => customer.matches(query)).toList();

  /// The customer with this number, or null when they are new. Asks the server
  /// before calling anyone new, so nobody is registered twice.
  Future<Customer?> findByPhone(String phone) async =>
      value.firstWhereOrNull((customer) => customer.phone == phone) ??
      await service.findByPhone(phone);

  Future<void> saveCustomer(Customer customer) => saveInBackground(
    () => service.saveCustomer(customer),
    saving: 'Saving customer…',
    saved: 'Customer saved',
    failed: '${customer.name} not saved',
  );

  Future<void> delete(Customer customer) => saveInBackground(
    () => service.deleteCustomer(customer.id),
    saving: 'Deleting customer…',
    saved: 'Customer deleted',
    failed: '${customer.name} not deleted',
  );
}
