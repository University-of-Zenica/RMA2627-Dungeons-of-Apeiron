import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/apeiron_app.dart';
import 'ui/gen_art.dart';
import 'features/settings/data/audio_settings.dart';
import 'features/settings/data/ui_settings.dart';
import 'game/art/sfx.dart';

/// "Local development mode": no Firebase, all repositories are the in-memory
/// defaults. Handy for playtesting in Chrome: `flutter run -d chrome -t lib/main_local.dart`.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AudioSettings.load();
  await UiSettings.load();
  await GenArt.load();
  Sfx.enable().ignore();
  runApp(const ProviderScope(child: ApeironApp()));
}
