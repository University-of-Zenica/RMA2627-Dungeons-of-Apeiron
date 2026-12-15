import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../../game/combat/attack_style.dart';
import '../../../game/combat/gear.dart';
import '../../character/domain/character_class.dart';
import '../../character/presentation/pixel_art.dart';
import '../../shop/data/shop_controller.dart';

/// The hero with their three gear slots on the left, the Aperon shop for
/// weapons, armor and trinkets on the right.
class ArmoryScreen extends ConsumerWidget {
  const ArmoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hero = ref.watch(characterProvider);
    if (hero == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Armory')),
        body: const Center(child: Text('Create a hero first.')),
      );
    }
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          toolbarHeight: 44,
          title: Text('Armory  -  ${hero.aperon} Aperon'),
        ),
        body: SafeArea(
          child: Row(
            children: [
              SizedBox(width: 250, child: _HeroPanel(hero)),
              const VerticalDivider(width: 1, color: AppColors.stoneLight),
              Expanded(
                child: Column(
                  children: [
                    const TabBar(
                      tabs: [
                        Tab(height: 38, text: 'Weapons'),
                        Tab(height: 38, text: 'Armor'),
                        Tab(height: 38, text: 'Trinkets'),
                      ],
                    ),
                    Expanded(
                      child: TabBarView(
                        children: [
                          for (final slot in GearSlot.values)
                            _Stock(hero: hero, slot: slot),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _small = TextStyle(fontSize: 12, color: AppColors.parchment);

void _say(BuildContext context, String? message) {
  if (message == null) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
    );
}

class _HeroPanel extends ConsumerWidget {
  const _HeroPanel(this.hero);
  final PlayerCharacter hero;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = hero.characterClass;
    final worn = hero.loadout;
    final s = worn.stats;
    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        Row(
          children: [
            HeroPortrait(hero, size: 84),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hero.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: AppColors.gold, fontSize: 18),
                  ),
                  Text(c.displayName, style: _small),
                  Text('Best room ${hero.bestRoom}', style: _small),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final slot in GearSlot.values)
          _SlotTile(
            slot: slot,
            item: worn.inSlot(slot),
            onRemove: slot == GearSlot.weapon || worn.inSlot(slot) == null
                ? null
                : () => _say(
                    context,
                    ref.read(shopActionsProvider).takeOff(slot),
                  ),
          ),
        if (hero.run != null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 4),
            child: Text(
              'Gear is locked until the paused run ends.',
              style: TextStyle(fontSize: 12, color: Color(0xFFE0A060)),
            ),
          ),
        const SizedBox(height: 6),
        Text(
          'Health ${c.hp + s.hp}    Mana ${c.mp + s.mp}\n'
          'Attack ${(c.attack * (1 + s.damage)).round()}    '
          'Defence ${c.defense}',
          style: const TextStyle(fontSize: 13, color: AppColors.parchment),
        ),
        for (final line in s.lines)
          Text('•  $line', style: const TextStyle(fontSize: 12, height: 1.35)),
      ],
    );
  }
}

class _SlotTile extends StatelessWidget {
  const _SlotTile({required this.slot, required this.item, this.onRemove});
  final GearSlot slot;
  final GearItem? item;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(vertical: 3),
    padding: const EdgeInsets.all(5),
    decoration: BoxDecoration(
      color: AppColors.stone,
      border: Border.all(
        color: item == null ? AppColors.stoneLight : AppColors.gold,
        width: 1.5,
      ),
      borderRadius: BorderRadius.circular(5),
    ),
    child: Row(
      children: [
        SizedBox.square(
          dimension: 40,
          child: item == null
              ? const Icon(Icons.add, color: AppColors.stoneLight)
              : GearIcon(item!),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                slot.label,
                style: const TextStyle(fontSize: 11, color: AppColors.gold),
              ),
              Text(
                item?.name ?? 'Empty',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _small.copyWith(fontSize: 13),
              ),
            ],
          ),
        ),
        if (onRemove != null)
          IconButton(
            tooltip: 'Take off',
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, size: 18),
            onPressed: onRemove,
          ),
      ],
    ),
  );
}

class _Stock extends StatelessWidget {
  const _Stock({required this.hero, required this.slot});
  final PlayerCharacter hero;
  final GearSlot slot;

  @override
  Widget build(BuildContext context) => ListView(
    key: PageStorageKey(slot),
    padding: const EdgeInsets.all(8),
    children: [
      for (final item in kGear)
        if (item.slot == slot && item.fits(hero.characterClass))
          _GearCard(hero: hero, item: item),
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
    return [
      'Damage ${(s.dps * 100).round()}%/s   '
          '${s.attacksPerSecond.toStringAsFixed(1)} attacks/s   '
          '${s.shot == null ? 'Reach ${s.combo.first.reach.round()}' : 'Range ${s.aimRange.round()}'}',
      if (finisher.pierce > 0) 'Finisher pierces ${finisher.pierce} enemies',
      if (s.trait != WeaponTrait.none)
        '${s.trait.label}: ${s.trait.description}',
    ];
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shop = ref.read(shopActionsProvider);
    final owned = hero.owns(item);
    final worn = hero.loadout.inSlot(item.slot)?.id == item.id;
    final locked = !owned && hero.bestRoom < item.reachRoom;
    final compact = FilledButton.styleFrom(
      minimumSize: const Size(92, 36),
      padding: const EdgeInsets.symmetric(horizontal: 8),
    );
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: worn
          ? const RoundedRectangleBorder(
              side: BorderSide(color: AppColors.gold, width: 2),
              borderRadius: BorderRadius.all(Radius.circular(4)),
            )
          : null,
      child: Opacity(
        opacity: locked ? 0.6 : 1,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              GearIcon(item, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.name,
                      style: const TextStyle(
                        color: AppColors.gold,
                        fontSize: 15,
                      ),
                    ),
                    if (item.note.isNotEmpty) Text(item.note, style: _small),
                    for (final l in _weaponLines) Text(l, style: _small),
                    if (item.stats.lines.isNotEmpty)
                      Text(item.stats.lines.join('   '), style: _small),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                children: [
                  if (worn)
                    const Text(
                      'Equipped',
                      style: TextStyle(color: AppColors.gold),
                    )
                  else if (owned)
                    FilledButton(
                      style: compact,
                      onPressed: () => _say(context, shop.wear(item)),
                      child: const Text('Equip'),
                    )
                  else
                    FilledButton(
                      style: compact,
                      onPressed: locked || hero.aperon < item.price
                          ? null
                          : () => _say(
                              context,
                              shop.buyGear(item) ?? 'Bought ${item.name}.',
                            ),
                      child: Text('${item.price} Ap'),
                    ),
                  if (!owned && item.reachRoom > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        'Reach room ${item.reachRoom}',
                        style: TextStyle(
                          fontSize: 11,
                          color: locked
                              ? const Color(0xFFE08060)
                              : const Color(0xFF9AD88A),
                        ),
                      ),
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
