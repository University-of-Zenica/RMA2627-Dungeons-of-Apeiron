import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../auth/data/auth_repository.dart';
import '../../character/domain/character_class.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider);
    final hero = ref.watch(characterProvider);
    final rows = <(String, String)>[
      ('Username', user?.username ?? '—'),
      ('Country', hero?.country ?? '—'),
      ('Class', hero?.characterClass.displayName ?? '—'),
      ('Level', '${hero?.level ?? '—'}'),
      ('XP', hero == null ? '—' : '${hero.xp} / ${hero.xpToNextLevel}'),
      ('Gold', '${hero?.gold ?? 0}'),
      ('Highest room reached', '${hero?.bestRoom ?? 0}'),
      ('Bosses defeated', '0'),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: ListView(
            padding: const EdgeInsets.all(12),
            children: [
              if (hero != null)
                Center(
                  child: Text(
                    avatarIcons[hero.avatarIndex],
                    style: const TextStyle(fontSize: 40),
                  ),
                ),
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
