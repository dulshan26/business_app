import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/core/money.dart';
import 'package:own/core/notice.dart';
import 'package:own/core/parse.dart';
import 'package:own/core/phone.dart';
import 'package:own/core/save.dart';
import 'package:own/core/theme.dart';
import 'package:own/features/courier/curfox_api.dart';
import 'package:own/features/orders/item_selection.dart';
import 'package:own/features/orders/orders_controller.dart';
import 'package:own/features/orders/sales_order.dart';
import 'package:own/features/sales/pick_item.dart';

/// Edits an order. Saving closes the page at once, stores only what was
/// changed, and reports the result over whatever page is open by then.
class OrderEditPage extends StatefulWidget {
  final SalesOrder order;

  const OrderEditPage({super.key, required this.order});

  static void open(SalesOrder order) =>
      Get.to(() => OrderEditPage(order: order), routeName: '/orders/edit');

  @override
  State<OrderEditPage> createState() => _OrderEditPageState();
}

class _OrderEditPageState extends State<OrderEditPage> {
  late final _name = _field(widget.order.customerName);
  late final _phone = _field(widget.order.customerPhone);
  late final _phone2 = _field(widget.order.customerPhone2);
  late final _address = _field(widget.order.customerAddress);
  late final _note = _field(widget.order.note);
  late final _tracking = _field(widget.order.trackingNumber);
  late final _total = _field(widget.order.totalAmount.toStringAsFixed(2));
  late final _items = [
    for (final item in widget.order.items) {...item},
  ];

  bool _itemsChanged = false;

  /// The newly chosen city, or null while the old one stays.
  Map<String, dynamic>? _newCity;

  TextEditingController _field(String? text) =>
      TextEditingController(text: text ?? '');

  @override
  void dispose() {
    for (final field in [
      _name,
      _phone,
      _phone2,
      _address,
      _note,
      _tracking,
      _total,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  void _changeItems(VoidCallback change) {
    setState(() {
      change();
      _itemsChanged = true;
    });
    final total = _items.fold(
      0.0,
      (sum, item) => sum + asDouble(item['price']) * asInt(item['quantity']),
    );
    _total.text = total.toStringAsFixed(2);
  }

  Future<void> _addItem() async {
    final line = await showStockPicker(context);
    if (line == null || !mounted) return;
    final same = _items.where(
      (item) =>
          item['id'] == line.productId &&
          item['optionName'] == line.optionName &&
          item['variantName'] == line.variantName,
    );
    _changeItems(() {
      if (same.isEmpty) {
        _items.add(line.toItem());
      } else {
        same.first['quantity'] = asInt(same.first['quantity']) + 1;
      }
    });
  }

  /// Only what was edited here, so saving never undoes a courier booking or
  /// another change made since the page was opened. Null when the total is not
  /// a number.
  Map<String, dynamic>? _changes() {
    final order = widget.order;
    final total = double.tryParse(_total.text.trim());
    if (total == null || total < 0) return null;

    final changes = <String, dynamic>{};
    void compare(String field, String? before, TextEditingController after) {
      final text = after.text.trim();
      if (text != (before ?? '')) changes[field] = text;
    }

    compare('customerName', order.customerName, _name);
    compare('customerPhone', order.customerPhone, _phone);
    compare('customerPhone2', order.customerPhone2, _phone2);
    compare('customerAddress', order.customerAddress, _address);
    compare('note', order.note, _note);
    compare('trackingNumber', order.trackingNumber, _tracking);
    if (changes.containsKey('trackingNumber')) {
      if (_tracking.text.trim().isEmpty) changes['trackingNumber'] = null;
      // Another parcel: its status starts again.
      changes['courierStatus'] = 'Pending';
    }
    if (total != order.totalAmount) changes['totalAmount'] = total;
    if (_itemsChanged) changes['items'] = _items;
    final city = _newCity;
    if (city != null) {
      changes['destinationCity'] = city['name'];
      changes['destinationCityId'] = int.tryParse('${city['id']}');
      changes['destinationState'] = city['state_name'];
    }
    return changes;
  }

  /// Writes an edited number as 0771234567. False when it is not a number. One
  /// that was not edited stays, so an old mistake never stops another change.
  bool _tidyPhone(
    TextEditingController field,
    String? before, {
    bool isOptional = false,
  }) {
    final entered = field.text.trim();
    if (entered == (before ?? '') || (isOptional && entered.isEmpty)) {
      return true;
    }
    final phone = normalPhone(entered);
    if (phone != null) field.text = phone;
    return phone != null;
  }

  void _save() {
    final order = widget.order;
    if (!_tidyPhone(_phone, order.customerPhone) ||
        !_tidyPhone(_phone2, order.customerPhone2, isOptional: true)) {
      showNotice(
        'Check the phone number',
        message: 'Write it like 0771234567.',
        kind: NoticeKind.warning,
      );
      return;
    }
    final changes = _changes();
    if (changes == null) {
      showNotice('Enter the total amount', kind: NoticeKind.warning);
      return;
    }
    Navigator.of(context).pop();
    if (changes.isEmpty) return;
    Get.find<OrdersController>().saveChanges(order, changes);
  }

  @override
  Widget build(BuildContext context) {
    const gap = SizedBox(height: 12);
    return Scaffold(
      appBar: AppBar(title: const Text('Edit order')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _Heading('Customer'),
                _text(_name, 'Name', Icons.person_outline),
                gap,
                _text(_phone, 'Phone 1', Icons.phone_outlined, isPhone: true),
                gap,
                _text(_phone2, 'Phone 2', Icons.phone_outlined, isPhone: true),
                gap,
                _text(_address, 'Address', Icons.home_outlined, maxLines: 2),
                gap,
                _text(_note, 'Note', Icons.notes_rounded, maxLines: 3),
                const SizedBox(height: 24),
                const _Heading('Courier'),
                _CityField(
                  initialCity: widget.order.destinationCity,
                  onPicked: (city) => _newCity = city,
                ),
                gap,
                _text(_tracking, 'Tracking number', Icons.qr_code_rounded),
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                  child: Text(
                    'Courier status: ${widget.order.courierStatus ?? 'Pending'}',
                    style: const TextStyle(color: AppColors.body),
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const _Heading('Items'),
                    TextButton.icon(
                      onPressed: _addItem,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Add item'),
                    ),
                  ],
                ),
                if (_items.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'No items in this order.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.muted),
                    ),
                  ),
                for (final item in _items) _itemCard(item),
                const SizedBox(height: 20),
                TextField(
                  controller: _total,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Total amount',
                    prefixText: 'Rs. ',
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _save,
                  child: const Text('Save changes'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _text(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool isPhone = false,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      keyboardType: isPhone ? TextInputType.phone : null,
      inputFormatters: isPhone ? phoneFormatters : null,
      maxLines: maxLines,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
    );
  }

  Widget _itemCard(Map<String, dynamic> item) {
    final price = asDouble(item['price']);
    final quantity = asInt(item['quantity']);
    final selection = itemSelectionLabel(item);
    return Card(
      key: ObjectKey(item),
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 4, 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item['name']?.toString() ?? 'Unknown item',
                    style: const TextStyle(
                      color: AppColors.navy,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (selection.isNotEmpty)
                    Text(
                      selection,
                      style: const TextStyle(color: AppColors.body),
                    ),
                  Text(
                    '${money(price)} × $quantity = ${money(price * quantity)}',
                    style: const TextStyle(color: AppColors.body, fontSize: 13),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'One less',
              icon: const Icon(Icons.remove_circle_outline),
              onPressed: quantity <= 1
                  ? null
                  : () => _changeItems(() => item['quantity'] = quantity - 1),
            ),
            Text(
              '$quantity',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            IconButton(
              tooltip: 'One more',
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () =>
                  _changeItems(() => item['quantity'] = quantity + 1),
            ),
            IconButton(
              tooltip: 'Remove item',
              icon: const Icon(Icons.delete_outline, color: AppColors.red),
              onPressed: () => _changeItems(
                () => _items.removeWhere((other) => identical(other, item)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  final String text;

  const _Heading(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.navy,
          fontSize: 16,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

/// Finds one of the courier's cities while typing.
class _CityField extends StatefulWidget {
  final String? initialCity;
  final ValueChanged<Map<String, dynamic>> onPicked;

  const _CityField({required this.initialCity, required this.onPicked});

  @override
  State<_CityField> createState() => _CityFieldState();
}

class _CityFieldState extends State<_CityField> {
  List<Map<String, dynamic>> _cities = const [];
  String? _helper = "Loading the courier's cities…";

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    String? helper;
    try {
      _cities = await CurfoxApi.cities();
    } catch (error) {
      helper = 'Could not load the cities. ${errorText(error)}';
    }
    if (mounted) setState(() => _helper = helper);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, size) => Autocomplete<Map<String, dynamic>>(
        initialValue: TextEditingValue(text: widget.initialCity ?? ''),
        displayStringForOption: (city) => '${city['name']}',
        optionsBuilder: (typed) {
          final search = typed.text.trim().toLowerCase();
          if (search.isEmpty) return const [];
          return _cities
              .where((city) => '${city['name']}'.toLowerCase().contains(search))
              .take(15);
        },
        onSelected: widget.onPicked,
        fieldViewBuilder: (context, controller, focusNode, _) => TextField(
          controller: controller,
          focusNode: focusNode,
          decoration: InputDecoration(
            labelText: 'Destination city',
            helperText: _helper,
            helperMaxLines: 3,
            prefixIcon: const Icon(Icons.location_city_rounded),
          ),
        ),
        optionsViewBuilder: (context, onSelected, cities) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(12),
            clipBehavior: Clip.antiAlias,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: 260,
                maxWidth: size.maxWidth,
              ),
              child: ListView(
                shrinkWrap: true,
                padding: EdgeInsets.zero,
                children: [
                  for (final city in cities)
                    ListTile(
                      dense: true,
                      title: Text('${city['name']}'),
                      subtitle: Text('${city['state_name']}'),
                      onTap: () => onSelected(city),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
