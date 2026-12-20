import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:own/core/background_save.dart';
import 'package:own/core/notice.dart';

void main() {
  tearDown(() => notices.value = const []);

  Future<void> pumpApp(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      builder: (context, page) => NoticeHost(child: page!),
      home: const Scaffold(body: Text('The page')),
    ),
  );

  testWidgets('a notice closes by itself', (tester) async {
    await pumpApp(tester);
    showNotice('Saved', kind: NoticeKind.success);
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsNothing);
  });

  testWidgets('two notices stand below each other', (tester) async {
    await pumpApp(tester);
    showNotice('One', id: 1);
    showNotice('Two', id: 2);
    await tester.pumpAndSettle();

    expect(
      tester.getTopLeft(find.text('Two')).dy,
      greaterThan(tester.getBottomLeft(find.text('One')).dy),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
  });

  testWidgets('a failed save stays until "Try again" works', (tester) async {
    await pumpApp(tester);
    var tries = 0;
    final firstTry = saveInBackground(
      () async {
        await Future<void>.delayed(const Duration(seconds: 1));
        if (++tries == 1) throw StateError('Not enough stock.');
      },
      saving: 'Saving…',
      saved: 'Saved',
      failed: 'Not saved',
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Saving…'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(await firstTry, isFalse);
    await tester.pump(const Duration(minutes: 5));
    expect(find.text('Saving…'), findsNothing);
    expect(find.text('Not saved'), findsOneWidget);
    expect(find.text('Not enough stock.'), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Saving…'), findsOneWidget);
    expect(find.text('Not saved'), findsNothing);

    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Saved'), findsOneWidget);
    expect(tries, 2);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(notices.value, isEmpty);
  });
}
