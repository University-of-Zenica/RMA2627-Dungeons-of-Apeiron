import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../character/domain/character_class.dart';

/// Test account: endless Aperon on every hero and a god-mode switch.
const kAdminEmail = 'admin@gmail.com';
const kAdminPassword = '123123123';

class AppUser {
  const AppUser({
    required this.uid,
    required this.username,
    required this.email,
  });
  final String uid;
  final String username;
  final String email;

  bool get isAdmin => email.trim().toLowerCase() == kAdminEmail;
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

  /// The account still signed in from last time, if any.
  Future<AppUser?> currentUser();
}

/// LOCAL DEVELOPMENT ONLY: in-memory accounts, nothing is synced online.
class LocalDevAuthRepository implements AuthRepository {
  final Map<String, ({String password, AppUser user})> _accounts = {
    kAdminEmail: (
      password: kAdminPassword,
      user: const AppUser(
        uid: 'local-admin',
        username: 'Admin',
        email: kAdminEmail,
      ),
    ),
  };
  AppUser? _current;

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
    return _current = user;
  }

  @override
  Future<AppUser> login(String email, String password) async {
    final entry = _accounts[email.trim().toLowerCase()];
    if (entry == null || entry.password != password) {
      throw AuthException('Invalid email or password.');
    }
    return _current = entry.user;
  }

  @override
  Future<void> logout() async => _current = null;

  @override
  Future<AppUser?> currentUser() async => _current;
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
      // The admin test account is made on its first login.
      if (email.trim().toLowerCase() == kAdminEmail &&
          password == kAdminPassword) {
        try {
          return await register('Admin', kAdminEmail, kAdminPassword);
        } on AuthException {
          // It exists already: the original error stands.
        }
      }
      throw AuthException(_message(e));
    }
  }

  @override
  Future<void> logout() => _auth.signOut();

  /// Firebase keeps the session on the device between app starts.
  @override
  Future<AppUser?> currentUser() async {
    final u = _auth.currentUser ?? await _auth.authStateChanges().first;
    return u == null ? null : _toUser(u);
  }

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
    await ref.read(rosterProvider.notifier).load(state!.uid);
  }

  Future<void> login(String email, String password) async {
    state = await ref.read(authRepositoryProvider).login(email, password);
    await ref.read(rosterProvider.notifier).load(state!.uid);
  }

  /// Signs back in the account from last time. True if there was one.
  Future<bool> restore() async {
    if (state != null) return true;
    final user = await ref.read(authRepositoryProvider).currentUser();
    if (user == null) return false;
    state = user;
    await ref.read(rosterProvider.notifier).load(user.uid);
    return true;
  }

  Future<void> logout() async {
    await ref.read(authRepositoryProvider).logout();
    state = null;
    ref.read(rosterProvider.notifier).clear();
  }
}

final authControllerProvider = NotifierProvider<AuthController, AppUser?>(
  AuthController.new,
);
