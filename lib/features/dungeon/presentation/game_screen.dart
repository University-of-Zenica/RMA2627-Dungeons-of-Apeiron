import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_theme.dart';
import '../../../game/apeiron_game.dart';
import '../../../game/art/sfx.dart';
import '../../../game/combat/gear.dart';
import '../../../game/combat/run_save.dart';
import '../../../game/combat/utility_items.dart';
import '../../../game/coop/coop_link.dart';
import '../../../game/coop/coop_transport.dart';
import '../../character/domain/character_class.dart';
import '../../character/presentation/pixel_art.dart';
import '../../multiplayer/data/coop_lobby_repository.dart';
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
  late final RosterController _roster;
  late final String? _heroId;

  /// Aperon already added to the hero.
  int _banked = 0;
  int _bossesCounted = 0;
  bool _dialogOpen = false;

  @override
  void initState() {
    super.initState();
    _roster = ref.read(rosterProvider.notifier);
    final hero = ref.read(characterProvider);
    _heroId = hero?.id;
    final c = hero?.characterClass ?? CharacterClass.warrior;
    final coop = widget.coop;
    final run = coop == null ? hero?.run : null;
    _game = ApeironGame(
      useArt: true,
      // A new dungeon every run (co-op partners share the host's seed).
      seed:
          coop?.seed ??
          run?.seed ??
          DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF,
      resume: run,
      coop: coop == null
          ? null
          : CoopLink(
              role: coop.role,
              transport: ref
                  .read(coopLobbyProvider)
                  .transport(coop.code, coop.role),
            ),
      onCoopEnd: _onCoopEnd,
      maxHp: c.hp,
      maxMp: c.mp,
      characterClass: c,
      attackPower: c.attack,
      defense: c.defense,
      speed: c.speed * 0.75,
      gear: hero?.worn ?? const [],
      heroColor: tintById(hero?.tint ?? 'crimson').color,
      onDeath: _onDeath,
      onShop: _onShop,
      onCheckpoint: (save) => _bank(save: save),
    );
  }

  /// Adds what was earned since the last call to the hero, and stores or
  /// clears the paused run.
  void _bank({RunSave? save, bool endRun = false}) {
    PlayerCharacter? hero;
    for (final h in _roster.roster.heroes) {
      if (h.id == _heroId) hero = h;
    }
    if (hero == null) return;
    final earned = _game.aperon - _banked;
    _banked = _game.aperon;
    final bosses = _game.bossesSlain - _bossesCounted;
    _bossesCounted = _game.bossesSlain;
    final room = _game.roomIndex + 1;
    _roster.update(
      hero.copyWith(
        level: _game.level > hero.level ? _game.level : null,
        aperon: hero.aperon + earned,
        bossesSlain: hero.bossesSlain + bosses,
        bestRoom: room > hero.bestRoom ? room : null,
        run: save,
        clearRun: endRun,
      ),
    );
  }

  @override
  void dispose() {
    final coop = widget.coop;
    if (coop != null && coop.role == CoopRole.host) {
      ref.read(coopLobbyProvider).closeRoom(coop.code);
    }
    Sfx.stopAmbient();
    super.dispose();
  }

  void _exit() {
    // Single-player runs are stored at checkpoints, on death and on leaving.
    if (widget.coop != null) _bank();
    context.pop();
  }

  /// Back button. Single player: safe right after a boss and at the merchant,
  /// anywhere else the run is lost, so ask first.
  Future<void> _leave() async {
    if (_dialogOpen) return;
    if (widget.coop != null || _game.player.isDead) return _exit();
    _dialogOpen = true;
    _game.pauseEngine();
    final safe = _game.canLeaveSafely;
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          safe ? 'Leave the dungeon?' : 'Your progress will be lost!',
        ),
        content: Text(
          safe
              ? 'Your progress is saved. Next time you continue right here, '
                    'after room ${_game.roomIndex + 1}.'
              : 'Leaving now ends this run and sends you back to room 1. You '
                    'can only leave safely after a boss fight, either in the '
                    'boss room or at the merchant behind it.\n\n'
                    'Your Aperon is kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Stay'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              safe ? 'Leave' : 'Leave and lose the run',
              style: safe ? null : const TextStyle(color: Colors.redAccent),
            ),
          ),
        ],
      ),
    );
    _dialogOpen = false;
    if (!mounted) return;
    if (!(leave ?? false)) return _game.resumeEngine();
    safe ? _bank(save: _game.snapshot()) : _bank(endRun: true);
    _exit();
  }

  void _onCoopEnd() {
    if (!mounted) return;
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
              _exit();
            },
            child: const Text('Return'),
          ),
        ],
      ),
    );
  }

  void _onDeath() {
    if (!mounted) return;
    // Co-op keeps going while the partner lives; it is banked on leaving.
    if (widget.coop == null) _bank(endRun: true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('You have fallen'),
        content: Text(
          'Room ${_game.roomIndex + 1}\n'
          'Enemies slain: ${_game.kills}\n'
          'Aperon earned: ${_game.aperon}',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _exit();
            },
            child: const Text('Return'),
          ),
        ],
      ),
    );
  }

  /// Pauses the game (unless a partner is playing) behind a panel.
  Future<void> _panel(Widget Function(StateSetter refresh) build) async {
    if (!mounted || _dialogOpen) return;
    _dialogOpen = true;
    if (widget.coop == null) _game.pauseEngine();
    await showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 40, vertical: 14),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: StatefulBuilder(builder: (_, refresh) => build(refresh)),
        ),
      ),
    );
    _dialogOpen = false;
    if (mounted) _game.resumeEngine();
  }

  void _onShop() => _panel(
    (refresh) => _PanelBody(
      title: 'Wandering Merchant',
      trailing: '${_game.gold} gold',
      children: [
        for (final item in _game.merchantOffers)
          _ItemRow(
            item: item,
            count: _game.bag.countOf(item.id),
            button: '${item.priceAt(_game.roomIndex)} gold',
            onPressed:
                _game.gold >= item.priceAt(_game.roomIndex) &&
                    _game.bag.canAdd(item)
                ? () => refresh(() => _game.buy(item))
                : null,
          ),
      ],
    ),
  );

  void _openBag() => _panel((refresh) {
    final worn = _game.loadout;
    return _PanelBody(
      title: 'Bag',
      trailing: '${_game.gold} gold',
      children: [
        if (_game.bag.items.isEmpty)
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'Empty. Monsters drop potions now and then, and the merchant '
              'behind every boss sells them.',
            ),
          ),
        for (final e in _game.bag.items.entries.toList())
          _ItemRow(
            item: utilityById(e.key)!,
            count: e.value,
            button: 'Use',
            onPressed: utilityById(e.key)!.effect == UtilityEffect.revive
                ? null
                : () => refresh(() => _game.useItem(e.key)),
          ),
        const Divider(),
        for (final slot in GearSlot.values)
          if (worn.inSlot(slot) case final item?)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  GearIcon(item, size: 30),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${slot.label}: ${item.name}'
                      '${item.stats.lines.isEmpty ? '' : '  (${item.stats.lines.join(', ')})'}',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  });

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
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
                      onPressed: _leave,
                    ),
                    IconButton(
                      tooltip: 'Bag',
                      icon: const Icon(Icons.backpack),
                      onPressed: _openBag,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Title bar, scrolling content and a close button. Fits short screens.
class _PanelBody extends StatelessWidget {
  const _PanelBody({
    required this.title,
    required this.trailing,
    required this.children,
  });
  final String title;
  final String trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 8, 10),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: const TextStyle(fontSize: 19, color: AppColors.gold),
              ),
            ),
            Text(trailing, style: const TextStyle(color: AppColors.parchment)),
            IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close),
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(right: 8),
            children: children,
          ),
        ),
      ],
    ),
  );
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.count,
    required this.button,
    required this.onPressed,
  });
  final UtilityItem item;
  final int count;
  final String button;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        SizedBox(
          width: 38,
          child: PixelSprite(
            // Animated sprites are stored frame by frame.
            item.icon == 'bomb' ? 'bomb_f0' : item.icon,
            height: 32,
            recolor: item.recolor,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${item.name}${count > 0 ? '   $count / ${item.stack}' : ''}',
                style: const TextStyle(color: AppColors.gold),
              ),
              Text(item.description, style: const TextStyle(fontSize: 12)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(96, 36),
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          onPressed: onPressed,
          child: Text(button),
        ),
      ],
    ),
  );
}
