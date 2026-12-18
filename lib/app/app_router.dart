import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/armory/presentation/armory_screen.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/character/presentation/character_select_screen.dart';
import '../features/character/presentation/heroes_screen.dart';
import '../features/dungeon/presentation/game_screen.dart';
import '../features/multiplayer/data/coop_lobby_repository.dart';
import '../features/multiplayer/presentation/coop_lobby_screen.dart';
import '../features/home/presentation/home_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/shop/presentation/shop_screen.dart';
import '../features/skills/presentation/skill_tree_screen.dart';
import '../features/social/presentation/social_screens.dart';

class Routes {
  static const login = '/login';
  static const register = '/register';
  static const home = '/';
  static const character = '/character';
  static const heroes = '/heroes';
  static const armory = '/armory';
  static const profile = '/profile';
  static const game = '/game';
  static const shop = '/shop';
  static const coop = '/coop';
  static const guilds = '/guilds';
  static const leaderboard = '/leaderboard';
  static const skills = '/skills';
}

final routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: Routes.login,
    routes: [
      GoRoute(path: Routes.login, builder: (_, _) => const LoginScreen()),
      GoRoute(path: Routes.register, builder: (_, _) => const RegisterScreen()),
      GoRoute(path: Routes.home, builder: (_, _) => const HomeScreen()),
      GoRoute(
        path: Routes.character,
        builder: (_, _) => const CharacterSelectScreen(),
      ),
      GoRoute(path: Routes.heroes, builder: (_, _) => const HeroesScreen()),
      GoRoute(path: Routes.armory, builder: (_, _) => const ArmoryScreen()),
      GoRoute(path: Routes.profile, builder: (_, _) => const ProfileScreen()),
      GoRoute(
        path: Routes.game,
        builder: (_, state) =>
            GameScreen(coop: state.extra as CoopSessionArgs?),
      ),
      GoRoute(
        path: Routes.coop,
        builder: (_, state) =>
            CoopLobbyScreen(intent: state.extra as CoopLobbyIntent?),
      ),
      GoRoute(
        path: Routes.shop,
        builder: (_, state) => ShopScreen(initialTab: state.extra as String?),
      ),
      GoRoute(path: Routes.guilds, builder: (_, _) => const GuildScreen()),
      GoRoute(path: Routes.skills, builder: (_, _) => const SkillTreeScreen()),
      GoRoute(
        path: Routes.leaderboard,
        builder: (_, _) => const LeaderboardScreen(),
      ),
    ],
  );
});
