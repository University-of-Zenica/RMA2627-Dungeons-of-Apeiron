import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_router.dart';
import '../../../app/app_theme.dart';
import '../../auth/data/auth_repository.dart';
import '../../character/domain/character_class.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hero = ref.watch(characterProvider);
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Dungeons of Apeiron',
                style: Theme.of(context).textTheme.displaySmall
                    ?.copyWith(color: AppColors.gold),
              ),
              const SizedBox(height: 6),
              Text(
                hero == null
                    ? 'No hero yet — create one to begin.'
                    : '${hero.name}, Level ${hero.level} ${hero.characterClass.displayName}',
                style: const TextStyle(color: AppColors.parchment),
              ),
              const SizedBox(height: 20),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                alignment: WrapAlignment.center,
                children: [
                  FilledButton(
                    onPressed: hero == null
                        ? null
                        : () => context.push(Routes.game),
                    child: const Text('Enter Dungeon'),
                  ),
                  FilledButton(
                    onPressed: hero == null
                        ? null
                        : () => context.push(Routes.coop),
                    child: const Text('Co-op'),
                  ),
                  FilledButton(
                    onPressed: () => context.push(Routes.character),
                    child: Text(hero == null ? 'Create Hero' : 'New Hero'),
                  ),
                  FilledButton(
                    onPressed: hero == null
                        ? null
                        : () => context.push(Routes.shop),
                    child: const Text('Shop'),
                  ),
                  FilledButton(
                    onPressed: hero == null
                        ? null
                        : () => context.push(Routes.guilds),
                    child: const Text('Guilds'),
                  ),
                  FilledButton(
                    onPressed: () => context.push(Routes.leaderboard),
                    child: const Text('Leaderboard'),
                  ),
                  FilledButton(
                    onPressed: () => context.push(Routes.profile),
                    child: const Text('Profile'),
                  ),
                  FilledButton(
                    onPressed: () async {
                      await ref.read(authControllerProvider.notifier).logout();
                      if (context.mounted) context.go(Routes.login);
                    },
                    child: const Text('Logout'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
