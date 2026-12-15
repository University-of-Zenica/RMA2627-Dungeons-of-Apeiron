import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../auth/data/auth_repository.dart';
import '../../character/domain/character_class.dart';
import '../../character/presentation/pixel_art.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider);
    final hero = ref.watch(characterProvider);
    final rows = <(String, String)>[
      ('Player', user?.username ?? '—'),
      ('Hero', hero?.name ?? '—'),
      ('Country', hero?.country ?? '—'),
      ('Class', hero?.characterClass.displayName ?? '—'),
      ('Highest level', '${hero?.level ?? '—'}'),
      ('Highest room reached', '${hero?.bestRoom ?? 0}'),
      ('Bosses defeated', '${hero?.bossesSlain ?? 0}'),
      ('Aperon', '${hero?.aperon ?? 0}'),
      ('Heroes', '${ref.watch(rosterProvider).heroes.length}'),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (hero != null) Center(child: HeroPortrait(hero, size: 72)),
              for (final (label, value) in rows)
                ListTile(
                  dense: true,
                  title: Text(label),
                  trailing: Text(
                    value,
                    style: const TextStyle(color: AppColors.gold),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
