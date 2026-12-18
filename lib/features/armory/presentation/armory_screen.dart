import '../../../game/combat/skills.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../game/combat/attack_style.dart';
import '../../../game/combat/gear.dart';
import '../../../ui/widgets.dart';
import '../../character/domain/character_class.dart';
import '../../character/presentation/pixel_art.dart';
import '../../shop/data/shop_controller.dart';

/// The hero with their three gear slots on the left, the Aperon shop for
/// weapons, armor and trinkets on the right.
class ArmoryScreen extends ConsumerStatefulWidget {
  const ArmoryScreen({super.key});

  @override
  ConsumerState<ArmoryScreen> createState() => _ArmoryScreenState();
}

class _ArmoryScreenState extends ConsumerState<ArmoryScreen> {
  GearSlot _slot = GearSlot.weapon;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final hero = ref.watch(characterProvider);
    return ApeironPage(
      title: 'Armory',
      subtitle: 'Gear for the whole run',
      boardPadding: const EdgeInsets.fromLTRB(12, 30, 12, 8),
      actions: [
        if (hero != null)
          CurrencyChip(amount: hero.aperon, label: 'Aperon', height: 32),
      ],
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
                SizedBox(width: 230, child: _HeroPanel(hero)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    children: [
                      PlankTabs<GearSlot>(
                        values: GearSlot.values,
                        labels: const ['Weapons', 'Armor', 'Trinkets'],
                        icons: const [
                          UiIcon.sword,
                          UiIcon.shield,
                          UiIcon.crown,
                        ],
                        selected: _slot,
                        height: 34,
                        onChanged: (v) => setState(() => _slot = v),
                      ),
                      const SizedBox(height: 6),
                      Expanded(
                        child: _Stock(
                          key: PageStorageKey(_slot),
                          hero: hero,
                          slot: _slot,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

class _HeroPanel extends ConsumerWidget {
  const _HeroPanel(this.hero);
  final PlayerCharacter hero;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.skin;
    final c = hero.characterClass;
    final worn = hero.loadout;
    final st = worn.stats;
    return InsetBox(
      padding: const EdgeInsets.all(8),
      child: ListView(
        padding: const EdgeInsets.only(right: 6),
        children: [
          Row(
            children: [
              PortraitFrame(
                width: 64,
                height: 72,
                child: HeroPortrait(hero, size: 44),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hero.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: UiText.gold(s, size: 16),
                    ),
                    Row(
                      children: [
                        UiIconView(classIcon(c), size: 14),
                        const SizedBox(width: 3),
                        Text(c.displayName, style: UiText.body(s, size: 12)),
                      ],
                    ),
                    Text('Best room ${hero.bestRoom}', style: UiText.dim(s)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final slot in GearSlot.values)
                _WornSlot(
                  slot: slot,
                  item: worn.inSlot(slot),
                  onRemove: slot == GearSlot.weapon || worn.inSlot(slot) == null
                      ? null
                      : () {
                          final m = ref.read(shopActionsProvider).takeOff(slot);
                          if (m != null) toastApeiron(context, m);
                        },
                ),
            ],
          ),
          if (hero.run != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  const UiIconView(UiIcon.padlock, size: 16),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'Gear is locked until the paused run ends.',
                      style: UiText.body(
                        s,
                        size: 11,
                      ).copyWith(color: const Color(0xFFE0A060)),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 10,
            runSpacing: 3,
            children: [
              StatChip(UiIcon.heart, 'Health', '${c.hp + st.hp}', size: 12),
              StatChip(UiIcon.mana, 'Mana', '${c.mp + st.mp}', size: 12),
              StatChip(
                UiIcon.sword,
                'Attack',
                '${(c.attack * (1 + st.damage)).round()}',
                size: 12,
              ),
              StatChip(UiIcon.shield, 'Defence', '${c.defense}', size: 12),
            ],
          ),
          const SizedBox(height: 4),
          for (final line in st.lines)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const UiIconView(UiIcon.star, size: 12),
                  const SizedBox(width: 4),
                  Expanded(child: Text(line, style: UiText.body(s, size: 11))),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _WornSlot extends StatelessWidget {
  const _WornSlot({required this.slot, required this.item, this.onRemove});
  final GearSlot slot;
  final GearItem? item;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final it = item;
    return Column(
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            Tooltip(
              message: it == null
                  ? '${slot.label}: empty'
                  : '${slot.label}: ${it.name}',
              child: ItemSlot(
                size: 54,
                rarity: it == null ? null : gearRarity(it),
                child: it == null
                    ? Opacity(
                        opacity: .3,
                        child: UiIconView(switch (slot) {
                          GearSlot.weapon => UiIcon.sword,
                          GearSlot.armor => UiIcon.shield,
                          GearSlot.trinket => UiIcon.crown,
                        }, size: 34),
                      )
                    : GearIcon(it, size: 38),
              ),
            ),
            if (onRemove != null)
              Positioned(
                right: -8,
                top: -8,
                child: RoundButton(
                  icon: UiIcon.close,
                  size: 22,
                  tooltip: 'Take off',
                  onPressed: onRemove,
                ),
              ),
          ],
        ),
        const SizedBox(height: 2),
        Text(slot.label, style: UiText.dim(s, size: 10)),
      ],
    );
  }
}

class _Stock extends StatelessWidget {
  const _Stock({super.key, required this.hero, required this.slot});
  final PlayerCharacter hero;
  final GearSlot slot;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.only(right: 10),
    children: [
      for (final item in kGear)
        if (item.slot == slot && item.fits(hero.characterClass))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: _GearCard(hero: hero, item: item),
          ),
    ],
  );
}

class _GearCard extends ConsumerWidget {
  const _GearCard({required this.hero, required this.item});
  final PlayerCharacter hero;
  final GearItem item;

  /// What makes a weapon feel different, in words.
  List<String> get _weaponLines {
    final s = item.style;
    if (s == null) return const [];
    final finisher = s.combo.last;
    final skill = skillOf(item.id, item.owner!);
    return [
      'Skill - ${skill.title}: ${skill.description}',
      'Damage ${(s.dps * 100).round()}%/s   '
          '${s.attacksPerSecond.toStringAsFixed(1)} attacks/s   '
          '${s.shot == null ? 'Reach ${s.combo.first.reach.round()}' : 'Range ${s.aimRange.round()}'}',
      if (finisher.pierce > 0) 'Finisher pierces ${finisher.pierce} enemies',
      if (s.trait != WeaponTrait.none)
        '${s.trait.label}: ${s.trait.description} '
            '(also on ${ClassMove.of(item.owner!).title})',
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.skin;
    final shop = ref.read(shopActionsProvider);
    final owned = hero.owns(item);
    final worn = hero.loadout.inSlot(item.slot)?.id == item.id;
    final locked = !owned && hero.bestRoom < item.reachRoom;
    final rarity = gearRarity(item);
    return InsetBox(
      glow: worn ? s.trim : null,
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      child: Opacity(
        opacity: locked ? 0.6 : 1,
        child: Row(
          children: [
            ItemSlot(size: 56, rarity: rarity, child: GearIcon(item, size: 40)),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          item.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: UiText.gold(s, size: 15),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Tag.rarity(rarity),
                    ],
                  ),
                  if (item.note.isNotEmpty)
                    Text(item.note, style: UiText.dim(s, size: 11)),
                  for (final l in _weaponLines)
                    Text(l, style: UiText.body(s, size: 11)),
                  if (item.stats.lines.isNotEmpty)
                    Text(
                      item.stats.lines.join('   '),
                      style: UiText.body(s, size: 11),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (worn)
                  const Tag('EQUIPPED', Color(0xFF9AD88A), size: 11)
                else if (owned)
                  PlankButton(
                    label: 'Equip',
                    height: 34,
                    onPressed: () {
                      final m = shop.wear(item);
                      if (m != null) toastApeiron(context, m);
                    },
                  )
                else
                  PlankButton(
                    label: '${item.price}',
                    primary: true,
                    height: 34,
                    trailing: const Padding(
                      padding: EdgeInsets.only(left: 4),
                      child: UiIconView(UiIcon.aperon, size: 20),
                    ),
                    onPressed: locked || hero.aperon < item.price
                        ? null
                        : () => toastApeiron(
                            context,
                            shop.buyGear(item) ?? 'Bought ${item.name}.',
                          ),
                  ),
                if (!owned && item.reachRoom > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        UiIconView(
                          locked ? UiIcon.padlock : UiIcon.door,
                          size: 13,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          'Reach room ${item.reachRoom}',
                          style: UiText.body(s, size: 10).copyWith(
                            color: locked
                                ? const Color(0xFFFF8A60)
                                : const Color(0xFF9AD88A),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
