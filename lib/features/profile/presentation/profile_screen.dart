import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../ui/flags.dart';
import '../../../ui/widgets.dart';
import '../../auth/data/auth_repository.dart';
import '../../character/domain/character_class.dart';
import '../../character/presentation/pixel_art.dart';

/// The hero's adventurer card: portrait on the left, records on the right.
class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  static String _rank(int bestRoom) => switch (bestRoom) {
    < 10 => 'Novice Adventurer',
    < 25 => 'Seasoned Delver',
    < 50 => 'Veteran of the Deep',
    < 100 => 'Bane of Bosses',
    _ => 'Legend of Apeiron',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.skin;
    final user = ref.watch(authControllerProvider);
    final hero = ref.watch(characterProvider);
    final heroes = ref.watch(rosterProvider).heroes.length;
    Widget cell(String label, Widget value, {int flex = 1}) => Expanded(
      flex: flex,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label.toUpperCase(), style: UiText.dim(s, size: 10)),
            const SizedBox(height: 2),
            value,
          ],
        ),
      ),
    );
    Text big(String v) => Text(
      v,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: UiText.gold(s, size: 17),
    );
    Widget divider() =>
        Container(height: 1.5, color: s.trimDark.withValues(alpha: .6));

    return ApeironPage(
      title: 'Profile',
      subtitle: 'Hero identity & status',
      child: hero == null
          ? Center(
              child: Text(
                'Create a hero first.',
                style: UiText.body(s, size: 16),
              ),
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PortraitFrame(
                  width: 150,
                  height: double.infinity,
                  child: HeroPortrait(hero, size: 110),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: InsetBox(
                    padding: const EdgeInsets.all(6),
                    child: SingleChildScrollView(
                      child: Column(
                        children: [
                          Plaque(
                            'Adventurer identity / guild card',
                            height: 22,
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              cell('Hero name', big(hero.name), flex: 3),
                              cell(
                                'Class',
                                Row(
                                  children: [
                                    UiIconView(
                                      classIcon(hero.characterClass),
                                      size: 20,
                                    ),
                                    const SizedBox(width: 4),
                                    Flexible(
                                      child: big(
                                        hero.characterClass.displayName,
                                      ),
                                    ),
                                  ],
                                ),
                                flex: 2,
                              ),
                              cell(
                                'Player',
                                big(user?.username ?? '-'),
                                flex: 2,
                              ),
                            ],
                          ),
                          divider(),
                          Row(
                            children: [
                              cell('Highest level', big('${hero.level}')),
                              cell(
                                'Country',
                                Row(
                                  children: [
                                    CountryFlag(hero.country, height: 14),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        hero.country,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: UiText.body(s, size: 13),
                                      ),
                                    ),
                                  ],
                                ),
                                flex: 2,
                              ),
                              cell(
                                'Rank',
                                Text(
                                  _rank(hero.bestRoom),
                                  style: UiText.body(s, size: 13),
                                ),
                                flex: 2,
                              ),
                            ],
                          ),
                          divider(),
                          Padding(
                            padding: const EdgeInsets.all(6),
                            child: Wrap(
                              spacing: 18,
                              runSpacing: 6,
                              children: [
                                StatChip(
                                  UiIcon.door,
                                  'Highest room',
                                  '${hero.bestRoom}',
                                ),
                                StatChip(
                                  UiIcon.skull,
                                  'Bosses defeated',
                                  '${hero.bossesSlain}',
                                ),
                                StatChip(
                                  UiIcon.aperon,
                                  'Aperon',
                                  '${hero.aperon}',
                                ),
                                StatChip(UiIcon.helmet, 'Heroes', '$heroes'),
                                StatChip(
                                  UiIcon.heart,
                                  'HP',
                                  '${hero.characterClass.hp}',
                                ),
                                StatChip(
                                  UiIcon.mana,
                                  'MP',
                                  '${hero.characterClass.mp}',
                                ),
                                StatChip(
                                  UiIcon.sword,
                                  'ATK',
                                  '${hero.characterClass.attack}',
                                ),
                                StatChip(
                                  UiIcon.shield,
                                  'DEF',
                                  '${hero.characterClass.defense}',
                                ),
                                StatChip(
                                  abilityIcon(hero.characterClass),
                                  'Class move',
                                  hero.characterClass.abilityName,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
