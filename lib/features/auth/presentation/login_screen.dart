import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_router.dart';
import '../../../ui/widgets.dart';
import '../data/auth_repository.dart';
import 'auth_form.dart';

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  /// Checking for the account signed in last time.
  bool _restoring = true;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    var signedIn = false;
    try {
      signedIn = await ref.read(authControllerProvider.notifier).restore();
    } catch (_) {}
    if (!mounted) return;
    if (signedIn) {
      context.go(Routes.home);
    } else {
      setState(() => _restoring = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await ref
          .read(authControllerProvider.notifier)
          .login(_email.text, _password.text);
      if (mounted) context.go(Routes.home);
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_restoring) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(child: ApeironBackdrop()),
            Center(child: ApeironLoader()),
          ],
        ),
      );
    }
    return AuthFrame(
      title: 'Enter the dungeon',
      children: [
        InsetField(
          controller: _email,
          hint: 'Email',
          icon: UiIcon.envelope,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: 10),
        InsetField(
          controller: _password,
          hint: 'Password',
          icon: UiIcon.padlock,
          obscure: true,
          onSubmitted: (_) => _busy ? null : _submit(),
        ),
        if (_error != null) FormError(_error!),
        const SizedBox(height: 14),
        Center(
          child: PlankButton(
            label: _busy ? 'Opening the gate...' : 'Login',
            primary: true,
            width: 200,
            height: 48,
            onPressed: _busy ? null : _submit,
          ),
        ),
        AuthSwitch(
          question: 'No account?',
          action: 'Register',
          onTap: () => context.go(Routes.register),
        ),
        const DevModeNotice(),
      ],
    );
  }
}
