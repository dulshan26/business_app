import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:own/core/save.dart';

/// Answers each `runTransaction` with the next of [answers].
class _Firestore extends Fake implements FirebaseFirestore {
  _Firestore(this.answers);

  final List<Future<void> Function(Future<void> Function() steps)> answers;
  int calls = 0;

  @override
  Future<T> runTransaction<T>(
    TransactionHandler<T> transactionHandler, {
    Duration timeout = const Duration(seconds: 30),
    int maxAttempts = 5,
  }) async {
    late T result;
    await answers[calls++](() async {
      result = await transactionHandler(_Transaction());
    }).timeout(timeout);
    return result;
  }
}

class _Transaction extends Fake implements Transaction {}

FirebaseException _problem(String code) =>
    FirebaseException(plugin: 'cloud_firestore', code: code);

void main() {
  test('tries again when the connection drops for a moment', () async {
    final db = _Firestore([
      (_) => throw _problem('unavailable'),
      (steps) => steps(),
    ]);
    var saves = 0;

    final saving = save((_) async => saves++, firestore: db);
    expect(isSavingNow, isTrue);
    await saving;

    expect(saves, 1);
    expect(db.calls, 2);
    expect(isSavingNow, isFalse);
  });

  test('gives up after the time limit instead of hanging', () async {
    final db = _Firestore([(_) => Completer<void>().future]);

    await expectLater(
      save(
        (_) async {},
        firestore: db,
        timeout: const Duration(milliseconds: 50),
      ),
      throwsA(isA<SaveTimeout>()),
    );
    expect(isSavingNow, isFalse);
  });

  test('does not try again when the server refuses', () async {
    final db = _Firestore([(_) => throw _problem('permission-denied')]);

    await expectLater(
      save((_) async {}, firestore: db),
      throwsA(
        isA<FirebaseException>().having(
          errorText,
          'text',
          'This account is not allowed to do that.',
        ),
      ),
    );
    expect(db.calls, 1);
  });

  test('keeps the reason a step gave, even when it comes back wrapped', () {
    final db = _Firestore([
      (steps) => steps().catchError((_) => throw Exception('[object Object]')),
    ]);

    expect(
      save((_) async => throw StateError('Not enough stock.'), firestore: db),
      throwsA(isA<StateError>().having(errorText, 'text', 'Not enough stock.')),
    );
  });
}
