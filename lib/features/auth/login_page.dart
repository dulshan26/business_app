import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:own/core/busy.dart';
import 'package:own/core/save.dart';
import 'package:own/core/theme.dart';

/// Signs staff in. Firebase keeps them signed in on this device after that,
/// and AuthGate then shows the dashboard.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with BusyState {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    if (!_form.currentState!.validate()) return;
    await runBusy(() async {
      try {
        await FirebaseAuth.instance
            .signInWithEmailAndPassword(
              email: _email.text.trim(),
              password: _password.text,
            )
            .timeout(saveTimeout);
      } on FirebaseAuthException catch (error) {
        throw switch (error.code) {
          'invalid-credential' ||
          'user-not-found' ||
          'wrong-password' => StateError('The email or password is not right.'),
          'invalid-email' => StateError('That is not a full email address.'),
          'user-disabled' => StateError('This account has been turned off.'),
          'too-many-requests' => StateError(
            'Too many tries. Wait a few minutes and try again.',
          ),
          _ => error,
        };
      }
    }, failed: 'Could not sign in');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 400),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: AutofillGroup(
                  child: Form(
                    key: _form,
                    // A message goes away as soon as its field is right.
                    autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: Image.asset('asset/logo.jpg', height: 84),
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Text(
                          'Techtonic Admin',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.navy,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 24),
                        TextFormField(
                          controller: _email,
                          autofocus: true,
                          enabled: !isBusy,
                          keyboardType: TextInputType.emailAddress,
                          autofillHints: const [AutofillHints.username],
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(labelText: 'Email'),
                          validator: (text) => (text?.trim() ?? '').isEmpty
                              ? 'Enter your email'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: _password,
                          enabled: !isBusy,
                          obscureText: true,
                          autofillHints: const [AutofillHints.password],
                          textInputAction: TextInputAction.done,
                          onFieldSubmitted: (_) => _signIn(),
                          decoration: const InputDecoration(
                            labelText: 'Password',
                          ),
                          validator: (text) => (text ?? '').isEmpty
                              ? 'Enter your password'
                              : null,
                        ),
                        const SizedBox(height: 22),
                        BusyButton(
                          label: 'Sign in',
                          isBusy: isBusy,
                          onPressed: _signIn,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
