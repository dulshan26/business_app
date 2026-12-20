import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:own/app/app.dart';
import 'package:own/core/leave_warning.dart';
import 'package:own/core/save.dart';
import 'package:own/features/courier/curfox_api.dart';
import 'package:own/firebase_options.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `--dart-define=USE_EMULATORS=true` runs the app on made-up data on this
/// computer instead of the real shop. See README.md.
const _useEmulators = bool.fromEnvironment('USE_EMULATORS');

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final options = DefaultFirebaseOptions.currentPlatform;
  await Firebase.initializeApp(
    options: _useEmulators
        // Made-up names, so nothing can reach the real shop by mistake.
        ? options.copyWith(
            apiKey: 'demo',
            projectId: 'demo-retail',
            storageBucket: 'demo-retail.appspot.com',
          )
        : options,
  );
  if (_useEmulators) await _connectToEmulators();
  unawaited(_forgetSavedPassword());

  // Wait to know who is signed in, so the splash leads to the right page. The
  // limit only matters when the browser blocks its storage.
  await FirebaseAuth.instance.authStateChanges().first.timeout(
    const Duration(seconds: 5),
    onTimeout: () => null,
  );

  warnBeforeLeaving(() => isSavingNow);
  runApp(const AdminApp());
}

/// Older versions kept the password as plain text in the browser.
Future<void> _forgetSavedPassword() async {
  final saved = await SharedPreferences.getInstance();
  await saved.remove('email');
  await saved.remove('password');
}

Future<void> _connectToEmulators() async {
  const host = '127.0.0.1';
  FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
  FirebaseFunctions.instanceFor(
    region: CurfoxApi.region,
  ).useFunctionsEmulator(host, 5001);
  await FirebaseStorage.instance.useStorageEmulator(host, 9199);
  await FirebaseAuth.instance.useAuthEmulator(host, 9099);
  // At the next start, Firebase would look up a kept login before it knows
  // about the emulator, and then not use the emulator at all.
  if (kIsWeb) await FirebaseAuth.instance.setPersistence(Persistence.NONE);
}
