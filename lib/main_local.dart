import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/apeiron_app.dart';

/// "Local development mode": no Firebase, all repositories are the in-memory
/// defaults. Handy for playtesting in Chrome: `flutter run -d chrome -t lib/main_local.dart`.
void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: ApeironApp()));
}
