import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../game/apeiron_game.dart';
import '../../../game/art/sfx.dart';
import '../../../game/combat/gear.dart';
import '../../../game/combat/progression.dart';
import '../../../game/combat/run_save.dart';
import '../../../game/combat/upgrades.dart';
import '../../../game/combat/utility_items.dart';
import '../../../game/coop/coop_link.dart';
import '../../../game/coop/coop_transport.dart';
import '../../../game/generation/room_blueprint.dart';
import '../../auth/data/auth_repository.dart';
import '../../character/domain/character_class.dart';
import '../../character/presentation/pixel_art.dart';
import '../../multiplayer/data/coop_lobby_repository.dart';
import '../../shop/data/shop_controller.dart';
import '../../shop/domain/cosmetics.dart';
import '../../../ui/gui_scale.dart';
import '../../../ui/widgets.dart';
import '../../settings/data/ui_settings.dart';
import '../../settings/presentation/settings_dialog.dart';
import 'admin_panel.dart';

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key, this.coop});

  /// Set when this run is a co-op session.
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

  /// Co-op: this hero has fallen and watches the others.
  bool _spectating = false;
  Timer? _spectateTicker;
  late final bool _admin;

  @override
  void initState() {
    super.initState();
    _roster = ref.read(rosterProvider.notifier);
    final hero = ref.read(characterProvider);
    _heroId = hero?.id;
    final c = hero?.characterClass ?? CharacterClass.warrior;
    _admin = ref.read(authControllerProvider)?.isAdmin ?? false;
    final coop = widget.coop;
    final run = coop == null ? hero?.run : hero?.coopRun(coop.sessionId)?.run;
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
              name: hero?.name ?? 'Hero',
              transport: ref.read(coopLobbyProvider).transport(
                coop.code,
                coop.slot,
                [for (final m in coop.members) m.slot],
              ),
            ),
      partyStart: coop?.partySize,
      onCoopEnd: _onCoopEnd,
      onPartyWiped: _onPartyWiped,
      onRevived: _onRevived,
      onPartnerLeft: _onPartnerLeft,
      maxHp: c.hp,
      maxMp: c.mp,
      characterClass: c,
      attackPower: c.attack,
      defense: c.defense,
      speed: c.speed * 0.75,
      gear: hero?.worn ?? const [],
      upgrades: hero?.upgrades ?? const HeroUpgrades(),
      heroColor: tintById(hero?.tint ?? 'crimson').color,
      skin: ref.read(uiSkinProvider),
      hudLayout: ref.read(uiSettingsProvider).hud,
      onInspect: _inspect,
      onAskSideRoom: _askSideRoom,
      onDeath: _onDeath,
      onShop: _onShop,
      onCheckpoint: _onCheckpoint,
    );
  }

  void _onCheckpoint(RunSave save) {
    final coop = widget.coop;
    if (coop == null) return _bank(save: save);
    _bank(
      coopSave: CoopRunSave(
        id: coop.sessionId,
        host: coop.role == CoopRole.host,
        party: coop.partners,
        run: save,
      ),
    );
  }

  /// Adds what was earned since the last call to the hero, and stores or
  /// clears the paused run.
  void _bank({
    RunSave? save,
    bool endRun = false,
    CoopRunSave? coopSave,
    bool endCoop = false,
  }) {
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
    final sid = widget.coop?.sessionId;
    if (coopSave != null) hero = hero.withCoopRun(coopSave);
    if (endCoop && sid != null) hero = hero.withoutCoopRun(sid);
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
    _inspectTimer?.cancel();
    _spectateTicker?.cancel();
    final coop = widget.coop;
    if (coop != null && coop.role == CoopRole.host) {
      final lobby = ref.read(coopLobbyProvider);
      // Say goodbye first, then take the room down.
      unawaited(
        (_game.coop?.close() ?? Future<void>.value()).whenComplete(
          () => lobby.closeRoom(coop.code),
        ),
      );
    }
    Music.stop();
    super.dispose();
  }

  bool _exited = false;

  void _exit({bool endCoop = false}) {
    if (_exited) return;
    _exited = true;
    // Single-player runs are stored at checkpoints, on death and on leaving.
    if (widget.coop != null) _bank(endCoop: endCoop);
    context.pop();
  }

  /// Co-op back button: a guest who leaves cannot come back; the host's
  /// leaving pauses the session at its last save.
  Future<void> _leaveCoop() async {
    final coop = widget.coop!;
    final host = coop.role == CoopRole.host;
    final saved = _roster.roster.active?.coopRun(coop.sessionId);
    _dialogOpen = true;
    final leave = await askApeiron(
      context,
      title: 'Leave the session?',
      message: host
          ? saved == null
                ? 'The dungeon ends for everyone. Nothing is saved yet: '
                      'a session is saved after every boss.'
                : 'The dungeon ends for everyone. You can resume it '
                      'together later from the Co-op screen, after room '
                      '${saved.run.room + 1}.'
          : 'You cannot rejoin this session, and your place in its '
                'save is given up. Your Aperon is kept.',
      confirm: 'Leave',
      cancel: 'Stay',
      danger: true,
    );
    _dialogOpen = false;
    if (!mounted || !leave) return;
    _exit(endCoop: !host);
  }

  /// Back button. Single player: safe right after a boss and at the merchant,
  /// anywhere else the run is lost, so ask first.
  Future<void> _leave() async {
    if (_dialogOpen) return;
    if (widget.coop != null) return _leaveCoop();
    if (_game.player.isDead) return _exit();
    _dialogOpen = true;
    _game.pauseEngine();
    final safe = _game.canLeaveSafely;
    final leave = await askApeiron(
      context,
      title: safe ? 'Leave the dungeon?' : 'Your progress will be lost!',
      message: safe
          ? 'Your progress is saved. Next time you continue right here, '
                'after room ${_game.roomIndex + 1}.'
          : 'Leaving now ends this run and sends you back to room 1. You '
                'can only leave safely after a boss fight, either in the '
                'boss room or at the merchant behind it.\n\n'
                'Your Aperon is kept.',
      confirm: safe ? 'Leave' : 'Leave and lose the run',
      cancel: 'Stay',
      danger: !safe,
    );
    _dialogOpen = false;
    if (!mounted) return;
    if (!leave) return _game.resumeEngine();
    safe ? _bank(save: _game.snapshot()) : _bank(endRun: true);
    _exit();
  }

  /// The hero stepped on a side-room stairwell: go down or stay?
  Future<bool> _askSideRoom(RoomPurpose purpose) async {
    if (!mounted || _dialogOpen) return false;
    _dialogOpen = true;
    if (widget.coop == null) _game.pauseEngine();
    final go = await askApeiron(
      context,
      title: 'A hidden stairwell',
      message:
          '${switch (purpose) {
            RoomPurpose.treasure => 'The stairs lead down to a treasure vault.',
            RoomPurpose.shrine => 'The stairs lead down to an old shrine.',
            RoomPurpose.challenge => 'Something waits below: a challenge room with extra monsters and extra loot.',
            _ => 'The stairs lead down to a side room.',
          }}\n\nTake the stairs?'
          '${widget.coop == null ? '' : ' Your party goes with you.'}',
      confirm: 'Go down',
      cancel: 'Stay',
    );
    _dialogOpen = false;
    if (mounted && widget.coop == null) _game.resumeEngine();
    return go;
  }

  /// Settings over a paused game (a partner keeps playing in co-op).
  Future<void> _openSettings() async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    if (widget.coop == null) _game.pauseEngine();
    await showSettings(context, inRun: true);
    _dialogOpen = false;
    if (mounted) _game.resumeEngine();
  }

  Future<void> _openAdmin() async {
    if (_dialogOpen) return;
    _dialogOpen = true;
    if (widget.coop == null) _game.pauseEngine();
    await showAdminPanel(context, _game);
    _dialogOpen = false;
    if (mounted) {
      _game.resumeEngine();
      setState(() {}); // the button glows while god mode is on
    }
  }

  void _onCoopEnd() {
    if (!mounted || _exited) return;
    tellApeiron(
      context,
      title: 'Session over',
      message:
          'The host left or the connection was lost. If the session was '
          'saved after a boss, the host can resume it and you can join again.',
      button: 'Return',
      icon: UiIcon.torches,
      dismissible: false,
    ).then((_) => _exit());
  }

  void _onDeath() {
    if (!mounted) return;
    if (widget.coop != null) {
      // Co-op keeps going while a partner stands: watch them.
      setState(() => _spectating = true);
      _spectateTicker ??= Timer.periodic(
        const Duration(milliseconds: 500),
        (_) => mounted ? setState(() {}) : null,
      );
      return;
    }
    _bank(endRun: true);
    _runSummary('You have fallen').then((_) => _exit());
  }

  void _onRevived() {
    if (!mounted) return;
    _spectateTicker?.cancel();
    _spectateTicker = null;
    setState(() => _spectating = false);
  }

  void _onPartnerLeft(String name) {
    if (!mounted) return;
    toastApeiron(context, '$name left the dungeon.', icon: UiIcon.door);
  }

  /// Co-op: every hero is down. The session and its save are over.
  void _onPartyWiped() {
    if (!mounted || _exited) return;
    _spectateTicker?.cancel();
    _runSummary('The party has fallen').then((_) => _exit(endCoop: true));
  }

  /// End of a run: where it ended and what it earned.
  Future<void> _runSummary(String title) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: Colors.black.withValues(alpha: .7),
    builder: (ctx) {
      final s = ctx.skin;
      Widget line(UiIcon icon, String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            UiIconView(icon, size: 26),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: UiText.body(s, size: 15))),
            Text(value, style: UiText.gold(s, size: 17)),
          ],
        ),
      );
      return ApeironDialog(
        title: title,
        maxWidth: 380,
        actions: [
          PlankButton(
            label: 'Return',
            primary: true,
            height: 40,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const UiIconView(UiIcon.skull, size: 46),
            const SizedBox(height: 6),
            line(UiIcon.door, 'Room', '${_game.roomIndex + 1}'),
            line(UiIcon.swords, 'Enemies slain', '${_game.kills}'),
            line(UiIcon.aperon, 'Aperon earned', '${_game.aperon}'),
          ],
        ),
      );
    },
  );

  /// Loot the player tapped on the floor, shown in a card for a while.
  LootDrop? _inspected;
  Timer? _inspectTimer;

  void _inspect(LootDrop drop) {
    _inspectTimer?.cancel();
    setState(() => _inspected = drop);
    Sfx.play('click', volume: .4);
    _inspectTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _inspected = null);
    });
  }

  /// Pauses the game (unless a partner is playing) behind a panel.
  Future<void> _panel(
    String title,
    Widget Function(StateSetter refresh) build, {
    double maxWidth = 640,
  }) async {
    if (!mounted || _dialogOpen) return;
    _dialogOpen = true;
    if (widget.coop == null) _game.pauseEngine();
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .6),
      builder: (ctx) => ApeironDialog(
        title: title,
        maxWidth: maxWidth,
        onClose: () => Navigator.of(ctx).pop(),
        child: StatefulBuilder(builder: (_, refresh) => build(refresh)),
      ),
    );
    _dialogOpen = false;
    if (mounted) _game.resumeEngine();
  }

  void _onShop() => _panel(
    'Wandering Merchant',
    (refresh) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Potions and tricks for the road ahead.',
                style: UiText.dim(context.skin, size: 12),
              ),
            ),
            CurrencyChip(amount: _game.gold, icon: UiIcon.coin, label: 'gold'),
          ],
        ),
        const SizedBox(height: 6),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(right: 8),
            children: [
              for (final item in _game.merchantOffers)
                _ItemRow(
                  item: item,
                  count: _game.bag.countOf(item.id),
                  button: '${item.priceAt(_game.roomIndex)}',
                  buttonIcon: UiIcon.coin,
                  onPressed:
                      _game.gold >= item.priceAt(_game.roomIndex) &&
                          _game.bag.canAdd(item)
                      ? () => refresh(() => _game.buy(item))
                      : null,
                ),
            ],
          ),
        ),
      ],
    ),
  );

  void _openBag() {
    var picked = 0;
    _panel('Bag', maxWidth: 600, (refresh) {
      final s = context.skin;
      final entries = _game.bag.items.entries.toList();
      if (picked >= entries.length) picked = 0;
      final worn = _game.loadout;
      final chosen = entries.isEmpty ? null : utilityById(entries[picked].key);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Belt', style: UiText.gold(s, size: 14)),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (var i = 0; i < Bag.slots; i++)
                          if (i < entries.length)
                            ItemSlot(
                              size: 54,
                              selected: i == picked,
                              count: entries[i].value,
                              rarity: Rarity.ofWeight(
                                utilityById(entries[i].key)!.rarity,
                              ),
                              onTap: () => refresh(() => picked = i),
                              child: UtilityIcon(
                                utilityById(entries[i].key)!,
                                size: 34,
                              ),
                            )
                          else
                            const ItemSlot(size: 54),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Worn', style: UiText.gold(s, size: 14)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      for (final slot in GearSlot.values)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Tooltip(
                            message: switch (worn.inSlot(slot)) {
                              final item? =>
                                '${slot.label}: ${item.name}'
                                    '${item.stats.lines.isEmpty ? '' : '\n${item.stats.lines.join('\n')}'}',
                              null => '${slot.label}: empty',
                            },
                            child: ItemSlot(
                              size: 54,
                              rarity: switch (worn.inSlot(slot)) {
                                final item? => gearRarity(item),
                                null => null,
                              },
                              child: switch (worn.inSlot(slot)) {
                                final item? => GearIcon(item, size: 36),
                                null => null,
                              },
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          InsetBox(
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
            child: chosen == null
                ? Text(
                    'Empty. Monsters drop potions now and then, and the '
                    'merchant behind every boss sells them.',
                    style: UiText.body(s, size: 13),
                  )
                : Row(
                    children: [
                      UtilityIcon(chosen, size: 36),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    chosen.name,
                                    style: UiText.gold(s, size: 15),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Tag.rarity(Rarity.ofWeight(chosen.rarity)),
                              ],
                            ),
                            Text(
                              chosen.description,
                              style: UiText.body(s, size: 12),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PlankButton(
                            label: 'Use',
                            primary: true,
                            height: 36,
                            width: 92,
                            onPressed: chosen.effect == UtilityEffect.revive
                                ? null
                                : () => refresh(() => _game.useItem(chosen.id)),
                          ),
                          const SizedBox(height: 6),
                          PlankButton(
                            label: 'Drop',
                            icon: UiIcon.trash,
                            height: 32,
                            width: 92,
                            fontSize: 13,
                            onPressed: () =>
                                refresh(() => _game.dropItem(chosen.id)),
                          ),
                        ],
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              CurrencyChip(
                amount: _game.gold,
                icon: UiIcon.coin,
                label: 'gold',
                height: 30,
              ),
            ],
          ),
        ],
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    // Control settings take effect at once, even mid-run.
    ref.listen(
      uiSettingsProvider.select((s) => s.hud),
      (_, hud) => _game.applyHudLayout(hud),
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            // The dungeon keeps its own size; its buttons have a setting.
            GuiUnscaled(
              scale: ref.watch(uiSettingsProvider.select((s) => s.guiScale)),
              child: GameWidget(game: _game),
            ),
            if (_inspected case final drop?)
              Positioned(
                left: 0,
                right: 0,
                bottom: 68,
                child: Center(
                  child: GestureDetector(
                    onTap: () => setState(() => _inspected = null),
                    child: _LootCard(drop),
                  ),
                ),
              ),
            SafeArea(
              child: Align(
                alignment: Alignment.topRight,
                child: Padding(
                  padding: const EdgeInsets.all(6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_admin) ...[
                        RoundButton(
                          icon: UiIcon.crown,
                          size: 40,
                          glow: _game.godMode,
                          tooltip: 'Admin',
                          onPressed: _openAdmin,
                        ),
                        const SizedBox(width: 6),
                      ],
                      RoundButton(
                        icon: UiIcon.backpack,
                        size: 40,
                        tooltip: 'Bag',
                        onPressed: _openBag,
                      ),
                      const SizedBox(width: 6),
                      RoundButton(
                        icon: UiIcon.gear,
                        size: 40,
                        tooltip: 'Settings',
                        onPressed: _openSettings,
                      ),
                      const SizedBox(width: 6),
                      RoundButton(
                        icon: UiIcon.logout,
                        size: 40,
                        tooltip: 'Leave dungeon',
                        onPressed: _leave,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_spectating) _spectateBar(),
          ],
        ),
      ),
    );
  }
}

extension on _GameScreenState {
  Widget _spectateBar() {
    final s = context.skin;
    final name = _game.spectatingName;
    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Board(
            thickness: 8,
            decor: false,
            padding: const EdgeInsets.fromLTRB(10, 2, 4, 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const UiIconView(UiIcon.skull, size: 24),
                const SizedBox(width: 8),
                Text(
                  name == null
                      ? 'You have fallen.'
                      : 'You have fallen. Watching $name.',
                  style: UiText.body(s, size: 14),
                ),
                const SizedBox(width: 6),
                const Tooltip(
                  message: 'Beating a superboss revives every fallen hero.',
                  child: UiIconView(UiIcon.info, size: 20),
                ),
                const SizedBox(width: 8),
                PlankButton(
                  label: 'Next',
                  height: 32,
                  onPressed: _game.cycleSpectate,
                ),
                const SizedBox(width: 6),
                PlankButton(label: 'Leave', height: 32, onPressed: _leave),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Merchant row: item picture, name, rarity, description and price.
/// What a tapped piece of floor loot is and does.
class _LootCard extends StatelessWidget {
  const _LootCard(this.drop);
  final LootDrop drop;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final item = drop.item;
    final (String name, String text, Widget icon) = switch (drop.kind) {
      LootKind.item => (
        item!.name,
        item.description,
        UtilityIcon(item, size: 34),
      ),
      LootKind.gold => (
        '${drop.amount} gold',
        'Spent at the merchant behind every boss. Lost when the run ends.',
        const UiIconView(UiIcon.coins, size: 34),
      ),
      LootKind.heart => (
        'Heart',
        'Restores ${drop.amount}% of your health.',
        const UiIconView(UiIcon.heart, size: 34),
      ),
      LootKind.blessing => (
        'Shrine blessing',
        'Heals you fully and adds ${drop.amount} attack for this run.',
        const UiIconView(UiIcon.star, size: 34),
      ),
    };
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 380),
      child: Board(
        thickness: 7,
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ItemSlot(
              size: 48,
              rarity: item == null ? null : Rarity.ofWeight(item.rarity),
              child: icon,
            ),
            const SizedBox(width: 10),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(name, style: UiText.gold(s, size: 15)),
                      ),
                      if (item != null) ...[
                        const SizedBox(width: 6),
                        Tag.rarity(Rarity.ofWeight(item.rarity)),
                      ],
                    ],
                  ),
                  Text(text, style: UiText.body(s, size: 12)),
                  Text(
                    item == null
                        ? 'Walk over it to take it.'
                        : 'Walk over it to put it in your bag.',
                    style: UiText.dim(s, size: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.item,
    required this.count,
    required this.button,
    required this.onPressed,
    this.buttonIcon,
  });
  final UtilityItem item;
  final int count;
  final String button;
  final UiIcon? buttonIcon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final rarity = Rarity.ofWeight(item.rarity);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InsetBox(
        padding: const EdgeInsets.fromLTRB(6, 5, 8, 5),
        child: Row(
          children: [
            ItemSlot(
              size: 50,
              rarity: rarity,
              count: count > 0 ? count : null,
              child: UtilityIcon(item, size: 32),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(item.name, style: UiText.gold(s, size: 14)),
                      ),
                      const SizedBox(width: 6),
                      Tag.rarity(rarity),
                      if (count > 0) ...[
                        const SizedBox(width: 6),
                        Text(
                          '$count / ${item.stack}',
                          style: UiText.dim(s, size: 11),
                        ),
                      ],
                    ],
                  ),
                  Text(item.description, style: UiText.body(s, size: 12)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PlankButton(
              label: button,
              primary: true,
              height: 36,
              trailing: buttonIcon == null
                  ? null
                  : Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: UiIconView(buttonIcon!, size: 20),
                    ),
              onPressed: onPressed,
            ),
          ],
        ),
      ),
    );
  }
}
