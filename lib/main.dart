import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app/apeiron_app.dart';
import 'ui/gen_art.dart';
import 'features/settings/data/audio_settings.dart';
import 'features/settings/data/ui_settings.dart';
import 'game/art/sfx.dart';
import 'features/auth/data/auth_repository.dart';
import 'features/character/domain/character_class.dart';
import 'features/multiplayer/data/coop_lobby_repository.dart';
import 'features/multiplayer/data/realtime_coop_lobby.dart';
import 'features/shop/data/payment_gateway.dart';
import 'features/shop/data/shop_controller.dart';
import 'features/social/data/guild_social_repository.dart';
import 'features/social/data/social_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AudioSettings.load();
  await UiSettings.load();
  await GenArt.load();
  Sfx.enable().ignore();
  await Firebase.initializeApp();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final prefs = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(FirebaseAuthRepository()),
        characterRepositoryProvider.overrideWithValue(
          CachedCharacterRepository(FirestoreCharacterRepository(), prefs),
        ),
        leaderboardRepositoryProvider.overrideWithValue(
          FirestoreLeaderboardRepository(),
        ),
        coopLobbyProvider.overrideWithValue(RealtimeCoopLobby()),
        guildRepositoryProvider.overrideWithValue(FirestoreGuildRepository()),
        guildSocialProvider.overrideWithValue(FirestoreGuildSocialRepository()),
        paymentGatewayProvider.overrideWithValue(
          MockPaymentGateway(log: FirestorePaymentLog()),
        ),
      ],
      child: const ApeironApp(),
    ),
  );
}
