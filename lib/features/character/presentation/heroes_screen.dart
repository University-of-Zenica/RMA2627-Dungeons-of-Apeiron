import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_router.dart';
import '../../../app/app_theme.dart';
import '../domain/character_class.dart';
import 'pixel_art.dart';

/// All heroes of the player. A tap selects the one to play.
class HeroesScreen extends ConsumerWidget {
  const HeroesScreen({super.key});

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    PlayerCharacter hero,
  ) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${hero.name}?'),
        content: Text(
          'Their ${hero.aperon} Aperon, gear and records are lost for good.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text(
              'Delete',
              style: TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    if (sure ?? false) ref.read(rosterProvider.notifier).delete(hero.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roster = ref.watch(rosterProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Your Heroes  (${roster.heroes.length}/${HeroRoster.maxHeroes})',
        ),
      ),
      body: GridView.extent(
        padding: const EdgeInsets.all(12),
        maxCrossAxisExtent: 270,
        mainAxisExtent: 132,
        mainAxisSpacing: 10,
        crossAxisSpacing: 10,
        children: [
          for (final h in roster.heroes)
            _HeroCard(
              hero: h,
              selected: h.id == roster.active?.id,
              onTap: () => ref.read(rosterProvider.notifier).select(h.id),
              onDelete: () => _delete(context, ref, h),
            ),
          if (!roster.isFull)
            Card(
              margin: EdgeInsets.zero,
              child: InkWell(
                onTap: () => context.push(Routes.character),
                child: const Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.add, size: 36, color: AppColors.gold),
                    Text('New hero'),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({
    required this.hero,
    required this.selected,
    required this.onTap,
    required this.onDelete,
  });

  final PlayerCharacter hero;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final run = hero.run;
    const small = TextStyle(fontSize: 12, color: AppColors.parchment);
    return Card(
      margin: EdgeInsets.zero,
      shape: selected
          ? const RoundedRectangleBorder(
              side: BorderSide(color: AppColors.gold, width: 2.5),
              borderRadius: BorderRadius.all(Radius.circular(4)),
            )
          : null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
          child: Row(
            children: [
              HeroPortrait(hero, size: 72),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hero.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.gold,
                        fontSize: 17,
                      ),
                    ),
                    Text(hero.characterClass.displayName, style: small),
                    Text('Best room ${hero.bestRoom}', style: small),
                    Text('${hero.aperon} Aperon', style: small),
                    if (run != null)
                      Text(
                        'Run paused at room ${run.room + 1}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF9AD88A),
                        ),
                      ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: 'Delete hero',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.delete_outline, size: 20),
                  onPressed: onDelete,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
