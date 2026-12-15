import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../game/apeiron_game.dart';
import '../../../game/art/sfx.dart';
import '../../../game/combat/equipment.dart';
import '../../../game/combat/shop.dart';
import '../../../game/coop/coop_link.dart';
import '../../../game/coop/coop_transport.dart';
import '../../multiplayer/data/coop_lobby_repository.dart';
import '../../character/domain/character_class.dart';
import '../../shop/domain/cosmetics.dart';

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key, this.coop});

  /// Set when this run is a 2-player co-op session.
  final CoopSessionArgs? coop;

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  late final ApeironGame _game;
  late final CharacterController _characters;

  @override
  void initState() {
    super.initState();
    _characters = ref.read(characterProvider.notifier);
    final c = ref.read(characterProvider)?.characterClass;
    final coop = widget.coop;
    _game = ApeironGame(
      useArt: true,
      // A new dungeon every run (co-op partners share the host's seed).
      seed: coop?.seed ?? DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF,
      coop: coop == null
          ? null
          : CoopLink(
              role: coop.role,
              transport: ref
                  .read(coopLobbyProvider)
                  .transport(coop.code, coop.role),
            ),
      onCoopEnd: _onCoopEnd,
      maxHp: c?.hp ?? 100,
      maxMp: c?.mp ?? 50,
      characterClass: c ?? CharacterClass.warrior,
      attackPower: c?.attack ?? 10,
      defense: c?.defense ?? 5,
      speed: (c?.speed ?? 110) * 0.75,
      heroColor: tintById(ref.read(characterProvider)?.tint ?? 'crimson').color,
      onDeath: _onDeath,
      onVictory: _onVictory,
      onShop: _onShop,
    );
  }

  @override
  void dispose() {
    final hero = _characters.hero;
    if (hero != null) {
      _characters.update(
        hero.copyWith(
          level: _game.level > hero.level ? _game.level : hero.level,
          gold: hero.gold + _game.gold,
          bestRoom: _game.roomIndex + 1 > hero.bestRoom
              ? _game.roomIndex + 1
              : hero.bestRoom,
        ),
      );
    }
    final coop = widget.coop;
    if (coop != null && coop.role == CoopRole.host) {
      ref.read(coopLobbyProvider).closeRoom(coop.code);
    }
    Sfx.stopAmbient();
    super.dispose();
  }

  void _onCoopEnd({required bool victory}) {
    if (!mounted) return;
    if (victory) return _onVictory();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Partner left'),
        content: const Text('The host left the dungeon.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.pop();
            },
            child: const Text('Return'),
          ),
        ],
      ),
    );
  }

  void _onShop() {
    if (!mounted) return;
    _game.pauseEngine();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text('Wandering Merchant  -  ${_game.gold} gold'),
          content: SizedBox(
            width: 360,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final item in kShopItems)
                  ListTile(
                    dense: true,
                    title: Text(item.name),
                    subtitle: Text(item.description),
                    trailing: FilledButton(
                      onPressed: _game.gold >= item.price
                          ? () => setState(() => _game.buy(item))
                          : null,
                      child: Text('${item.price} g'),
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(ctx).pop();
                _game.resumeEngine();
              },
              child: const Text('Leave'),
            ),
          ],
        ),
      ),
    );
  }

  void _openInventory() {
    _game.pauseEngine();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) {
          final inv = _game.inventory;
          final p = _game.player;
          return AlertDialog(
            title: Text(
              'Inventory  -  Lv ${_game.level}  ATK ${p.attackPower}  '
              'DEF ${p.defense}  HP ${p.maxHp}  MP ${p.maxMp}',
              style: const TextStyle(fontSize: 15),
            ),
            content: SizedBox(
              width: 400,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (final slot in EquipSlot.values)
                      ListTile(
                        dense: true,
                        title: Text(
                          '${slot.name}: ${inv.equippedIn(slot)?.name ?? '-'}',
                        ),
                        subtitle: Text(inv.equippedIn(slot)?.summary ?? ''),
                        trailing: inv.equippedIn(slot) == null
                            ? null
                            : TextButton(
                                onPressed: () =>
                                    setState(() => _game.unequip(slot)),
                                child: const Text('Unequip'),
                              ),
                      ),
                    const Divider(),
                    if (inv.bag.isEmpty)
                      const Text('Bag is empty. Defeat enemies to find gear.'),
                    for (final i in inv.bag.toList())
                      ListTile(
                        dense: true,
                        title: Text(kEquipment[i].name),
                        subtitle: Text(
                          '${kEquipment[i].slot.name}  ${kEquipment[i].summary}',
                        ),
                        trailing: FilledButton(
                          onPressed: () => setState(() => _game.equip(i)),
                          child: const Text('Equip'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  _game.resumeEngine();
                },
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _onVictory() {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Dungeon conquered'),
        content: Text('Enemies slain: ${_game.kills}   Gold: ${_game.gold}'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.pop();
            },
            child: const Text('Return'),
          ),
        ],
      ),
    );
  }

  void _onDeath() {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('You have fallen'),
        content: Text('Enemies slain: ${_game.kills}'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.pop();
            },
            child: const Text('Return'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          GameWidget(game: _game),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    tooltip: 'Leave dungeon',
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => context.pop(),
                  ),
                  IconButton(
                    tooltip: 'Inventory',
                    icon: const Icon(Icons.backpack),
                    onPressed: _openInventory,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
