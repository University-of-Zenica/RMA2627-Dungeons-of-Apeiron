import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_router.dart';
import '../../../app/app_theme.dart';
import '../../../game/combat/gear.dart';
import '../../auth/data/auth_repository.dart';
import '../../character/domain/character_class.dart';
import '../../character/presentation/pixel_art.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  /// Giving up a paused run frees the gear and starts from room 1 again.
  Future<void> _abandon(
    BuildContext context,
    WidgetRef ref,
    PlayerCharacter hero,
  ) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Abandon the paused run?'),
        content: Text(
          'The run at room ${hero.run!.room + 1} is lost and the next one '
          'starts at room 1. Aperon and gear are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Abandon'),
          ),
        ],
      ),
    );
    if (sure ?? false) {
      ref.read(rosterProvider.notifier).update(hero.copyWith(clearRun: true));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hero = ref.watch(characterProvider);
    final run = hero?.run;
    void go(String route) => context.push(route);
    final buttons = <(String, VoidCallback?)>[
      (
        run == null ? 'Enter Dungeon' : 'Continue (room ${run.room + 1})',
        hero == null ? null : () => go(Routes.game),
      ),
      if (run != null) ('Abandon run', () => _abandon(context, ref, hero!)),
      ('Armory', hero == null ? null : () => go(Routes.armory)),
      ('Heroes', () => go(Routes.heroes)),
      ('Co-op', hero == null ? null : () => go(Routes.coop)),
      ('Shop', hero == null ? null : () => go(Routes.shop)),
      ('Guilds', hero == null ? null : () => go(Routes.guilds)),
      ('Leaderboard', () => go(Routes.leaderboard)),
      ('Profile', () => go(Routes.profile)),
      (
        'Logout',
        () async {
          await ref.read(authControllerProvider.notifier).logout();
          if (context.mounted) context.go(Routes.login);
        },
      ),
    ];
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Dungeons of Apeiron',
                  style: Theme.of(context).textTheme.displaySmall
                      ?.copyWith(color: AppColors.gold),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (hero != null) ...[
                      _HeroSummary(hero),
                      const SizedBox(width: 22),
                    ],
                    Flexible(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 400),
                        child: Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          alignment: WrapAlignment.center,
                          children: [
                            if (hero == null)
                              FilledButton(
                                onPressed: () => go(Routes.character),
                                child: const Text('Create Hero'),
                              ),
                            for (final (label, action) in buttons)
                              FilledButton(
                                style: FilledButton.styleFrom(
                                  fixedSize: const Size(190, 42),
                                  padding: EdgeInsets.zero,
                                ),
                                onPressed: action,
                                child: Text(label),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HeroSummary extends StatelessWidget {
  const _HeroSummary(this.hero);
  final PlayerCharacter hero;

  @override
  Widget build(BuildContext context) {
    const small = TextStyle(fontSize: 13, color: AppColors.parchment);
    final worn = hero.loadout;
    return Container(
      width: 210,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.stone,
        border: Border.all(color: AppColors.stoneLight, width: 2),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        children: [
          HeroPortrait(hero, size: 96),
          const SizedBox(height: 4),
          Text(
            hero.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 19, color: AppColors.gold),
          ),
          Text(hero.characterClass.displayName, style: small),
          const SizedBox(height: 6),
          Text('${hero.aperon} Aperon', style: small),
          Text('Best room ${hero.bestRoom}', style: small),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (final slot in GearSlot.values)
                Container(
                  width: 42,
                  height: 42,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: AppColors.stoneDark,
                    border: Border.all(color: AppColors.stoneLight),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: switch (worn.inSlot(slot)) {
                    final item? => GearIcon(item, size: 32),
                    null => null,
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }
}
