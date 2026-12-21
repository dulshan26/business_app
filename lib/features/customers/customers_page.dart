import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/core/confirm.dart';
import 'package:own/core/live_view.dart';
import 'package:own/core/loading.dart';
import 'package:own/core/search_field.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/customers/customer.dart';
import 'package:own/features/customers/customer_form_page.dart';
import 'package:own/features/customers/customers_controller.dart';

/// Every customer, with a tab for those who sent an order back.
class CustomersPage extends StatefulWidget {
  const CustomersPage({super.key});

  static void open() =>
      Get.to(() => const CustomersPage(), routeName: '/customers');

  @override
  State<CustomersPage> createState() => _CustomersPageState();
}

class _CustomersPageState extends State<CustomersPage> {
  final _customers = Get.find<CustomersController>();
  String _query = '';

  static List<Customer> _returned(List<Customer> customers) =>
      customers.where((customer) => customer.hasReturn).toList();

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Customers'),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(48),
            child: Obx(() {
              final found = _customers.search(_query);
              return TabBar(
                dividerColor: Colors.transparent,
                tabs: [
                  Tab(text: 'All (${found.length})'),
                  Tab(text: 'Returned (${_returned(found).length})'),
                ],
              );
            }),
          ),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: SearchField(
                    hint: 'Search name or phone',
                    onChanged: (text) => setState(() => _query = text),
                  ),
                ),
                Expanded(
                  child: LiveView(
                    controller: _customers,
                    builder: (_) {
                      final found = _customers.search(_query);
                      return TabBarView(
                        children: [
                          _CustomerList(found),
                          _CustomerList(_returned(found)),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CustomerList extends StatelessWidget {
  final List<Customer> customers;

  const _CustomerList(this.customers);

  Future<void> _delete(BuildContext context, Customer customer) async {
    final sure = await confirm(
      context,
      title: 'Delete this customer?',
      message: '${customer.name} is removed from the list. Their orders stay.',
      action: 'Delete',
    );
    if (sure) await Get.find<CustomersController>().delete(customer);
  }

  @override
  Widget build(BuildContext context) {
    if (customers.isEmpty) {
      return const EmptyMessage(
        icon: Icons.people_outline_rounded,
        message: 'No customers here',
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 24),
      itemCount: customers.length,
      separatorBuilder: (_, _) => const SizedBox(height: 6),
      itemBuilder: (context, index) {
        final customer = customers[index];
        return Card(
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: customer.hasReturn
                  ? const Color(0xFFFBE0E0)
                  : const Color(0xFFEAF2FF),
              foregroundColor: customer.hasReturn
                  ? AppColors.red
                  : AppColors.navy,
              child: Text(
                customer.name.isEmpty ? '?' : customer.name[0].toUpperCase(),
              ),
            ),
            title: Text(
              customer.name,
              style: const TextStyle(
                color: AppColors.navy,
                fontWeight: FontWeight.w700,
              ),
            ),
            subtitle: Text(
              [
                customer.phone,
                if (customer.phone2.isNotEmpty &&
                    customer.phone2 != customer.phone)
                  customer.phone2,
                if (customer.hasReturn) 'sent an order back',
              ].join(' · '),
            ),
            trailing: IconButton(
              tooltip: 'Delete customer',
              icon: const Icon(Icons.delete_outline, color: AppColors.red),
              onPressed: () => _delete(context, customer),
            ),
            onTap: () => CustomerFormPage.open(
              phone: customer.phone,
              existing: customer,
            ),
          ),
        );
      },
    );
  }
}
