import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:own/features/customers/customer_form_page.dart';

import '../../fake_store.dart';

void main() {
  testWidgets('keeps every digit of a pasted second phone', (tester) async {
    final db = await openFakeStore();
    await openPage(tester, const CustomerFormPage(phone: '0771234567'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Full name'),
      'Nimal',
    );
    final phone2 = find.widgetWithText(TextField, 'Second phone (optional)');

    await tester.enterText(phone2, '9471123456'); // one digit short
    await tester.tap(find.text('Save only'));
    await wait(tester);
    expect(find.text('Check the second phone number'), findsOneWidget);
    expect((await db.collection('customers').get()).size, 0);

    await tester.enterText(phone2, '+94 71 123 4567');
    await tester.tap(find.text('Save only'));
    await wait(tester);
    expect(find.text('First page'), findsOneWidget);
    final saved = (await db.collection('customers').get()).docs.single.data();
    expect(saved['phone'], '0771234567');
    expect(saved['phone2'], '0711234567');
    await letNoticesClose(tester);
  });
}
