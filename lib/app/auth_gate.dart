import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:own/app/store_data.dart';
import 'package:own/features/auth/login_page.dart';
import 'package:own/features/dashboard/dashboard_page.dart';

/// The login page, or the dashboard once someone is signed in.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  String? _userId;
  late final StreamSubscription<User?> _changes;

  @override
  void initState() {
    super.initState();
    _userId = FirebaseAuth.instance.currentUser?.uid;
    if (_userId != null) openStoreData();
    _changes = FirebaseAuth.instance.authStateChanges().listen(_onChange);
  }

  @override
  void dispose() {
    _changes.cancel();
    super.dispose();
  }

  void _onChange(User? user) {
    if (user?.uid == _userId) return;
    // Back to this page first, so no open page loses its data.
    Get.until((route) => route.isFirst);
    setState(() {
      if (_userId != null) closeStoreData();
      if (user != null) openStoreData();
      _userId = user?.uid;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      child: _userId == null
          ? const LoginPage()
          : DashboardPage(key: ValueKey(_userId)),
    );
  }
}
