import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../models/flora_models.dart';
import '../widgets/common_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    required this.onReset,
    required this.onSignIn,
    required this.onCreateAccount,
    super.key,
  });

  final Future<String> Function(String) onReset;
  final Future<String?> Function(String email, String password) onSignIn;
  final Future<void> Function(
    String name,
    String email,
    String password,
    String phone,
    bool requestRider,
  )
  onCreateAccount;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _isSigningIn = false;
  bool _hidden = true;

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
      body: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/cover.jpg',
              cacheWidth: 900,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -.35),
            ),
          ),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, .28, .58, 1],
                  colors: [
                    Color(0x6621161D),
                    Color(0xD921161D),
                    floraCream,
                    floraCream,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(22, 30, 22, 26),
                  child: Column(
                    children: [
                      const Brand(),
                      const SizedBox(height: 26),
                      Text(
                        'Welcome!',
                        style: displayStyle.copyWith(fontSize: 34),
                      ),
                      const SizedBox(height: 7),
                      const Text(
                        'Sign in to your FloraLuxe account',
                        style: TextStyle(color: floraMuted),
                      ),
                      const SizedBox(height: 24),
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
                        obscureText: _hidden,
                        suffix: IconButton(
                          onPressed: () => setState(() => _hidden = !_hidden),
                          tooltip: _hidden ? 'Show password' : 'Hide password',
                          icon: Icon(
                            _hidden
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                        ),
                        textAlign: TextAlign.start,
                      ),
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
                          onPressed: _isSigningIn ? null : _showRegistration,
                          child: const Text(
                            'Create Account',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _isSigningIn ? null : _showForgotPassword,
                        child: const Text(
                          'Forgot password?',
                          style: TextStyle(color: floraMuted),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _signIn() async {
    setState(() => _isSigningIn = true);
    try {
      final error = await widget.onSignIn(_email.text.trim(), _password.text);
      if (mounted && error != null) {
        await showFloraError(context, error);
      }
    } finally {
      if (mounted) setState(() => _isSigningIn = false);
    }
  }

  Future<void> _showForgotPassword() async {
    var email = _email.text.trim();
    final send = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset password'),
        scrollable: true,
        content: TextFormField(
          initialValue: email,
          keyboardType: TextInputType.emailAddress,
          onChanged: (value) => email = value.trim(),
          decoration: fieldDecoration('Email', Icons.mail_outline),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Send reset link'),
          ),
        ],
      ),
    );
    if (!mounted || send != true) return;
    setState(() => _isSigningIn = true);
    try {
      final result = await widget.onReset(email.toLowerCase());
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(result)));
      }
    } finally {
      if (mounted) setState(() => _isSigningIn = false);
    }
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

  final Future<void> Function(
    String name,
    String email,
    String password,
    String phone,
    bool requestRider,
  )
  onCreateAccount;

  @override
  State<_RegistrationDialog> createState() => _RegistrationDialogState();
}

class _RegistrationDialogState extends State<_RegistrationDialog> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _phone = TextEditingController();
  final _confirm = TextEditingController();
  bool _hidden = true;
  bool _isSubmitting = false;
  bool _requestRider = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _confirm.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: floraPlumLight,
      title: const Text('Create Account'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
      constraints: const BoxConstraints(maxWidth: 460),
      contentPadding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FloraInputField(
              controller: _name,
              label: 'Full name',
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
              controller: _phone,
              label: 'Mobile number',
              keyboardType: TextInputType.phone,
              icon: Icons.phone_outlined,
            ),
            const SizedBox(height: 10),
            FloraInputField(
              controller: _password,
              label: 'Password',
              icon: Icons.lock_outline,
              obscureText: _hidden,
              suffix: IconButton(
                tooltip: _hidden ? 'Show passwords' : 'Hide passwords',
                onPressed: () => setState(() => _hidden = !_hidden),
                icon: Icon(
                  _hidden
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              ),
            ),
            const SizedBox(height: 10),
            FloraInputField(
              controller: _confirm,
              label: 'Confirm password',
              obscureText: _hidden,
              icon: Icons.lock_outline,
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _requestRider,
              onChanged: _isSubmitting
                  ? null
                  : (value) => setState(() => _requestRider = value ?? false),
              title: const Text('Request rider access'),
              subtitle: _requestRider
                  ? const Text(
                      'You can shop while waiting for florist approval. Sign in again after approval to see deliveries.',
                    )
                  : null,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _isSubmitting
              ? null
              : () async {
                  final name = _name.text.trim();
                  final email = _email.text.trim().toLowerCase();
                  final password = _password.text;
                  final phone = normalizePhone(_phone.text);
                  if (name.isEmpty || name.length > 60) {
                    return showFloraError(
                      context,
                      'Enter your full name using up to 60 characters.',
                    );
                  }
                  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)) {
                    return showFloraError(
                      context,
                      'Enter a valid email address.',
                    );
                  }
                  if (!validMobile(phone)) {
                    return showFloraError(
                      context,
                      'Enter a Philippine mobile number, such as 09171234567.',
                    );
                  }
                  if (password.length < 6) {
                    return showFloraError(
                      context,
                      'Use at least 6 characters for your password.',
                    );
                  }
                  if (password != _confirm.text) {
                    return showFloraError(
                      context,
                      'The passwords do not match.',
                    );
                  }
                  setState(() => _isSubmitting = true);
                  try {
                    await widget.onCreateAccount(
                      name,
                      email,
                      password,
                      phone,
                      _requestRider,
                    );
                    if (context.mounted) Navigator.pop(context);
                  } on FirebaseAuthException catch (error) {
                    if (context.mounted) {
                      await showFloraError(context, _authError(error));
                    }
                  } on StateError catch (error) {
                    if (context.mounted) {
                      await showFloraError(context, error.message);
                    }
                  } catch (_) {
                    if (context.mounted) {
                      await showFloraError(
                        context,
                        'Could not finish registration. Check your connection and try again.',
                      );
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
