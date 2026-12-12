import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../character/domain/character_class.dart';

class AppUser {
  const AppUser({
    required this.uid,
    required this.username,
    required this.email,
  });
  final String uid;
  final String username;
  final String email;
}

class AuthException implements Exception {
  AuthException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Auth abstraction. Firebase implementation below; local one for tests/dev.
abstract class AuthRepository {
  Future<AppUser> register(String username, String email, String password);
  Future<AppUser> login(String email, String password);
  Future<void> logout();
}

/// LOCAL DEVELOPMENT ONLY: in-memory accounts, nothing is synced online.
class LocalDevAuthRepository implements AuthRepository {
  final Map<String, ({String password, AppUser user})> _accounts = {};

  @override
  Future<AppUser> register(
    String username,
    String email,
    String password,
  ) async {
    final key = email.trim().toLowerCase();
    if (username.trim().length < 3) {
      throw AuthException('Username must be at least 3 characters.');
    }
    if (!key.contains('@')) throw AuthException('Enter a valid email.');
    if (password.length < 6) {
      throw AuthException('Password must be at least 6 characters.');
    }
    if (_accounts.containsKey(key)) {
      throw AuthException('An account with this email already exists.');
    }
    final user = AppUser(
      uid: 'local-${_accounts.length + 1}',
      username: username.trim(),
      email: key,
    );
    _accounts[key] = (password: password, user: user);
    return user;
  }

  @override
  Future<AppUser> login(String email, String password) async {
    final entry = _accounts[email.trim().toLowerCase()];
    if (entry == null || entry.password != password) {
      throw AuthException('Invalid email or password.');
    }
    return entry.user;
  }

  @override
  Future<void> logout() async {}
}

/// Firebase Email/Password auth. Username is stored as the display name.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository([FirebaseAuth? auth])
    : _auth = auth ?? FirebaseAuth.instance;
  final FirebaseAuth _auth;

  AppUser _toUser(User u, [String? username]) => AppUser(
    uid: u.uid,
    username: username ?? u.displayName ?? (u.email ?? 'Hero').split('@').first,
    email: u.email ?? '',
  );

  @override
  Future<AppUser> register(
    String username,
    String email,
    String password,
  ) async {
    if (username.trim().length < 3) {
      throw AuthException('Username must be at least 3 characters.');
    }
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await cred.user!.updateDisplayName(username.trim());
      return _toUser(cred.user!, username.trim());
    } on FirebaseAuthException catch (e) {
      throw AuthException(_message(e));
    }
  }

  @override
  Future<AppUser> login(String email, String password) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return _toUser(cred.user!);
    } on FirebaseAuthException catch (e) {
      throw AuthException(_message(e));
    }
  }

  @override
  Future<void> logout() => _auth.signOut();

  static String _message(FirebaseAuthException e) => switch (e.code) {
    'email-already-in-use' => 'An account with this email already exists.',
    'invalid-email' => 'Enter a valid email.',
    'weak-password' => 'Password must be at least 6 characters.',
    'network-request-failed' => 'No connection. Try again.',
    'user-not-found' ||
    'wrong-password' ||
    'invalid-credential' => 'Invalid email or password.',
    _ => e.message ?? 'Authentication failed.',
  };
}

final authRepositoryProvider = Provider<AuthRepository>(
  (_) => LocalDevAuthRepository(),
);

class AuthController extends Notifier<AppUser?> {
  @override
  AppUser? build() => null;

  Future<void> register(String username, String email, String password) async {
    state = await ref
        .read(authRepositoryProvider)
        .register(username, email, password);
    await ref.read(characterProvider.notifier).load(state!.uid);
  }

  Future<void> login(String email, String password) async {
    state = await ref.read(authRepositoryProvider).login(email, password);
    await ref.read(characterProvider.notifier).load(state!.uid);
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    state = null;
    ref.read(characterProvider.notifier).clear();
  }
}

final authControllerProvider = NotifierProvider<AuthController, AppUser?>(
  AuthController.new,
);
