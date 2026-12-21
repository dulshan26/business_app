import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:own/core/parse.dart';
import 'package:own/core/phone.dart';
import 'package:own/features/orders/order_status.dart';

/// One order, stored in the `sales_new` collection.
class SalesOrder {
  final String id;
  final String customerPhone;
  final String? customerPhone2;
  final String? customerName;
  final String? customerAddress;
  final List<Map<String, dynamic>> items;
  final double totalAmount;
  final DateTime createdAt;
  final OrderStatus status;
  final String? note;
  final String? destinationCity;
  final String? destinationState;
  final String? courierStatus;
  final String? courierPartner;
  final String? trackingNumber;
  final double? courierCost;
  final DateTime? courierUpdatedAt;

  /// Set by storefront orders: 'Card' or 'COD', and 'Paid', 'Unpaid' or
  /// 'Chargeback'. Written only by the server.
  final String? paymentMethod;
  final String? paymentStatus;

  const SalesOrder({
    required this.id,
    required this.customerPhone,
    required this.items,
    required this.totalAmount,
    required this.createdAt,
    this.customerPhone2,
    this.customerName,
    this.customerAddress,
    this.destinationCity,
    this.destinationState,
    this.status = OrderStatus.pending,
    this.note,
    this.courierStatus,
    this.courierPartner,
    this.courierCost,
    this.trackingNumber,
    this.courierUpdatedAt,
    this.paymentMethod,
    this.paymentStatus,
  });

  bool get isPaid => paymentStatus == 'Paid';

  /// The customer's name, or their number when there is no name.
  String get title => customerName ?? customerPhone;

  /// Phone 2, or null when there is none or it is phone 1 again.
  String? get secondPhone {
    final second = customerPhone2;
    if (second == null || _phoneKey(second) == _phoneKey(customerPhone)) {
      return null;
    }
    return second;
  }

  /// Whether the name, a phone number, the tracking number or the order ID
  /// contains [query]. Spaces, dashes and +94 are ignored, so a number is
  /// found however it is typed.
  bool matches(String query) {
    final search = query.trim().toLowerCase();
    if ((customerName ?? '').toLowerCase().contains(search) ||
        id.toLowerCase().contains(search)) {
      return true;
    }
    final compact = _compact(search);
    if (compact.isEmpty) return false;
    final phone =
        normalPhone(compact) ??
        (compact.startsWith('+94') ? '0${compact.substring(3)}' : compact);
    return _compact(trackingNumber ?? '').toLowerCase().contains(compact) ||
        _phoneKey(customerPhone).contains(phone) ||
        _phoneKey(customerPhone2 ?? '').contains(phone);
  }

  /// The fields of a new order. The other functions and the Google Sheet read
  /// these names, so keep them as they are.
  Map<String, dynamic> toNewDocument() {
    return {
      'customerPhone': customerPhone,
      'customerName': customerName ?? '',
      'customerAddress': customerAddress ?? '',
      'customerPhone2': customerPhone2 ?? '',
      'destinationCity': destinationCity,
      'destinationState': destinationState,
      'items': items,
      'totalAmount': totalAmount,
      'createdAt': createdAt,
      'status': status.label,
      'note': note,
      'smsSent': false,
      'courierStatus': courierStatus ?? 'Pending',
      'courierPartner': courierPartner,
      'courierCost': courierCost,
      'trackingNumber': trackingNumber,
      'courierUpdatedAt': null,
    };
  }

  /// Never throws, so one damaged order cannot hide the whole list.
  factory SalesOrder.fromDocument(String id, Map<String, dynamic> data) {
    final city = _text(data['destinationCity']);
    return SalesOrder(
      id: id,
      customerPhone: _text(data['customerPhone']) ?? '',
      customerPhone2: _text(data['customerPhone2'] ?? data['custonerPhone2']),
      customerName: _text(data['customerName']),
      customerAddress: _text(data['customerAddress']),
      // Older versions of this app saved 'No City' for an empty city.
      destinationCity: city == 'No City' ? null : city,
      destinationState: _text(data['destinationState']),
      items: asMaps(data['items']),
      totalAmount: asDouble(data['totalAmount']),
      createdAt: asDate(data['createdAt']) ?? DateTime(1970),
      status: OrderStatus.of(_text(data['status']) ?? ''),
      note: _text(data['note']),
      courierStatus: _text(data['courierStatus']),
      courierPartner: _text(data['courierPartner'] ?? data['courierPatner']),
      courierCost: asDouble(data['courierCost']),
      trackingNumber: _text(data['trackingNumber']),
      courierUpdatedAt: asDate(
        data['courierUpdatedAt'] ?? data['courierUpdated'],
      ),
      paymentMethod: _text(data['paymentMethod']),
      paymentStatus: _text(data['paymentStatus']),
    );
  }

  factory SalesOrder.fromSnapshot(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) => SalesOrder.fromDocument(snapshot.id, snapshot.data() ?? const {});
}

/// The value as trimmed text, or null when there is none.
String? _text(dynamic value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? null : text;
}

/// [text] without spaces and dashes.
String _compact(String text) => text.replaceAll(RegExp(r'[\s-]'), '');

/// A number as 0771234567 when it is a phone number, so one number always
/// compares the same however it was saved.
String _phoneKey(String phone) => normalPhone(phone) ?? _compact(phone);
