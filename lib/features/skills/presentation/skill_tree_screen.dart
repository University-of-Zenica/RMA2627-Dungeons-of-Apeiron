import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../game/combat/gear.dart';
import '../../../ui/widgets.dart';
import '../../character/domain/character_class.dart';
import '../../character/presentation/pixel_art.dart';

/// Preview of the coming skill tree: one branch for the hero, one for the
/// weapon in hand. Every node is still sealed.
class SkillTreeScreen extends ConsumerWidget {
  const SkillTreeScreen({super.key});

  static const _hero = [
    [(UiIcon.heart, 'Vitality')],
    [(UiIcon.sword, 'Might'), (UiIcon.shield, 'Guard')],
    [(UiIcon.boot, 'Swiftness'), (UiIcon.mana, 'Arcana')],
    [(UiIcon.crown, 'Mastery')],
  ];

  static const _weapon = [
    [(UiIcon.swords, 'Edge')],
    [(UiIcon.fire, 'Fury'), (UiIcon.bolt, 'Storm')],
    [(UiIcon.wind, 'Reach'), (UiIcon.hourglass, 'Haste')],
    [(UiIcon.star, 'Legend')],
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.skin;
    final hero = ref.watch(characterProvider);
    final weapon = hero == null
        ? null
        : Loadout.of(hero.characterClass, hero.worn).weapon;
    return ApeironPage(
      title: 'Skill Tree',
      subtitle: 'Coming soon',
      child: Column(
        children: [
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _Branch(
                    title: hero?.characterClass.displayName ?? 'Hero',
                    icon: UiIconView(switch (hero?.characterClass.name) {
                      'healer' => UiIcon.holyCross,
                      'mage' => UiIcon.staff,
                      'archer' => UiIcon.bow,
                      'tank' => UiIcon.towerShield,
                      null => UiIcon.helmet,
                      _ => UiIcon.sword,
                    }, size: 30),
                    tiers: _hero,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _Branch(
                    title: weapon?.name ?? 'Weapon',
                    icon: weapon == null
                        ? const UiIconView(UiIcon.sword, size: 30)
                        : GearIcon(weapon, size: 30),
                    tiers: _weapon,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Soon your hero and the weapon you carry will grow stronger '
            'here, point by point. The seals are not broken yet.',
            textAlign: TextAlign.center,
            style: UiText.dim(s, size: 12),
          ),
        ],
      ),
    );
  }
}

class _Branch extends StatelessWidget {
  const _Branch({required this.title, required this.icon, required this.tiers});
  final String title;
  final Widget icon;
  final List<List<(UiIcon, String)>> tiers;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    Widget link() => Container(
      width: 6,
      height: 10,
      color: s.trimDark.withValues(alpha: .8),
    );
    return InsetBox(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              icon,
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  title,
                  overflow: TextOverflow.ellipsis,
                  style: UiText.gold(s, size: 15),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final (i, tier) in tiers.indexed) ...[
                    if (i > 0) link(),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final (j, (glyph, name)) in tier.indexed) ...[
                          if (j > 0) const SizedBox(width: 26),
                          _Node(icon: glyph, name: name),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A sealed node: its rune dimmed, a padlock on top.
class _Node extends StatelessWidget {
  const _Node({required this.icon, required this.name});
  final UiIcon icon;
  final String name;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return Tooltip(
      message: '$name - sealed',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ItemSlot(
            size: 46,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Opacity(opacity: .35, child: UiIconView(icon, size: 30)),
                const Positioned(
                  right: 0,
                  bottom: 0,
                  child: UiIconView(UiIcon.padlock, size: 18),
                ),
              ],
            ),
          ),
          Text(name, style: UiText.dim(s, size: 10)),
        ],
      ),
    );
  }
}
