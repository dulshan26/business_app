import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/core/busy.dart';
import 'package:own/core/phone.dart';
import 'package:own/features/customers/customer.dart';
import 'package:own/features/customers/customer_form_page.dart';
import 'package:own/features/customers/customers_controller.dart';

/// The first step of a sale: asks for the customer's number, then opens their
/// details.
Future<void> showStartSaleDialog(BuildContext context) =>
    showDialog<void>(context: context, builder: (_) => const _StartSale());

class _StartSale extends StatefulWidget {
  const _StartSale();

  @override
  State<_StartSale> createState() => _StartSaleState();
}

class _StartSaleState extends State<_StartSale> with BusyState {
  final _phone = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    final phone = normalPhone(_phone.text);
    if (phone == null) {
      setState(() => _error = 'Enter a Sri Lankan number, like 0771234567');
      return;
    }
    Customer? customer;
    final isKnown = await runBusy(
      () async =>
          customer = await Get.find<CustomersController>().findByPhone(phone),
      failed: 'Could not look up the customer',
    );
    if (!isKnown || !mounted) return;
    Navigator.of(context).pop();
    CustomerFormPage.open(phone: phone, existing: customer);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Start a new sale'),
      content: SizedBox(
        width: 360,
        child: TextField(
          controller: _phone,
          autofocus: true,
          keyboardType: TextInputType.phone,
          inputFormatters: phoneFormatters,
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
          onSubmitted: (_) => _continue(),
          decoration: InputDecoration(
            labelText: 'Customer mobile number',
            hintText: '0771234567',
            errorText: _error,
            prefixIcon: const Icon(Icons.phone_outlined),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        BusyButton(label: 'Continue', isBusy: isBusy, onPressed: _continue),
      ],
    );
  }
}
