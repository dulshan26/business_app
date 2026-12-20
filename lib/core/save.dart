import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

/// The longest a save may take before the user is told it did not finish.
const saveTimeout = Duration(seconds: 20);

int _running = 0;

/// Whether something is being saved right now.
bool get isSavingNow => _running > 0;

/// Saves to Firestore. Either everything in [steps] is stored, or nothing is
/// and this throws, within [timeout].
///
/// Use it for every write. A plain `update`, `set` or `add` waits for ever
/// while the connection is down, and the page looks stuck.
///
/// The server's answer can get lost after it has saved, and the user then
/// presses Save again. So [steps] must be safe to repeat: write to an ID made
/// before the first try, never to a new one.
Future<void> save(
  Future<void> Function(Transaction transaction) steps, {
  FirebaseFirestore? firestore,
  Duration timeout = saveTimeout,
}) async {
  final db = firestore ?? FirebaseFirestore.instance;
  final watch = Stopwatch()..start();

  _running++;
  try {
    while (true) {
      Object? stepError;
      try {
        await db.runTransaction((transaction) async {
          stepError = null;
          try {
            await steps(transaction);
          } catch (error) {
            stepError = error;
            rethrow;
          }
        }, timeout: timeout - watch.elapsed);
        return;
      } on TimeoutException {
        throw const SaveTimeout();
      } catch (error) {
        // On the web, an error thrown in [steps] comes back without its
        // message.
        final reason = stepError ?? error;
        const pause = Duration(seconds: 1);
        final hasTime = watch.elapsed + pause * 2 < timeout;
        if (!_isPassing(reason) || !hasTime) throw reason;
        await Future<void>.delayed(pause);
      }
    }
  } finally {
    _running--;
  }
}

/// A connection that dropped, or someone else saving at the same moment.
bool _isPassing(Object error) =>
    error is FirebaseException &&
    const {'unavailable', 'aborted'}.contains(error.code);

/// The server did not answer, so the save may or may not have gone through.
class SaveTimeout implements Exception {
  const SaveTimeout();

  @override
  String toString() =>
      'The server did not answer. Check the internet connection and save '
      'again. It will not be saved twice.';
}

/// What went wrong, in words for the person using the app.
String errorText(Object error) {
  if (error is TimeoutException) {
    return 'The server did not answer. Check the internet connection and try '
        'again.';
  }
  if (error is FirebaseException) {
    return switch (error.code) {
      'unavailable' || 'deadline-exceeded' || 'network-request-failed' =>
        'No connection to the server. Check the internet connection and try '
            'again.',
      'permission-denied' ||
      'unauthenticated' => 'This account is not allowed to do that.',
      'not-found' => 'It no longer exists. Someone may have deleted it.',
      'aborted' || 'failed-precondition' =>
        'Someone else changed it at the same moment. Please try again.',
      _ => error.message ?? error.code,
    };
  }
  if (error is StateError) return error.message;
  return error.toString().replaceFirst('Exception: ', '');
}
