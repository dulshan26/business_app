import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/core/notice.dart';
import 'package:own/core/phone.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/customers/customer.dart';
import 'package:own/features/customers/customers_controller.dart';
import 'package:own/features/sales/new_sale_page.dart';

/// Edits a customer, or registers a new one when [existing] is null. Saving
/// never blocks: the next page opens while the details are stored.
class CustomerFormPage extends StatefulWidget {
  final String phone;
  final Customer? existing;

  const CustomerFormPage({super.key, required this.phone, this.existing});

  static void open({required String phone, Customer? existing}) => Get.to(
    () => CustomerFormPage(phone: phone, existing: existing),
    routeName: '/customers/edit',
  );

  @override
  State<CustomerFormPage> createState() => _CustomerFormPageState();
}

class _CustomerFormPageState extends State<CustomerFormPage> {
  final _customers = Get.find<CustomersController>();
  late final String _id = widget.existing?.id ?? _customers.service.newId();
  late final _name = TextEditingController(text: widget.existing?.name);
  late final _phone2 = TextEditingController(text: widget.existing?.phone2);
  late final _address = TextEditingController(text: widget.existing?.address);

  @override
  void dispose() {
    _name.dispose();
    _phone2.dispose();
    _address.dispose();
    super.dispose();
  }

  /// Saves the form and returns the customer, or null when something in it must
  /// be corrected first.
  Customer? _save() {
    final phone2 = _phone2.text.trim().isEmpty ? '' : normalPhone(_phone2.text);
    if (phone2 == null) {
      showNotice(
        'Check the second phone number',
        message: 'Write it like 0771234567, or leave it empty.',
        kind: NoticeKind.warning,
      );
      return null;
    }
    final customer = Customer(
      id: _id,
      name: _name.text.trim(),
      phone: widget.phone,
      phone2: phone2,
      address: _address.text.trim(),
      hasReturn: widget.existing?.hasReturn ?? false,
    );
    if (customer.name.isEmpty) {
      showNotice("Enter the customer's name", kind: NoticeKind.warning);
      return null;
    }
    if (customer != widget.existing) _customers.saveCustomer(customer);
    return customer;
  }

  void _saveAndClose() {
    if (_save() != null) Navigator.of(context).pop();
  }

  void _saveAndSell() {
    final customer = _save();
    if (customer != null) NewSalePage.openInstead(customer);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 14);
    final hasReturn = widget.existing?.hasReturn ?? false;
    return Scaffold(
      backgroundColor: hasReturn ? const Color(0xFFFDEDED) : null,
      appBar: AppBar(
        title: Text(
          widget.existing == null ? 'Register customer' : 'Edit customer',
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (hasReturn) ...[const _ReturnWarning(), gap],
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.phone_outlined),
                    title: const Text('Phone'),
                    subtitle: Text(
                      widget.phone,
                      style: const TextStyle(
                        color: AppColors.navy,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
                gap,
                TextField(
                  controller: _name,
                  autofocus: widget.existing == null,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Full name'),
                ),
                gap,
                TextField(
                  controller: _phone2,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  inputFormatters: phoneFormatters,
                  decoration: const InputDecoration(
                    labelText: 'Second phone (optional)',
                  ),
                ),
                gap,
                TextField(
                  controller: _address,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: 'Address'),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _saveAndClose,
                        child: const Text('Save only'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: _saveAndSell,
                        child: const Text('Next: add items'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReturnWarning extends StatelessWidget {
  const _ReturnWarning();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.red,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: Colors.white),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'This customer has sent an order back before.',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
