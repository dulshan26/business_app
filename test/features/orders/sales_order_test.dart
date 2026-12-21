import 'package:flutter_test/flutter_test.dart';
import 'package:own/features/orders/sales_order.dart';

void main() {
  SalesOrder order({
    String phone = '0771234567',
    String? phone2,
    String? tracking,
    String? note,
  }) => SalesOrder(
    id: 'K7pQ2xY9',
    customerName: 'Nimal',
    customerPhone: phone,
    customerPhone2: phone2,
    trackingNumber: tracking,
    note: note,
    items: const [],
    totalAmount: 9000,
    createdAt: DateTime(2026, 12, 21),
  );

  test('finds an order by its tracking number, however it is typed', () {
    final sent = order(tracking: 'CA12345678');
    for (final typed in ['CA12345678', 'ca12345678', '12345678', 'CA 1234']) {
      expect(sent.matches(typed), isTrue, reason: typed);
    }
    expect(sent.matches('CA99'), isFalse);
    expect(order().matches('CA1234'), isFalse);
  });

  test('finds an order by either phone number, however it is typed', () {
    final both = order(phone2: '0711234567');
    for (final typed in [
      '0771234567',
      '077 123 4567',
      '+94 77 123 4567',
      '94771234567',
      '0711234567',
      '071-123-4567',
      '+94 71',
      '4567',
    ]) {
      expect(both.matches(typed), isTrue, reason: typed);
    }
    expect(both.matches('0751234567'), isFalse);
    expect(both.matches('Kamal'), isFalse);
  });

  test('a stored 94 number is found by its 0 number and back', () {
    expect(order(phone2: '94711234567').matches('0711234567'), isTrue);
    expect(order(phone: '+94771234567').matches('0771234567'), isTrue);
  });

  test('an empty search finds every order, a lone dash none', () {
    expect(order().matches(''), isTrue);
    expect(order().matches('  '), isTrue);
    expect(order().matches('-'), isFalse);
  });

  test('phone 2 is shown only when it is another number', () {
    expect(order().secondPhone, isNull);
    expect(order(phone2: '0771234567').secondPhone, isNull);
    expect(order(phone2: '+94 77 123 4567').secondPhone, isNull);
    expect(order(phone2: '0711234567').secondPhone, '0711234567');
  });

  test('reads phone 2 from the misspelled field of old orders', () {
    final old = SalesOrder.fromDocument('old', {
      'customerPhone': '0771234567',
      'custonerPhone2': '0711234567',
    });
    expect(old.secondPhone, '0711234567');
    final cleared = SalesOrder.fromDocument('old', {
      'customerPhone': '0771234567',
      'customerPhone2': '',
      'custonerPhone2': '0711234567',
    });
    expect(cleared.secondPhone, isNull);
  });

  test('a new order keeps its note', () {
    final saved = order(note: 'Call before delivery').toNewDocument();
    expect(saved['note'], 'Call before delivery');
    expect(
      SalesOrder.fromDocument('order-1', saved).note,
      'Call before delivery',
    );
    expect(SalesOrder.fromDocument('order-1', {'note': '  '}).note, isNull);
  });
}
