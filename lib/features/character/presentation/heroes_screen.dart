import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_router.dart';
import '../../../ui/widgets.dart';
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
    final sure = await askApeiron(
      context,
      title: 'Delete ${hero.name}?',
      message:
          'Their ${hero.aperon} Aperon, gear and records are lost for good.',
      confirm: 'Delete',
      cancel: 'Keep',
      danger: true,
    );
    if (sure) ref.read(rosterProvider.notifier).delete(hero.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roster = ref.watch(rosterProvider);
    return ApeironPage(
      title: 'Your Heroes',
      subtitle: '${roster.heroes.length} of ${HeroRoster.maxHeroes} heroes',
      child: GridView.extent(
        padding: const EdgeInsets.fromLTRB(2, 2, 10, 2),
        maxCrossAxisExtent: 360,
        mainAxisExtent: 112,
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
            PlankButton(
              label: 'New hero',
              icon: UiIcon.plus,
              height: 112,
              fontSize: 18,
              onPressed: () => context.push(Routes.character),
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
    final s = context.skin;
    final run = hero.run;
    return PlankButton(
      label: hero.name,
      selected: selected,
      height: 112,
      onPressed: onTap,
      child: Row(
        children: [
          PortraitFrame(
            width: 70,
            height: 84,
            selected: selected,
            child: HeroPortrait(hero, size: 46),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        hero.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: UiText.gold(s, size: 16),
                      ),
                    ),
                    if (selected) ...[
                      const SizedBox(width: 4),
                      const Tag('ACTIVE', Color(0xFF9AD88A), size: 7),
                    ],
                  ],
                ),
                Row(
                  children: [
                    UiIconView(classIcon(hero.characterClass), size: 16),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        '${hero.characterClass.displayName}  ·  Lv ${hero.level}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: UiText.body(s, size: 12),
                      ),
                    ),
                  ],
                ),
                Text(
                  'Best room ${hero.bestRoom}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UiText.dim(s),
                ),
                Row(
                  children: [
                    const UiIconView(UiIcon.aperon, size: 15),
                    const SizedBox(width: 3),
                    Flexible(
                      child: Text(
                        '${hero.aperon} Aperon',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: UiText.body(s, size: 12),
                      ),
                    ),
                  ],
                ),
                if (run != null)
                  Text(
                    'Run paused at room ${run.room + 1}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: UiText.body(
                      s,
                      size: 11,
                    ).copyWith(color: const Color(0xFF9AD88A)),
                  ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.topRight,
            child: RoundButton(
              icon: UiIcon.trash,
              size: 30,
              tooltip: 'Delete hero',
              onPressed: onDelete,
            ),
          ),
        ],
      ),
    );
  }
}
