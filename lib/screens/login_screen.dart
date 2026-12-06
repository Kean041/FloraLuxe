import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../models/flora_models.dart';
import '../widgets/common_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    required this.error,
    required this.onDemoSignIn,
    required this.onSignIn,
    required this.onCreateAccount,
    super.key,
  });

  final String? error;
  final ValueChanged<DemoAccount> onDemoSignIn;
  final Future<void> Function(String email, String password) onSignIn;
  final Future<void> Function(String name, String email, String password)
  onCreateAccount;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isSigningIn = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: floraCream,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 430),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 30, 22, 26),
              child: Column(
                children: [
                  const SizedBox(height: 48),
                  Image.asset(
                    'assets/images/floraluxe_logo.jpg',
                    width: 240,
                    height: 140,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    errorBuilder: (_, _, _) => const FlowerMark(size: 72),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'Welcome back',
                    style: TextStyle(
                      color: floraInk,
                      fontFamily: 'Georgia',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 15),
                  FloraInputField(
                    controller: _email,
                    label: 'Email',
                    icon: Icons.mail_outline,
                    keyboardType: TextInputType.emailAddress,
                    textAlign: TextAlign.start,
                  ),
                  const SizedBox(height: 9),
                  FloraInputField(
                    controller: _password,
                    label: 'Password',
                    icon: Icons.lock_outline,
                    obscureText: true,
                    textAlign: TextAlign.start,
                  ),
                  if (widget.error != null) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        widget.error!,
                        style: const TextStyle(color: floraRose),
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FloraActionButton(
                    label: _isSigningIn ? 'Signing in...' : 'Log In',
                    onPressed: _isSigningIn ? null : _signIn,
                  ),
                  const SizedBox(height: 9),
                  SizedBox(
                    width: double.infinity,
                    height: 45,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: floraRosePale,
                        foregroundColor: floraInk,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(13),
                        ),
                      ),
                      onPressed: _showRegistration,
                      child: const Text(
                        'Create Account',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _showForgotPassword,
                    child: const Text(
                      'Forgot password?',
                      style: TextStyle(color: floraMuted),
                    ),
                  ),
                  TextButton(
                    onPressed: _showDemoAccounts,
                    child: const Text(
                      'Demo accounts',
                      style: TextStyle(color: floraMuted, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _signIn() async {
    setState(() => _isSigningIn = true);
    try {
      await widget.onSignIn(_email.text.trim(), _password.text);
    } finally {
      if (mounted) setState(() => _isSigningIn = false);
    }
  }

  void _showDemoAccounts() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: floraPlumLight,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(18),
              child: Text(
                'Choose a demo account',
                style: TextStyle(
                  color: floraInk,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            ...demoAccounts.map(
              (account) => ListTile(
                leading: const Icon(
                  Icons.account_circle_outlined,
                  color: floraRose,
                ),
                title: Text('${account.name} demo'),
                subtitle: Text(account.email),
                onTap: () {
                  Navigator.pop(context);
                  widget.onDemoSignIn(account);
                },
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 4, 20, 18),
              child: Text(
                'Password for each account: flora123',
                style: TextStyle(color: floraMuted),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showForgotPassword() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: floraPlumLight,
        title: const Text('Password recovery'),
        content: const Text(
          'Password recovery will be available when account services are connected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _showRegistration() {
    showDialog<void>(
      context: context,
      builder: (context) =>
          _RegistrationDialog(onCreateAccount: widget.onCreateAccount),
    );
  }
}

class _RegistrationDialog extends StatefulWidget {
  const _RegistrationDialog({required this.onCreateAccount});

  final Future<void> Function(String name, String email, String password)
  onCreateAccount;

  @override
  State<_RegistrationDialog> createState() => _RegistrationDialogState();
}

class _RegistrationDialogState extends State<_RegistrationDialog> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: floraPlumLight,
      title: const Text('Create Account'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloraInputField(
            controller: _name,
            label: 'Name',
            icon: Icons.person_outline,
          ),
          const SizedBox(height: 10),
          FloraInputField(
            controller: _email,
            label: 'Email',
            icon: Icons.mail_outline,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: 10),
          FloraInputField(
            controller: _password,
            label: 'Password',
            icon: Icons.lock_outline,
            obscureText: true,
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: const TextStyle(color: floraRose)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isSubmitting
              ? null
              : () async {
                  final name = _name.text.trim();
                  final email = _email.text.trim().toLowerCase();
                  final password = _password.text;
                  if (name.isEmpty ||
                      !email.contains('@') ||
                      password.length < 6) {
                    setState(
                      () => _error = 'Enter your name, a valid email, and a password of 6+ characters.',
                    );
                    return;
                  }
                  setState(() => _isSubmitting = true);
                  try {
                    await widget.onCreateAccount(name, email, password);
                    if (context.mounted) Navigator.pop(context);
                  } on FirebaseAuthException catch (error) {
                    if (mounted) setState(() => _error = _authError(error));
                  } on FirebaseException catch (error) {
                    if (mounted) {
                      setState(
                        () => _error =
                            error.message ??
                            'Firebase request failed (${error.code}).',
                      );
                    }
                  } on StateError catch (error) {
                    if (mounted) {
                      setState(() => _error = error.message.toString());
                    }
                  } finally {
                    if (mounted) setState(() => _isSubmitting = false);
                  }
                },
          child: Text(_isSubmitting ? 'Creating...' : 'Create'),
        ),
      ],
    );
  }

  String _authError(FirebaseAuthException error) {
    return switch (error.code) {
      'email-already-in-use' => 'An account already uses that email.',
      'weak-password' => 'Choose a stronger password.',
      'invalid-email' => 'Enter a valid email address.',
      _ => error.message ?? 'Firebase Authentication failed (${error.code}).',
    };
  }
}
