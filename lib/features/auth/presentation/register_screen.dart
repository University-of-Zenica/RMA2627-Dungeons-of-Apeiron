import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_router.dart';
import '../../../ui/widgets.dart';
import '../data/auth_repository.dart';
import 'auth_form.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen> {
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .register(_username.text, _email.text, _password.text);
      if (mounted) context.go(Routes.character);
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AuthFrame(
      title: 'Create your account',
      children: [
        InsetField(
          controller: _username,
          hint: 'Username',
          icon: UiIcon.person,
        ),
        const SizedBox(height: 6),
        InsetField(
          controller: _email,
          hint: 'Email',
          icon: UiIcon.envelope,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 6),
        InsetField(
          controller: _password,
          hint: 'Password',
          icon: UiIcon.padlock,
          obscure: true,
        ),
        if (_error != null) FormError(_error!),
        const SizedBox(height: 8),
        Center(
          child: PlankButton(
            label: _busy ? 'Signing the ledger...' : 'Register',
            primary: true,
            width: 200,
            height: 46,
            onPressed: _busy ? null : _submit,
          ),
        ),
        AuthSwitch(
          question: 'Already have an account?',
          action: 'Login',
          onTap: () => context.go(Routes.login),
        ),
        const DevModeNotice(),
      ],
    );
  }
}
