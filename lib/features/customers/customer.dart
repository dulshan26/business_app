/// One customer, stored in the `customers` collection.
class Customer {
  final String id;
  final String name;
  final String phone;
  final String phone2;
  final String address;

  /// Sent an order back before. Their form shows a red warning.
  final bool hasReturn;

  const Customer({
    required this.id,
    required this.name,
    required this.phone,
    this.phone2 = '',
    this.address = '',
    this.hasReturn = false,
  });

  Map<String, dynamic> toMap() => {
    'name': name,
    'phone': phone,
    'phone2': phone2,
    'address': address,
    'hasReturn': hasReturn,
  };

  factory Customer.fromMap(String id, Map<String, dynamic> map) {
    // Older versions of this app saved these words for an empty field.
    String text(String key, String emptyWord) {
      final value = map[key]?.toString().trim() ?? '';
      return value == emptyWord ? '' : value;
    }

    return Customer(
      id: id,
      name: text('name', 'No Name'),
      phone: text('phone', 'No Phone'),
      phone2: text('phone2', 'No Phone 2'),
      address: text('address', 'No Address'),
      hasReturn: map['hasReturn'] == true,
    );
  }

  /// Whether the name or a phone number contains [query].
  bool matches(String query) {
    final search = query.trim().toLowerCase();
    return name.toLowerCase().contains(search) ||
        phone.contains(search) ||
        phone2.contains(search);
  }

  @override
  bool operator ==(Object other) =>
      other is Customer && _values == other._values;

  @override
  int get hashCode => _values.hashCode;

  (String, String, String, String, String, bool) get _values =>
      (id, name, phone, phone2, address, hasReturn);
}
