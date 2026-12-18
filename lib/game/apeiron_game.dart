import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame/input.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../features/character/domain/character_class.dart';
import 'art/game_art.dart';
import 'art/sfx.dart';
import 'combat/skills.dart';
import 'combat/attack_style.dart';
import 'combat/bosses.dart';
import 'combat/enemy_types.dart';
import 'combat/gear.dart';
import 'combat/progression.dart';
import 'combat/run_save.dart';
import 'combat/upgrades.dart';
import 'combat/utility_items.dart';
import 'components/action_button.dart';
import 'components/boss.dart';
import 'components/effects.dart';
import 'components/enemy.dart';
import 'components/hud.dart';
import 'components/hud_art.dart';
import 'components/floating_joystick.dart';
import 'components/hud_layout.dart';
import 'components/item_belt.dart';
import 'components/pickup.dart';
import 'components/player.dart';
import 'components/side_stairs.dart';
import 'components/skill_fx.dart';
import 'components/projectile.dart';
import 'coop/coop_link.dart';
import 'coop/coop_transport.dart';
import 'coop/remote_player.dart';
import 'skill_caster.dart';
import 'generation/dungeon_generator.dart';
import 'generation/room_blueprint.dart';
import 'generation/seeded_random.dart';
import 'world/room_view.dart';
import 'world/test_room.dart';
import '../ui/paint.dart';
import '../ui/skin.dart';

/// Room flow: Combat -> Cleared -> Unlocked -> Transition -> next room.
enum RoomPhase { combat, cleared, unlocked, transition }

/// Root Flame game: rooms, waves, hero actions, rewards and the camera.
class ApeironGame extends FlameGame with KeyboardEvents {
  ApeironGame({
    this.seed = 1,
    this.maxHp = 100,
    this.maxMp = 50,
    this.characterClass = CharacterClass.warrior,
    this.attackPower = 10,
    this.defense = 5,
    this.speed = 110,
    this.heroColor,
    this.gear = const [],
    this.resume,
    this.onDeath,
    this.onShop,
    this.onCheckpoint,
    this.coop,
    this.onCoopEnd,
    this.onPartyWiped,
    this.onRevived,
    this.onPartnerLeft,
    int? partyStart,
    this.useArt = false,
    this.skin = kStoneSkin,
    this.hudLayout = const HudLayout(),
    this.onInspect,
    this.onAskSideRoom,
    this.upgrades = HeroUpgrades.all,
  }) : _partyStart = partyStart ?? (coop == null ? 1 : 2),
       super(world: World());

  /// Load sprites and sounds (off in unit tests, which draw plain shapes).
  final bool useArt;

  /// Look of the HUD (the hero's interface skin).
  final UiSkin skin;

  /// Where the touch buttons sit and how big they are (from the settings).
  HudLayout hudLayout;

  /// New settings mid-run: shake and vibration are read when used, the
  /// joystick switches sides and the buttons are rebuilt where they belong.
  void applyHudLayout(HudLayout layout) {
    if (identical(layout, hudLayout)) return;
    final moved =
        layout.leftHanded != hudLayout.leftHanded ||
        layout.buttonScale != hudLayout.buttonScale ||
        !_samePositions(layout, hudLayout);
    hudLayout = layout;
    if (!moved || !isLoaded) return;
    joystick.mirrored = layout.leftHanded;
    joystick.onGameResize(size);
    final visible = joystick.isVisible;
    for (final b in camera.viewport.children.whereType<ActionButton>()) {
      b.removeFromParent();
    }
    final buttons = _buttons();
    for (final b in buttons) {
      b.isVisible = visible;
    }
    camera.viewport.addAll(buttons);
  }

  static bool _samePositions(HudLayout a, HudLayout b) {
    for (final c in HudControl.values) {
      if (a.centreOf(c) != b.centreOf(c)) return false;
    }
    return true;
  }

  /// A finger tapped loot on the floor: show what it is.
  final void Function(LootDrop drop)? onInspect;

  /// The hero stepped on a side-room stairwell: ask whether to go down.
  /// Gets the side room's purpose; without it the hero always goes.
  final Future<bool> Function(RoomPurpose purpose)? onAskSideRoom;

  /// Asks (through the UI) whether to take the side-room stairs; null
  /// when there is nobody to ask and the hero simply goes.
  Future<bool>? askSideRoom() {
    final side = plan.room(roomIndex).optional;
    final ask = onAskSideRoom;
    if (side == null || ask == null) return null;
    return ask(side.purpose);
  }

  /// Margins that put [c]'s centre where the layout says.
  EdgeInsets _marginOf(HudControl c) {
    final r = hudLayout.radiusOf(c);
    final o = hudLayout.centreOf(c);
    return hudLayout.leftHanded
        ? EdgeInsets.only(left: o.dx - r, bottom: o.dy - r)
        : EdgeInsets.only(right: o.dx - r, bottom: o.dy - r);
  }

  late final hudArt = HudArt(skin, bake: useArt);

  final int seed;
  final int maxHp;
  final int maxMp;
  final CharacterClass characterClass;

  /// Ids of the worn gear; it cannot be changed during a run.
  final List<String> gear;
  late final loadout = Loadout.of(characterClass, gear);

  /// Skill tree nodes and roots of the hero (everything, in tests).
  final HeroUpgrades upgrades;

  /// The weapon as its tree makes it.
  late final arms = WeaponBuild(loadout.weapon, upgrades);

  /// A node of the equipped weapon's tree is bought.
  bool weaponHas(TreeSlot s) => arms.has(s);
  bool perk(Perk p) => arms.perk(p);
  int rootLevel(RootKind k) => upgrades.root(k);

  GearStats get stats => _stats;
  late final GearStats _stats =
      arms.stats +
      (loadout.armor?.stats ?? const GearStats()) +
      (loadout.trinket?.stats ?? const GearStats()) +
      GearStats(mpRegen: RootBonus.mpRegen(rootLevel(RootKind.mana)));

  /// The equipped weapon's skill and the class's own move.
  late final Skill skill = skillOf(loadout.weapon.id, characterClass);
  late final ClassMove classMove = ClassMove.of(characterClass);
  late final move = MoveTuning(classMove, rootLevel(RootKind.special));

  // Tree effects that wait for the next hit.
  bool doubleNextHit = false, critNextHit = false;
  bool pactHeals = true, prisonShatters = true, prisonFrost = false;
  int pactRefund = 0;
  Enemy? _tenderTarget;
  int _tenderStacks = 0;
  bool _secondWindUsed = false;
  late final skills = SkillCaster(this);

  /// Illusions enemies go after (Mirror Self).
  final decoys = <Damageable>[];

  /// Seconds since the run started (game time).
  double clock = 0;

  // Skill states that change how the hero fights.
  double reapUntil = -1, pactUntil = -1;
  bool fists = false;
  double riposte = 0, prisonPower = 0;
  double _slowMo = 0;
  Vector2? _leapFrom, _leapTo;
  double _leapT = 0, _leapTime = 0;

  /// Continue this paused run instead of starting in the first room.
  final RunSave? resume;
  late final bag = Bag(resume?.items ?? const {});
  final int attackPower;
  final int defense;
  final double speed;
  final Color? heroColor;
  final void Function()? onDeath;

  /// Called when the hero meets the merchant (UI pauses the game).
  final void Function()? onShop;

  /// Progress is safe: called after every boss and around the merchant's room.
  final void Function(RunSave save)? onCheckpoint;

  /// Co-op link (null = single player). The guest mirrors the host's world.
  final CoopLink? coop;

  /// Guest only: the host left.
  final void Function()? onCoopEnd;

  /// Co-op: every hero has fallen, the session is over.
  final void Function()? onPartyWiped;

  /// Co-op: this hero rose again (a superboss fell).
  final void Function()? onRevived;

  /// Co-op: a partner left the session (their name).
  final void Function(String name)? onPartnerLeft;

  /// Players at the start of the session.
  final int _partyStart;

  /// Guest: party size reported by the host.
  late int hostPartySize = _partyStart;

  /// Testing aid: the hero takes no damage.
  bool godMode = false;

  /// Co-op partners by slot (0 = host, 1-2 = guests).
  final remotes = <int, RemotePlayer>{};
  bool get isGuest => coop?.role == CoopRole.guest;

  /// Players still in the session.
  int get partySize {
    final link = coop;
    if (link == null) return 1;
    if (isGuest) return hostPartySize;
    return math.max(1, _partyStart - link.leftSlots.length);
  }

  /// Monsters get 1.5x health and damage for every extra player.
  double get partyScale => math.pow(1.5, partySize - 1).toDouble();

  /// The partner in [slot], created when first heard of.
  RemotePlayer remoteFor(int slot) => remotes.putIfAbsent(slot, () {
    final r = RemotePlayer(
      slot: slot,
      onDamage: (raw, effect) => coop?.sendDamage(slot, raw, effect),
    );
    world.add(r);
    return r;
  });

  /// Living-or-dead heroes present in this room (local + visible partners).
  Iterable<Damageable> get heroes sync* {
    yield player;
    yield* decoys;
    for (final r in remotes.values) {
      if (r.visible && !r.gone) yield r;
    }
  }

  /// Partners who are still standing.
  bool get _partnersAlive => remotes.values.any((r) => !r.gone && !r.dead);

  /// Closest living hero to [from], or null if everybody is down.
  Damageable? nearestHero(Vector2 from) {
    Damageable? best;
    var bestDist = double.infinity;
    for (final h in heroes) {
      if (h.isDead) continue;
      final d = h.position.distanceToSquared(from);
      if (d < bestDist) {
        bestDist = d;
        best = h;
      }
    }
    return best;
  }

  RoomPhase phase = RoomPhase.combat;
  int kills = 0;
  int bossesSlain = 0;
  int xpEarned = 0;
  int gold = 0;
  int level = 1;
  int roomIndex = 0;
  bool inSideRoom = false;

  /// In the merchant's room behind the boss of [roomIndex].
  bool inShop = false;

  /// Aperon earned so far in this session.
  int aperon = 0;
  late int _lastPaidRoom = resume?.room ?? -1;
  int _blessings = 0;
  int _secondChances = 0;

  /// Seconds the monsters of a new room still doze.
  double _calm = 0;
  static const calmTime = 2.0;

  /// Boss intro: elapsed time and length in seconds.
  double _scene = 0;
  double _sceneLength = 0;
  bool get inScene => _scene < _sceneLength;
  bool get isSuperScene => _sceneLength > 3;
  double get sceneTime => _scene;
  double get sceneProgress => _sceneLength == 0 ? 1 : _scene / _sceneLength;
  bool _revealed = true;

  /// Nobody attacks right now.
  bool get calm => _calm > 0 || inScene;

  /// Right after a boss, or at the merchant: progress may be stored.
  bool get atSafePoint =>
      inShop ||
      !inSideRoom && blueprint.purpose.isBoss && phase == RoomPhase.unlocked;

  /// Leaving now keeps the run (single player only).
  bool get canLeaveSafely => coop == null && !player.isDead && atSafePoint;
  bool _featuresPlaced = false;
  late final DungeonPlan plan;
  late RoomBlueprint blueprint;
  late TestRoom room;
  RoomView? _view;

  /// Room to switch to at the end of this frame (never mid-update).
  RoomBlueprint? _pendingRoom;

  /// Enemies act only while the room is in combat.
  bool get roomActive => phase == RoomPhase.combat;

  /// Living enemies. Kept by hand: Flame adds components to the world a frame
  /// late, so counting `world.children` made new rooms look already cleared.
  final _roster = <Enemy>[];
  Iterable<Enemy> get enemies => _roster;
  int _wave = 0;

  static const tileSize = 32.0;

  final fx = Fx();
  late final FloatingJoystick joystick;
  late final Player player;
  bool attackHeld = false;
  late final _combatRng = SeededRandom.derived(seed, [90210]);
  double _hitStop = 0;
  double _shake = 0;
  double _shakeTime = 0;
  int _spinTicks = 0;
  double _spinTimer = 0;

  @override
  Color backgroundColor() => const Color(0xFF070606);

  @override
  Future<void> onLoad() async {
    if (useArt) {
      try {
        await GameArt.load();
        await Sfx.enable();
      } catch (_) {
        // Falls back to plain shapes / silence if assets cannot be loaded.
      }
    }
    plan = const DungeonGenerator().generate(seed);
    final saved = resume;
    if (saved != null) {
      roomIndex = saved.room;
      inShop = true;
      gold = saved.gold;
      kills = saved.kills;
    }
    blueprint = inShop
        ? plan.room(roomIndex).shop!
        : plan.room(roomIndex).blueprint;
    room = TestRoom.fromBlueprint(blueprint, tileSize: tileSize);
    world.add(fx);
    _buildRoomVisuals();

    joystick = FloatingJoystick(
      mirrored: hudLayout.leftHanded,
      knob: HudDisc(hudArt, 'knob', 24, (c, size) {
        final o = Offset(size.width / 2, size.height / 2);
        UiPaint.roundButton(c, o, size.width / 2 - 1, skin);
        UiPaint.gem(c, o, size.width * .32, skin.glow);
      }),
      background: HudDisc(hudArt, 'pad', 58, (c, size) {
        final o = Offset(size.width / 2, size.height / 2);
        final r = size.width / 2;
        c.drawCircle(o, r, Paint()..color = const Color(0x66000000));
        c.drawCircle(
          o,
          r - 2,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..color = skin.trimDark.withValues(alpha: .85),
        );
        c.drawCircle(
          o,
          r - 2,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = skin.trim.withValues(alpha: .8),
        );
        // Arrow notches at the four sides.
        for (var i = 0; i < 4; i++) {
          final a = i * math.pi / 2;
          final d = Offset(math.cos(a), math.sin(a));
          final n = Offset(-d.dy, d.dx);
          final tip = o + d * (r - 9);
          c.drawPath(
            Path()
              ..moveTo(tip.dx, tip.dy)
              ..lineTo((tip - d * 8 + n * 6).dx, (tip - d * 8 + n * 6).dy)
              ..lineTo((tip - d * 8 - n * 6).dx, (tip - d * 8 - n * 6).dy)
              ..close(),
            Paint()..color = skin.trim.withValues(alpha: .75),
          );
        }
      }),
    );

    player = Player(
      room: room,
      joystick: joystick,
      style: arms.style,
      stats: stats,
      maxHp: ((maxHp + stats.hp) * (1 + RootBonus.hp(rootLevel(RootKind.hp))))
          .round(),
      maxMp:
          ((maxMp + stats.mp) * (1 + RootBonus.maxMp(rootLevel(RootKind.mana))))
              .round(),
      attackPower: attackPower,
      defense: (defense * (1 + RootBonus.defense(rootLevel(RootKind.defense))))
          .round(),
      speed: speed * (1 + stats.speed),
      start: _tileCentre(blueprint.playerSpawn),
    );
    player.spriteBase = GameArt.heroSprites[characterClass.name];
    player
      ..steadfast = RootBonus.key(rootLevel(RootKind.defense))
      ..guardReflects = move.reflects
      ..frenzy = perk(Perk.frenzy);
    if (heroColor != null) player.bodyColor = heroColor!;
    player
      ..onDeath = (() {
        Sfx.play('death', volume: 0.9);
        Music.stop();
        onDeath?.call();
      })
      ..cheatDeath = _cheatDeath;
    _secondChances = stats.secondChance;
    if (saved != null) {
      _blessings = saved.blessings;
      _secondChances = math.min(_secondChances, saved.secondChances);
      xpEarned = saved.xp;
      _applyLevelUps(quiet: true);
      player
        ..attackPower += _blessings
        ..hp = saved.hp.clamp(1, player.maxHp)
        ..mp = saved.mp.clamp(0, player.maxMp);
      // Co-op: a hero who had fallen comes back still fallen.
      if (saved.dead && coop != null) {
        player.hp = 0;
        Future.microtask(() => onDeath?.call());
      }
    }
    world.add(player);
    coop?.attach(this);

    _enterRoom();

    camera.viewport.addAll([
      _Vignette(),
      joystick,
      ..._buttons(),
      ItemBelt(this),
      Hud(this),
    ]);
    camera.viewfinder.anchor = Anchor.center;
    _moveCamera(1);
  }

  /// Attack, weapon skill and class move, placed by [hudLayout].
  List<ActionButton> _buttons() => [
    ActionButton(
      art: hudArt,
      icon: player.style.weapon,
      gen: 'weapons/${loadout.weapon.id}',
      recolor: player.style.recolor,
      radius: hudLayout.radiusOf(HudControl.attack),
      color: const Color(0xFF8E2F2F),
      margin: _marginOf(HudControl.attack),
      onPressed: () {
        attackHeld = true;
        attack();
      },
      onReleased: () => attackHeld = false,
    ),
    ActionButton(
      art: hudArt,
      symbol: skill.icon,
      gen: 'skills/${skill.name}_icon',
      radius: hudLayout.radiusOf(HudControl.ability),
      color: const Color(0xFF3A5A8E),
      margin: _marginOf(HudControl.ability),
      onPressed: useAbility,
      cooldown: () => player.abilityCooldownFraction,
      enabled: () => player.mp >= skill.mp,
    ),
    ActionButton(
      art: hudArt,
      symbol: classMove.icon,
      gen: 'skills/${classMove.name}_icon',
      radius: hudLayout.radiusOf(HudControl.dodge),
      color: const Color(0xFF3F6B4A),
      margin: _marginOf(HudControl.dodge),
      onPressed: dodge,
      cooldown: () => player.dodgeCooldownFraction,
    ),
  ];

  // ---- camera ----

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    // About 6.5 tiles of height on every screen.
    _zoom = (size.y / 205).clamp(1.8, 5.0);
    camera.viewfinder.zoom = _zoom;
  }

  double _zoom = 2;

  void shake(double amount) {
    if (hudLayout.shake) _shake = math.max(_shake, amount);
  }

  /// Follows the hero smoothly, leaning towards the aim, inside the room.
  void _moveCamera(double dt) {
    // Intros pan to the boss and back.
    Enemy? star;
    if (inScene) {
      star = _roster.where((e) => e.isBoss).firstOrNull;
      final f = sceneProgress;
      final focus = math.min(1.0, math.min(f / 0.2, (1 - f) / 0.15));
      camera.viewfinder.zoom = _zoom * (1 + 0.25 * focus.clamp(0, 1));
      if (f > 0.85) star = null;
    } else if (camera.viewfinder.zoom != _zoom) {
      camera.viewfinder.zoom = _zoom;
    }
    final view = size / camera.viewfinder.zoom;
    double axis(double want, double view, double room) => view >= room
        ? room / 2
        : want.clamp(view / 2, room - view / 2).toDouble();
    final want =
        star?.position ??
        spectateTarget?.position ??
        player.position + player.aim * 14;
    final goal = Vector2(
      axis(want.x, view.x, room.width),
      axis(want.y, view.y, room.height),
    );
    final now = camera.viewfinder.position;
    final next = now + (goal - now) * math.min(1, dt * (star == null ? 9 : 5));
    _shakeTime += dt;
    if (_shake > 0.1) {
      next.add(
        Vector2(math.sin(_shakeTime * 71), math.cos(_shakeTime * 57)) *
            (_shake * 0.5),
      );
      _shake *= math.max(0, 1 - 9 * dt);
    }
    camera.viewfinder.position = next;
  }

  // ---- rooms ----

  void _buildRoomVisuals() {
    for (final c in _view?.parts ?? const <Component>[]) {
      c.removeFromParent();
    }
    final view = _view = RoomView(blueprint, seed);
    world.addAll(view.parts);
  }

  /// Runs on every client when a room becomes active.
  void _enterRoom() {
    _scene = _sceneLength = 0;
    _calm = 0;
    _playMusic();
    if (inShop) {
      checkpoint();
    } else if (blueprint.purpose.isBoss) {
      _sceneLength = blueprint.purpose == RoomPurpose.superboss ? 5 : 2;
      _revealed = false;
      if (isSuperScene) Sfx.play('boom', volume: 0.6);
    } else if (blueprint.waves.isNotEmpty) {
      _calm = calmTime;
    }
    if (!isGuest) _startRoom();
  }

  /// Calm themes change every ten rooms; bosses bring their own.
  void _playMusic() {
    if (inShop) {
      Music.play(Music.roomTrack(roomIndex + 1));
    } else if (inSideRoom) {
      Music.play(Music.sideTrack);
    } else if (!blueprint.purpose.isBoss) {
      Music.play(Music.roomTrack(roomIndex));
    } else if (blueprint.purpose == RoomPurpose.superboss) {
      Music.play(Music.superTrack(roomIndex));
    } else {
      Music.play(Music.bossTrack(roomIndex));
    }
  }

  void _startRoom() {
    phase = RoomPhase.combat;
    _wave = 0;
    final boss = blueprint.bossSpawn;
    if (boss != null) {
      _addEnemy(
        Boss(
          type: bossForRoom(seed, blueprint.index),
          difficulty: blueprint.difficulty,
          partyScale: partyScale,
          start: _tileCentre(boss),
        ),
      );
    } else {
      _spawnWave();
    }
    if (_roster.isEmpty) _clearRoom();
  }

  /// How far the boss has stepped out of the dark during its intro (0-1).
  double get reveal => inScene
      ? ((sceneProgress - (isSuperScene ? 0.34 : 0.22)) / 0.3).clamp(0, 1)
      : 1;

  void _updateScene(double dt) {
    if (!inScene) return;
    _scene += dt;
    final boss = _roster.where((e) => e.isBoss).firstOrNull;
    if (boss != null && isSuperScene && reveal < 1) {
      // The ground trembles before a superboss shows itself.
      shake(1.5 + 3 * sceneProgress);
      fx.burst(
        boss.position +
            Vector2(math.sin(_scene * 37), math.cos(_scene * 29)) * 46,
        monsterColor(boss.type) | 0xFF000000,
        count: 1,
        speed: 60,
        size: 5,
        life: 0.9,
        gravity: -110,
      );
    }
    if (boss != null && !_revealed && reveal >= 0.9) {
      _revealed = true;
      Sfx.play('boom', volume: isSuperScene ? 1 : 0.6);
      Sfx.play('roar', volume: isSuperScene ? 1 : 0.75);
      shake(isSuperScene ? 14 : 6);
      fx.ring(
        boss.position,
        170,
        monsterColor(boss.type) | 0xFF000000,
        life: 0.8,
        width: 12,
      );
      if (isSuperScene) {
        fx
          ..ring(boss.position, 260, 0xFFFFE8C0, life: 1.1, width: 8)
          ..explosion(
            boss.position,
            110,
            0xFFFFE0A0,
            monsterColor(boss.type) | 0xFF000000,
          );
      }
    }
    if (!inScene) _calm = 0.6;
  }

  bool get _moreWaves => _wave < blueprint.waves.length;

  void _spawnWave() {
    if (!_moreWaves) return;
    final bp = blueprint;
    final wave = _wave++;
    final roll = SeededRandom.derived(seed, [bp.index, 4242, wave]);
    final eliteAt =
        bp.purpose == RoomPurpose.challenge ||
            bp.index >= 2 && roll.chance(math.min(0.65, 0.2 + 0.015 * bp.index))
        ? roll.nextInt(bp.waves[wave].length)
        : -1;
    for (final (slot, spot) in bp.waves[wave].indexed) {
      final type = EnemyRoster.pick(seed, bp.index, slot, roll.nextInt(8));
      var at = _tileCentre(spot);
      // Reinforcements never appear on top of a hero.
      if (wave > 0 && heroes.any((h) => h.position.distanceTo(at) < 110)) {
        at = bp.enemySpawns.map(_tileCentre).reduce((a, b) {
          double far(Vector2 v) => player.position.distanceToSquared(v);
          return far(a) >= far(b) ? a : b;
        });
      }
      final elite = slot == eliteAt
          ? EliteKind.values[1 + roll.nextInt(EliteKind.values.length - 1)]
          : EliteKind.none;
      spawn(type, at + Vector2(slot * 3.0 - 4, slot * 2.0 - 3), elite: elite);
      if (type.pack) spawn(type, at + Vector2(8, 6));
    }
  }

  /// Adds one enemy of [type] with the current room's difficulty.
  void spawn(EnemyType type, Vector2 at, {EliteKind elite = EliteKind.none}) {
    _addEnemy(
      Enemy(
        type: type,
        difficulty: blueprint.difficulty,
        partyScale: partyScale,
        start: openSpotNear(at, type.radius),
        elite: elite,
      ),
    );
    fx.burst(at, 0xFF5A3A70, count: 14, speed: 70, size: 5, life: 0.7);
  }

  /// Tint of a monster: hues of this bundle's palette, always the same one per
  /// type. Bosses keep more of their own colours.
  int monsterColor(EnemyType type) {
    final colors = blueprint.palette.mobColors;
    final n = type.id.codeUnits.fold(0, (a, b) => a * 7 + b) + seed;
    final boss = kBossTypes.contains(type) || kSuperBossTypes.contains(type);
    return (colors[n % colors.length] & 0xFFFFFF) |
        (boss ? 0x58000000 : 0x86000000);
  }

  /// Yanks every hero towards [to], leaving them [keep] units away.
  void pullHeroes(Vector2 to, double keep) {
    final d = to - player.position;
    if (!player.isDead && d.length > keep) {
      player.pull(d.normalized() * math.min(150, d.length - keep));
    }
  }

  /// Helpers arrive in a circle around [boss].
  void summon(Enemy boss, String typeId, int count) {
    final type = enemyTypeById(typeId);
    for (var i = 0; i < count; i++) {
      final a = i * math.pi * 2 / count + boss.stateTime * 9;
      spawn(type, boss.position + Vector2(math.cos(a), math.sin(a)) * 60);
    }
  }

  void _addEnemy(Enemy e) {
    _roster.add(e);
    world.add(e);
  }

  /// Guest: a copy of a host enemy.
  void addMirror(Enemy e) => _addEnemy(e);

  void removeEnemy(Enemy e) {
    _roster.remove(e);
    e.removeFromParent();
  }

  /// Limits how many enemies may commit to an attack at once, so a crowd
  /// surrounds the hero instead of hitting all at the same instant.
  bool mayAttack(Enemy e) {
    final busy = _roster
        .where((o) => !o.isBoss && o.isAttacking && o.elite == EliteKind.none)
        .length;
    return e.elite != EliteKind.none || busy < 3 + math.min(4, roomIndex ~/ 8);
  }

  /// Nearest position to [at] where a body of [radius] fits.
  Vector2 openSpotNear(Vector2 at, double radius) {
    final start = blueprint.playerSpawn;
    for (var ring = 0; ring < 24; ring++) {
      final n = ring == 0 ? 1 : 8 + ring * 2;
      for (var i = 0; i < n; i++) {
        final a = i * math.pi * 2 / n;
        final p = at + Vector2(math.cos(a), math.sin(a)) * (ring * 12.0);
        if (!room.hitsWall(Offset(p.x, p.y), radius)) return p;
      }
    }
    return _tileCentre(start);
  }

  void addHazard({
    required Vector2 at,
    required double radius,
    required double delay,
    required int damage,
    HitEffect effect = HitEffect.none,
    bool hurtsEnemies = false,
    int hot = 0xFFFF9A40,
    int cool = 0xFFB03018,
  }) {
    world.add(
      Hazard(
        at: at.clone(),
        radius: radius,
        delay: delay,
        damage: damage,
        effect: effect,
        hurtsEnemies: hurtsEnemies,
        hot: hot,
        cool: cool,
      ),
    );
    coop?.sendHazard(at, radius, delay, hot, cool);
  }

  // ---- hero actions ----

  /// Points the hero at the best target, or where they are walking.
  void _aim() {
    Enemy? best;
    var bestScore = player.style.aimRange;
    for (final e in _roster) {
      final d = e.position - player.position;
      var score = d.length;
      if (score > player.style.aimRange) continue;
      // Prefer targets in front and not behind a wall.
      if (d.length > 1 && d.normalized().dot(player.moveDir) > 0.5) {
        score *= 0.75;
      }
      if (player.style.shot != null &&
          !room.clearPath(
            Offset(player.x, player.y),
            Offset(e.x, e.y),
            4,
            shot: true,
          )) {
        continue;
      }
      if (score < bestScore) {
        bestScore = score;
        best = e;
      }
    }
    final d = best == null ? player.moveDir : best.position - player.position;
    if (d.length2 > 1e-6) player.aim.setFrom(d.normalized());
  }

  /// Next step of the class combo.
  void attack() {
    if (!player.canAttack || inScene) return;
    _calm = 0;
    _aim();
    final step = player.beginAttack();
    if (step == null) return;
    coop?.noteAttack();
    final aim = player.aim, angle = math.atan2(aim.y, aim.x);
    final shot = player.style.shot;
    if (shot != null) {
      Sfx.play(shot == HeroShotKind.arrow ? 'swing' : 'shoot', volume: 0.35);
      for (var i = 0; i < step.shots; i++) {
        final a = angle + (i - (step.shots - 1) / 2) * 0.13;
        world.add(
          HeroShot(
            start: player.position + aim * 14,
            velocity:
                Vector2(math.cos(a), math.sin(a)) *
                (shot == HeroShotKind.arrow ? 430.0 : 330.0),
            damage: _roll(step.power * _nextHitBonus()),
            kind: shot,
            trait: player.style.trait,
            life: math.max(1.1, player.style.aimRange / 250),
            knock: step.knock,
            heavy: step.heavy,
            blast: step.blast,
            pierce: step.pierce,
            heal: step.heal,
          ),
        );
      }
      return;
    }
    Sfx.play('swing', volume: step.heavy ? 0.6 : 0.4);
    if (step.halfArc > math.pi * 0.9) {
      // Tank finisher: a ground slam all around.
      fx
        ..ring(player.position, step.reach, 0xFFE8D8A8, width: 9)
        ..burst(player.position, 0xFF8A7A68, count: 18, speed: 200, size: 5);
      shake(5);
    } else {
      fx.slash(
        player.position,
        angle,
        step.reach,
        step.halfArc,
        step.heavy ? 0xFFFFE8A0 : 0xFFE8F0FF,
        flip: player.comboIndex.isEven,
      );
    }
    final finisher =
        player.style.combo.length > 1 &&
        identical(step, player.style.combo.last);
    final bonus = _nextHitBonus();
    if (finisher && perk(Perk.aftershock)) {
      final at = player.position.clone();
      world.add(
        SkillZone(
          at: at,
          radius: step.reach * .7,
          life: .4,
          look: ZoneLook.frost,
          delay: 1,
          onLand: (c) {
            shake(3);
            for (final o in _roster.toList()) {
              if (o.position.distanceTo(c) <= step.reach * .7 + o.type.radius) {
                strike(o, _roll(step.power * .5), from: c, knock: 160);
              }
            }
          },
        ),
      );
    }
    for (final e in _roster.toList()) {
      final d = e.position - player.position;
      final dist = d.length;
      if (dist > step.reach + e.type.radius) continue;
      // Very close enemies are always hit; others must be inside the arc.
      if (dist > 20 && d.normalized().dot(aim) < math.cos(step.halfArc)) {
        continue;
      }
      var power = step.power * (fists ? .5 : 1) * bonus;
      if (perk(Perk.openWounds) && _burns.containsKey(e)) power *= 1.15;
      if (perk(Perk.tenderize)) {
        _tenderStacks = identical(e, _tenderTarget)
            ? math.min(5, _tenderStacks + 1)
            : 0;
        _tenderTarget = e;
        power *= 1 + .05 * _tenderStacks;
      }
      if (finisher && perk(Perk.daze)) {
        applySkillStatus(e, SkillStatus.freeze, .5);
      }
      strike(
        e,
        _roll(power),
        from: player.position,
        knock: step.knock,
        heavy: step.heavy,
        trait: player.style.trait,
      );
      if (step.heal > 0) player.heal(step.heal);
    }
  }

  /// Caught Edge: the next attack deals double.
  double _nextHitBonus() {
    if (!doubleNextHit) return 1;
    doubleNextHit = false;
    return 2;
  }

  /// The class move (Tumble, Shoulder Charge, Bulwark, Blink, Wisp Form).
  void dodge() {
    if (inScene || !player.moveReady) return;
    // Roots and gear together shorten the move by at most 40%.
    player.moveUsed(
      math.max(
        move.cooldown * (1 - stats.dodge),
        MoveTuning(classMove, 0).cooldown * .6,
      ),
    );
    _calm = 0;
    final dir = player.keys.length2 > 0 || !player.moveDir.isZero()
        ? player.moveDir
        : player.aim;
    if (classMove == ClassMove.bulwark || classMove == ClassMove.blink) {
      _aim();
    }
    final aimed = classMove == ClassMove.bulwark ? player.aim : dir;
    if (classMove == ClassMove.tumble) Sfx.play('dodge', volume: 0.5);
    skills.move(
      classMove,
      who: player,
      dir: aimed,
      trait: player.style.trait,
      tuning: move,
    );
    coop?.sendSkill(
      100 + classMove.index,
      player.position,
      aimed,
      trait: player.style.trait.index,
    );
  }

  /// Rolled damage of a skill hit with [power] times the hero's attack.
  int rollDamage(double power) => _roll(power);

  /// A monster hit by a skill effect; a guest asks the host.
  void applySkillStatus(
    Enemy e,
    SkillStatus s,
    double seconds, {
    Damageable? by,
  }) {
    if (isGuest) {
      coop!.sendStatus(e.netId, s.index, seconds);
      return;
    }
    switch (s) {
      case SkillStatus.root:
        e.root(seconds);
      case SkillStatus.blind:
        e.blind(seconds);
      case SkillStatus.confuse:
        e.confuse(seconds);
      case SkillStatus.mark:
        e.mark(seconds);
      case SkillStatus.taunt:
        e.taunt(by ?? player, seconds);
      case SkillStatus.freeze:
        e.freeze(seconds);
      case SkillStatus.chill:
        e.chill(seconds);
      case SkillStatus.imprison:
        e.imprison(seconds);
    }
  }

  /// Host: a status a guest's skill put on a monster.
  void applyRemoteStatus(int slot, int id, int status, double seconds) {
    for (final e in _roster) {
      if (e.netId != id) continue;
      applySkillStatus(
        e,
        SkillStatus.values[status],
        seconds,
        by: remotes[slot],
      );
      return;
    }
  }

  /// A partner cast a skill (index < 100) or class move: show it here.
  void onRemoteSkill(int slot, int k, Vector2 at, Vector2 aim, int trait) {
    final who = remotes[slot];
    if (who == null || !who.visible) return;
    if (k >= 100) {
      final m =
          ClassMove.values[(k - 100).clamp(0, ClassMove.values.length - 1)];
      skills.move(
        m,
        who: who,
        dir: aim,
        trait:
            WeaponTrait.values[trait.clamp(0, WeaponTrait.values.length - 1)],
        echo: true,
      );
      return;
    }
    skills.cast(
      Skill.values[k.clamp(0, Skill.values.length - 1)],
      who: who,
      aim: aim,
      level: level,
      echo: true,
    );
  }

  /// Monster sprite of a hero body, for the mirror illusion.
  String? spriteOf(PositionComponent who) => who is Player
      ? who.spriteBase
      : (who is RemotePlayer ? GameArt.heroSprites[who.heroClass] : null);

  /// Whirlwind: three quick full-circle hits.
  void startWhirlwind(
    double power, {
    int spins = 3,
    double? reach,
    bool heals = false,
  }) {
    player.spin(0.25 * spins);
    _spinPower = power;
    _spinReach = reach ?? Skill.whirlwind.range;
    _spinHeals = heals;
    _spinTicks = spins;
    _spinTimer = 0;
    _updateSpin(0);
  }

  double _spinPower = 1, _spinReach = 0;
  bool _spinHeals = false;

  /// Riposte: the parried blow is answered.
  void onParry() {
    final e = _nearestEnemy(player.position, Skill.riposte.range);
    fx
      ..ring(player.position, 34, 0xFFFFFFFF, life: .35, width: 4)
      ..text(
        player.position - Vector2(0, 20),
        'Riposte!',
        0xFFFFF4C0,
        size: 14,
      );
    Sfx.play('hit');
    if (weaponHas(TreeSlot.skill2)) _slowMo = .5;
    if (weaponHas(TreeSlot.crown)) {
      player.readyMove();
      critNextHit = true;
    }
    if (e == null) return;
    fx.slash(
      player.position,
      math.atan2(e.y - player.y, e.x - player.x),
      Skill.riposte.range,
      .7,
      0xFFFFFFFF,
    );
    strike(e, _roll(riposte), from: player.position, knock: 300, heavy: true);
  }

  /// Bulwark took a blow: throw the nearest attacker off.
  void onGuardBlock() {
    final e = _nearestEnemy(player.position, 60);
    fx.burst(
      player.position + player.aim * 14,
      0xFFE8E8F0,
      count: 8,
      speed: 90,
    );
    Sfx.play('door', volume: .4);
    if (e == null || !move.bashes) return;
    strike(e, _roll(.4), from: player.position, knock: 380, heavy: true);
    applySkillStatus(e, SkillStatus.freeze, move.bashStun);
  }

  /// A confused monster struck another one (host).
  void strikeFromMonster(Enemy e, int damage) {
    if (e.isDead) return;
    final dealt = e.hurt(damage, from: null);
    fx.text(e.position, '$dealt', 0xFFE0C0FF, size: 10);
    if (e.isDead) _onEnemyKilled(e);
  }

  Enemy? _nearestEnemy(Vector2 from, double range) {
    Enemy? best;
    var bestD = range;
    for (final e in _roster) {
      final d = e.position.distanceTo(from);
      if (!e.isDead && d < bestD) {
        bestD = d;
        best = e;
      }
    }
    return best;
  }

  /// Solar Verdict: the hero jumps to [to] over [seconds].
  void leap(Vector2 to, double seconds) {
    _leapFrom = player.position.clone();
    _leapTo = to.clone();
    _leapT = 0;
    _leapTime = seconds;
    player.protect(seconds + .1);
  }

  void _updateLeap(double dt) {
    final from = _leapFrom, to = _leapTo;
    if (from == null || to == null) return;
    _leapT += dt;
    final f = (_leapT / _leapTime).clamp(0.0, 1.0);
    final want = from + (to - from) * f;
    player.shift(want - player.position);
    if (f >= 1) _leapFrom = _leapTo = null;
  }

  /// Hits and pushes everything around the hero.
  void shockwave(double radius, double power) => _shockwave(radius, power);

  /// Damage of one hero hit; at least 10% are criticals.
  int _roll(double power) {
    final sure = critNextHit;
    critNextHit = false;
    final crit = sure || _combatRng.chance(0.1 + stats.crit) ? 1.75 : 1.0;
    final spread = 0.92 + _combatRng.nextDouble() * 0.16;
    return math.max(
      1,
      (player.attackPower *
              (1 + stats.damage) *
              player.fury *
              power *
              crit *
              spread)
          .round(),
    );
  }

  /// Any damage to an enemy goes through here. Host: applies it, with kill
  /// rewards. Guest: asks the host to do it.
  void strike(
    Enemy e,
    int dmg, {
    Vector2? from,
    double knock = 0,
    bool heavy = false,
    WeaponTrait trait = WeaponTrait.none,
  }) {
    if (e.isDead) return;
    _skillHooks(e);
    _applyTrait(e, dmg, trait);
    if (e.isDead) return;
    final away = from == null ? null : e.position - from;
    fx.burst(
      e.position,
      0xFFFFE0A0,
      count: heavy ? 12 : 6,
      speed: heavy ? 190 : 120,
      angle: away == null ? null : math.atan2(away.y, away.x),
    );
    if (isGuest) {
      e.flash();
      fx.text(e.position, '$dmg', 0xFFFFF0C0, size: heavy ? 15 : 11);
      Sfx.play('hit');
      coop!.sendHit(
        e.netId,
        dmg,
        knock: knock,
        heavy: heavy,
        chill: trait == WeaponTrait.chill,
      );
      return;
    }
    final dealt = e.hurt(dmg, from: from, knock: knock, heavy: heavy);
    fx.text(
      e.position,
      '$dealt',
      heavy ? 0xFFFFC850 : 0xFFFFF0C0,
      size: heavy ? 15 : 11,
    );
    Sfx.play(e.isDead ? 'kill' : 'hit');
    if (heavy || e.isDead) {
      _hitStop = math.max(_hitStop, e.isDead ? 0.05 : 0.04);
      shake(heavy ? 3 : 1.5);
    }
    if (e.isDead) _onEnemyKilled(e);
  }

  /// Blood Pact heals from every hit; Glacial Prison shatters.
  void _skillHooks(Enemy e) {
    if (clock < pactUntil && pactHeals) {
      player.heal(math.max(1, (player.maxHp * .012).round()), quiet: true);
    }
    if (e.imprisoned && !isGuest && prisonShatters) {
      e.shatter();
      final at = e.position.clone();
      if (prisonFrost) {
        world.add(
          SkillZone(
            at: at,
            radius: 60,
            life: 3,
            look: ZoneLook.incense,
            tick: .3,
            onTick: (inside) {
              for (final o in inside) {
                o.chill(.6);
              }
            },
          ),
        );
      }
      fx.explosion(at, 60, 0xFFE8F8FF, 0xFF70B8F0);
      Sfx.play('boom', volume: .6);
      for (final o in _roster.toList()) {
        if (o.position.distanceTo(at) <= 60 + o.type.radius) {
          strike(
            o,
            _roll(math.max(prisonPower, 1)),
            from: at,
            knock: 220,
            heavy: true,
            trait: WeaponTrait.chill,
          );
        }
      }
    }
  }

  /// Damage still smouldering on each enemy.
  final _burns = <Enemy, double>{};
  double _burnTimer = 0;

  void _applyTrait(Enemy e, int dmg, WeaponTrait trait) {
    switch (trait) {
      case WeaponTrait.none:
        break;
      case WeaponTrait.burn:
        _burns[e] = (_burns[e] ?? 0) + dmg * 0.45;
      case WeaponTrait.chill:
        e.chill(1.5);
      case WeaponTrait.leech:
        final low = perk(Perk.desperation) && player.hp < player.maxHp / 2;
        player.heal((player.maxHp * (low ? 0.03 : 0.015)).ceil());
      case WeaponTrait.chain:
        Enemy? next;
        var best = 120.0;
        for (final o in _roster) {
          final d = o.position.distanceTo(e.position);
          if (o != e && d < best) {
            best = d;
            next = o;
          }
        }
        if (next == null) return;
        fx.bolt(e.position, next.position, 0xFFE8E8A0);
        strike(next, math.max(1, (dmg * 0.4).round()));
    }
  }

  void _updateBurns(double dt) {
    if (_burns.isEmpty) return;
    _burnTimer += dt;
    if (_burnTimer < 0.5) return;
    _burnTimer = 0;
    for (final e in _burns.keys.toList()) {
      // A burning death can blow up (Spread) and end other burns.
      final left = _burns[e];
      if (left == null || e.isDead || left < 1) {
        _burns.remove(e);
        continue;
      }
      final tick = math.max(1, (left * 0.4).round());
      _burns[e] = left - tick;
      fx.burst(e.position, 0xFFE07030, count: 5, speed: 40, gravity: -90);
      strike(e, tick);
    }
  }

  /// Thorns strike back at everything close by.
  void onHeroHurt() {
    if (stats.thorns <= 0) return;
    fx.ring(player.position, 70, 0xFF90B070, life: 0.25);
    for (final e in _roster.toList()) {
      if (e.position.distanceTo(player.position) <= 70 + e.type.radius) {
        strike(e, _roll(stats.thorns), from: player.position, knock: 120);
      }
    }
  }

  // ---- utility items ----

  /// Uses one [id] from the bag; false if there is none or it would be wasted.
  bool useItem(String id) {
    final item = utilityById(id);
    if (item == null || inScene || player.isDead) return false;
    if (bag.countOf(id) == 0 || item.effect == UtilityEffect.revive) {
      return false;
    }
    final strong = 1 + stats.potency;
    final p = player;
    switch (item.effect) {
      case UtilityEffect.heal:
        if (p.hp >= p.maxHp) return false;
        p.heal((p.maxHp * item.amount * strong).round());
      case UtilityEffect.mana:
        if (p.mp >= p.maxMp) return false;
        p.restoreMp((p.maxMp * item.amount * strong).round());
        fx.text(p.position, 'Mana', 0xFF80B0F0);
      case UtilityEffect.haste:
        p.hasten(1 + item.amount, item.seconds * strong);
        fx.text(p.position, 'Quickened', 0xFFF0E080);
      case UtilityEffect.fury:
        p.enrage(1 + item.amount, item.seconds * strong);
        fx.text(p.position, 'Fury', 0xFFF08040);
      case UtilityEffect.cure:
        p.cure(item.seconds * strong);
        fx.text(p.position, 'Cleansed', 0xFF90E080);
      case UtilityEffect.barrier:
        p.harden((p.maxHp * item.amount * strong).round(), item.seconds);
        fx.text(p.position, 'Stoneskin', 0xFFC8C0B0);
      case UtilityEffect.smoke:
        _calm = math.max(_calm, item.seconds * strong);
        fx.burst(
          p.position,
          0xFF9A98A0,
          count: 50,
          speed: 150,
          size: 12,
          life: 1.3,
          gravity: -30,
        );
      case UtilityEffect.fire:
        fx.explosion(p.position, 105, 0xFFFFB040, 0xFFE04818);
        shake(8);
        Sfx.play('boom');
        for (final e in _roster.toList()) {
          if (e.position.distanceTo(p.position) <= 105 + e.type.radius) {
            strike(
              e,
              _roll(item.amount * strong),
              from: p.position,
              knock: 300,
              heavy: true,
            );
          }
        }
      case UtilityEffect.frost:
        fx.ring(p.position, 320, 0xFFA8D8F8, life: 0.7, width: 12);
        for (final e in _roster) {
          e.freeze(item.seconds * strong);
        }
      case UtilityEffect.revive:
        return false;
    }
    bag.take(id);
    switch (item.effect) {
      case UtilityEffect.fire || UtilityEffect.smoke || UtilityEffect.frost:
        Sfx.play('pickup');
      case UtilityEffect.heal:
        Sfx.play('potion');
        Sfx.play('heal', volume: 0.45);
      default:
        Sfx.play('potion');
    }
    return true;
  }

  /// A lethal hit landed: the trinket or a Phoenix Heart may prevent death.
  int? _cheatDeath() {
    final int back;
    if (_secondChances > 0) {
      _secondChances--;
      back = (player.maxHp * 0.3).round();
    } else if (bag.take('phoenix')) {
      back = (player.maxHp * 0.5).round();
    } else if (!_secondWindUsed && RootBonus.key(rootLevel(RootKind.hp))) {
      _secondWindUsed = true;
      fx.text(
        player.position - Vector2(0, 18),
        'Second Wind',
        0xFF8CE88C,
        size: 14,
      );
      return 1;
    } else {
      return null;
    }
    fx
      ..ring(player.position, 130, 0xFFFFB040, life: 0.8, width: 12)
      ..burst(player.position, 0xFFFFD070, count: 40, speed: 200, gravity: -80)
      ..text(player.position, 'Death denied', 0xFFFFD870, size: 16);
    Sfx.play('deathdenied');
    _shockwave(130, 1);
    return back;
  }

  // ---- checkpoints and Aperon ----

  RunSave snapshot() => RunSave(
    seed: seed,
    room: roomIndex,
    xp: xpEarned,
    gold: gold,
    hp: player.hp,
    mp: player.mp,
    kills: kills,
    blessings: _blessings,
    secondChances: _secondChances,
    items: Map.of(bag.items),
    dead: player.isDead,
  );

  /// Stores the run if this is a safe moment. In co-op a fallen hero is
  /// stored too, as fallen.
  void checkpoint() {
    if (atSafePoint && (coop != null || !player.isDead)) {
      onCheckpoint?.call(snapshot());
    }
  }

  /// Pays the Aperon for passing main room [index], once.
  void _payRoom(int index) {
    if (index <= _lastPaidRoom) return;
    _lastPaidRoom = index;
    final earned =
        AperonRules.forRoom(index + 1) +
        switch (DungeonGenerator.purposeFor(index)) {
          RoomPurpose.superboss => AperonRules.perSuperBoss,
          RoomPurpose.boss => AperonRules.perBoss,
          _ => 0,
        };
    if (DungeonGenerator.purposeFor(index).isBoss) bossesSlain++;
    if (earned == 0) return;
    aperon += earned;
    Sfx.play('aperon', volume: 0.4);
    fx.text(player.position, '+$earned Aperon', 0xFFC8A8F8, size: 13);
  }

  /// Host: a hit reported by the guest in [from].
  void applyRemoteHit(
    int from,
    int enemyId,
    int dmg, {
    double knock = 0,
    bool heavy = false,
    bool chill = false,
  }) {
    for (final e in _roster) {
      if (e.netId == enemyId) {
        if (chill) e.chill(1.5);
        strike(
          e,
          dmg,
          from: remotes[from]?.position,
          knock: knock,
          heavy: heavy,
        );
        return;
      }
    }
  }

  int get abilityLevel => skillRank(level);

  /// Casts the weapon's skill (costs MP, has a cooldown). True if cast.
  bool useAbility() {
    final s = skill;
    if (inScene) return false;
    final wait = skillCooldown(s, level) * (1 - stats.cooldown);
    if (!player.spendMp(s.mp, wait)) return false;
    _calm = 0;
    if (s != Skill.bloodPact) Sfx.play('ability');
    _aim();
    skills.cast(s, who: player, aim: player.aim, level: level);
    coop?.sendSkill(s.index, player.position, player.aim);
    return true;
  }

  /// Hits and pushes everything around the hero.
  void _shockwave(double radius, double power) {
    for (final e in _roster.toList()) {
      if (e.position.distanceTo(player.position) <= radius + e.type.radius) {
        strike(e, _roll(power), from: player.position, knock: 340, heavy: true);
      }
    }
  }

  /// Whirlwind: three quick full-circle hits.
  void _updateSpin(double dt) {
    if (_spinTicks <= 0) return;
    _spinTimer -= dt;
    if (_spinTimer > 0) return;
    _spinTimer = 0.24;
    _spinTicks--;
    final range = _spinReach;
    for (var i = 0; i < 3; i++) {
      fx.slash(
        player.position,
        i * math.pi * 2 / 3,
        range,
        1.2,
        i == 0 ? 0xFFFFE8A0 : 0xFFE8F0FF,
      );
    }
    fx.burst(player.position, 0xFFD8D0C0, count: 10, speed: 260);
    Sfx.play('swing');
    for (final e in _roster.toList()) {
      if (e.position.distanceTo(player.position) <= range + e.type.radius) {
        strike(
          e,
          _roll(_spinPower * 0.45),
          from: player.position,
          knock: _spinTicks == 0 ? 300 : 40,
          heavy: _spinTicks == 0,
        );
        if (_spinHeals) player.heal(2, quiet: true);
      }
    }
  }

  // ---- keyboard (desktop / web playtesting) ----

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    bool held(LogicalKeyboardKey a, LogicalKeyboardKey b) =>
        keysPressed.contains(a) || keysPressed.contains(b);
    double axis(bool plus, bool minus) => (plus ? 1.0 : 0) - (minus ? 1 : 0);
    player.keys.setValues(
      axis(
        held(LogicalKeyboardKey.keyD, LogicalKeyboardKey.arrowRight),
        held(LogicalKeyboardKey.keyA, LogicalKeyboardKey.arrowLeft),
      ),
      axis(
        held(LogicalKeyboardKey.keyS, LogicalKeyboardKey.arrowDown),
        held(LogicalKeyboardKey.keyW, LogicalKeyboardKey.arrowUp),
      ),
    );
    attackHeld = held(LogicalKeyboardKey.keyJ, LogicalKeyboardKey.keyJ);
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.keyK) useAbility();
      if (event.logicalKey == LogicalKeyboardKey.space) dodge();
      final digit = event.logicalKey.keyId - LogicalKeyboardKey.digit1.keyId;
      if (digit >= 0 && digit < bag.items.length) {
        useItem(bag.items.keys.elementAt(digit));
      }
    }
    return KeyEventResult.handled;
  }

  // ---- co-op mirroring (guest) ----

  /// Shared reward for a kill made on the host.
  void gainReward(int xp, int goldAmount) {
    kills++;
    xpEarned += xp;
    _gainGold(goldAmount);
    _healForKill();
    _applyLevelUps();
  }

  /// Switch to the host's room.
  void mirrorRoom(int index, {bool side = false, bool shop = false}) {
    if (index == roomIndex &&
        side == inSideRoom &&
        shop == inShop &&
        _mirrored) {
      return;
    }
    if (_mirrored && (index > roomIndex || shop)) _payRoom(roomIndex);
    _mirrored = true;
    roomIndex = index;
    inSideRoom = side;
    inShop = shop;
    final target = plan.room(index);
    _loadBlueprint(
      shop
          ? target.shop!
          : side
          ? target.optional!
          : target.blueprint,
    );
  }

  bool _mirrored = false;

  /// Follow the host's room phase (doors open when it is unlocked).
  void mirrorPhase(RoomPhase next) {
    final opened = next == RoomPhase.unlocked && phase != RoomPhase.unlocked;
    phase = next;
    if (!opened) return;
    room.unlockDoors();
    Sfx.play('door');
    _placeFeatures();
    if (blueprint.purpose.isBoss && !inSideRoom) checkpoint();
  }

  // ---- rewards, shop ----

  void _gainGold(int amount) => gold += (amount * (1 + stats.gold)).round();

  void _healForKill() {
    if (stats.killHeal > 0) {
      player.heal((player.maxHp * stats.killHeal).ceil());
    }
  }

  /// An imp's fuse ran out.
  void detonate(Enemy imp) {
    imp.hp = 0;
    removeEnemy(imp);
    addHazard(
      at: imp.position,
      radius: 52,
      delay: 0,
      damage: imp.damage,
      hurtsEnemies: true,
    );
  }

  void _onEnemyKilled(Enemy enemy) {
    removeEnemy(enemy);
    if (clock < reapUntil) {
      reapUntil = -1;
      player.readySkill();
      fx.text(player.position - Vector2(0, 18), 'Reap!', 0xFFFF8070, size: 12);
    }
    fx
      ..burst(
        enemy.position,
        monsterColor(enemy.type) | 0xFF000000,
        count: 14,
        size: 5,
        life: 0.6,
      )
      ..ring(enemy.position, enemy.type.radius * 2.2, 0xFFFFFFFF, life: 0.2);
    final special = enemy.elite != EliteKind.none;
    if (perk(Perk.spread) && _burns.containsKey(enemy)) {
      final at = enemy.position.clone();
      fx.explosion(at, 50, 0xFFFFD080, 0xFFE06010);
      for (final o in _roster.toList()) {
        if (o != enemy && o.position.distanceTo(at) <= 50 + o.type.radius) {
          strike(o, _roll(.5), from: at, knock: 160, trait: WeaponTrait.burn);
        }
      }
    }
    if (pactRefund > 0 && clock < pactUntil) {
      player.heal(pactRefund);
      pactRefund = 0;
    }
    _burns.remove(enemy);
    if (enemy.elite == EliteKind.volatile ||
        enemy.type.onDeath == DeathEffect.blast) {
      addHazard(
        at: enemy.position,
        radius: 46,
        delay: 0.55,
        damage: enemy.damage,
        hurtsEnemies: true,
      );
    }
    if (enemy.type.onDeath == DeathEffect.pool) {
      addHazard(
        at: enemy.position,
        radius: 50,
        delay: 0.8,
        damage: enemy.damage,
        effect: HitEffect.poison,
        hot: 0xFFB8E060,
        cool: 0xFF4A7A2A,
      );
    }
    if (enemy.type.onDeath == DeathEffect.split) {
      summon(enemy, enemy.type.minion, 2);
    }
    if (enemy.isBoss) {
      Sfx.play('bossdie', volume: 0.9);
      Music.play(Music.roomTrack(roomIndex + 1));
      fx.explosion(
        enemy.position,
        120,
        0xFFFFE0A0,
        monsterColor(enemy.type) | 0xFF000000,
      );
      shake(12);
      player.heal((player.maxHp * 0.3).round());
      // Helpers crumble with their master.
      for (final e in _roster.toList()) {
        fx.burst(e.position, 0xFF8A7A90, count: 12);
        removeEnemy(e);
      }
    }
    kills++;
    final xp = Progression.xpAt(enemy.type.xp * (special ? 3 : 1), roomIndex);
    xpEarned += xp;
    _healForKill();
    final roll = SeededRandom.derived(seed, [roomIndex, kills, 9001]);
    final drops = [
      if (enemy.isBoss) ...[
        LootDrop(LootKind.gold, LootTable.bossGold(roomIndex)),
        LootDrop.item(rollUtility(roll)),
      ] else if (special) ...[
        const LootDrop(LootKind.heart, 20),
        if (roll.chance(0.35)) LootDrop.item(rollUtility(roll)),
      ] else
        ?LootTable.roll(roll, room: roomIndex),
    ];
    for (final (i, drop) in drops.indexed) {
      dropLoot(
        drop,
        openSpotNear(enemy.position + Vector2(i * 22, 0), 8),
        shareId: 'k${enemy.netId}-$i',
      );
    }
    final bonus = special ? 10 + roomIndex ~/ 2 : 0;
    _gainGold(bonus);
    coop?.sendReward(xp, bonus);
    _applyLevelUps();
  }

  /// Where this client is: room, side room or merchant.
  int get _place => roomIndex * 4 + (inSideRoom ? 1 : 0) + (inShop ? 2 : 0);

  /// Puts loot on the floor. In co-op every player gets their own gold,
  /// hearts and blessings; an item is a single one that one player takes.
  void dropLoot(LootDrop drop, Vector2 at, {required String shareId}) {
    final shared = coop != null && drop.kind == LootKind.item;
    world.add(Pickup(drop: drop, at: at, shareId: shared ? shareId : null));
    if (isGuest) return;
    coop?.sendDrop({
      'k': drop.kind.index,
      'a': drop.amount,
      'it': ?drop.item?.id,
      'x': at.x.round(),
      'y': at.y.round(),
      'l': _place,
      if (shared) 'id': shareId,
    });
  }

  /// Guest: loot the host dropped.
  void mirrorDrop(Map<String, dynamic> m) {
    if ((m['l'] as num?)?.toInt() != _place) return;
    final kind = LootKind.values[(m['k'] as num).toInt()];
    final amount = (m['a'] as num?)?.toInt() ?? 0;
    final item = utilityById('${m['it']}');
    if (kind == LootKind.item && item == null) return;
    world.add(
      Pickup(
        drop: kind == LootKind.item
            ? LootDrop.item(item!)
            : LootDrop(kind, amount),
        at: Vector2((m['x'] as num).toDouble(), (m['y'] as num).toDouble()),
        shareId: m['id'] as String?,
      ),
    );
  }

  Pickup? _sharedPickup(String id) {
    for (final p in world.children.whereType<Pickup>()) {
      if (p.shareId == id) return p;
    }
    return null;
  }

  /// A shared item was walked over. Host: takes it at once. Guest: asks the
  /// host. False when the bag is full.
  bool claimShared(Pickup pickup) {
    final item = pickup.drop.item;
    if (item == null || !bag.canAdd(item)) return false;
    if (isGuest) {
      coop!.sendClaim(pickup.shareId!);
      return true;
    }
    if (!collect(pickup.drop)) return false;
    pickup.removeFromParent();
    coop?.sendTaken(pickup.shareId!, 0);
    return true;
  }

  /// Host: the guest in [from] wants item [id]; first come, first served.
  void onClaim(int from, String id) {
    final p = _sharedPickup(id);
    if (p == null) return;
    p.removeFromParent();
    coop?.sendTaken(id, from);
  }

  /// Guest: item [id] went to the player in [by].
  void onTaken(String id, int by) {
    final p = _sharedPickup(id);
    if (p == null) return;
    p.removeFromParent();
    if (by == coop?.slot) collect(p.drop);
  }

  void _applyLevelUps({bool quiet = false}) {
    final newLevel = Progression.levelForXp(xpEarned);
    if (level < newLevel && !quiet) {
      Sfx.play('levelup');
      fx
        ..ring(player.position, 60, 0xFFFFE070, life: 0.7, width: 8)
        ..burst(player.position, 0xFFFFE070, count: 24, life: 0.9, gravity: -90)
        ..text(player.position, 'LEVEL UP', 0xFFFFE070, size: 16);
    }
    while (level < newLevel) {
      level++;
      player.maxHp += Progression.hpPerLevel;
      player.attackPower += Progression.attackPerLevel;
      player.maxMp += Progression.mpPerLevel;
      player.restoreMp(Progression.mpPerLevel);
      player.heal(Progression.hpPerLevel, quiet: quiet);
    }
  }

  /// Puts one [id] from the bag on the floor at the hero's feet. It stays
  /// there (the hero has to step away and back to take it again).
  bool dropItem(String id) {
    final item = utilityById(id);
    if (item == null || player.isDead || !bag.take(id)) return false;
    final spot = player.position + player.aim.normalized() * 12;
    world.add(Pickup(drop: LootDrop.item(item), at: spot, dropped: true));
    fx.text(player.position, 'Dropped ${item.name}', 0xFFC8B89A);
    Sfx.play('pickup', volume: .35);
    return true;
  }

  /// Applies a collected [LootDrop]; false leaves it on the floor.
  bool collect(LootDrop drop) {
    switch (drop.kind) {
      case LootKind.heart:
        player.heal((player.maxHp * drop.amount / 100).round());
      case LootKind.gold:
        _gainGold(drop.amount);
        fx.text(player.position, '+${drop.amount} gold', 0xFFFFD860);
      case LootKind.item:
        if (!bag.add(drop.item!)) return false;
        fx.text(player.position, drop.item!.name, 0xFF9AD8F0);
      case LootKind.blessing:
        player.heal(player.maxHp);
        player.attackPower += drop.amount;
        _blessings += drop.amount;
        fx.text(player.position, 'Blessed: +${drop.amount} attack', 0xFFE0C0FF);
    }
    Sfx.play('pickup');
    return true;
  }

  List<UtilityItem> get merchantOffers => merchantStock(seed, roomIndex);

  /// Buys one [item] with gold; false if poor or the bag has no room.
  bool buy(UtilityItem item) {
    final price = item.priceAt(roomIndex);
    if (gold < price || !bag.add(item)) {
      Sfx.play('denied', volume: 0.5);
      return false;
    }
    gold -= price;
    Sfx.play('buy', volume: 0.6);
    checkpoint();
    return true;
  }

  Vector2 _tileCentre(TilePos t) =>
      Vector2((t.x + 0.5) * tileSize, (t.y + 0.5) * tileSize);

  /// Places what a cleared room offers: portal to its side room, the merchant,
  /// and side-room rewards.
  void _placeFeatures() {
    if (_featuresPlaced) return;
    _featuresPlaced = true;
    final bp = blueprint;
    final r = SeededRandom.derived(seed, [bp.index, bp.purpose.index, 6060]);
    void reward(LootDrop drop, int skip) => world.add(
      Pickup(
        drop: drop,
        at: _tileCentre(bp.featureSpot(skip: skip)),
        // Every player gets their own gold and blessing; items are shared.
        shareId: coop != null && drop.kind == LootKind.item
            ? 'f$_place-$skip'
            : null,
      ),
    );
    switch (bp.purpose) {
      case RoomPurpose.shop:
        world.add(
          Merchant(
            at: _tileCentre(bp.featureSpot()),
            onTouch: () => onShop?.call(),
          ),
        );
      case RoomPurpose.treasure:
        for (var i = 0; i < 3; i++) {
          reward(LootDrop(LootKind.gold, 20 + bp.index * 2), i * 7);
        }
        reward(LootDrop.item(rollUtility(r)), 16);
        reward(LootDrop.item(rollUtility(r)), 25);
      case RoomPurpose.shrine:
        reward(LootDrop(LootKind.blessing, 3 + bp.index ~/ 12), 0);
      case RoomPurpose.challenge:
        for (var i = 0; i < 3; i++) {
          reward(LootDrop(LootKind.gold, 30 + bp.index * 2), i * 5);
        }
        reward(LootDrop.item(rollUtility(r)), 18);
      case RoomPurpose.combat || RoomPurpose.boss || RoomPurpose.superboss:
        if (plan.room(roomIndex).optional == null) return;
        world.add(
          SideStairs(
            at: _tileCentre(bp.featureSpot(skip: 6)),
            onTouch: isGuest ? coop!.sendPortal : _enterSideRoom,
          ),
        );
    }
  }

  void _enterSideRoom() {
    if (inSideRoom || _pendingRoom != null) return;
    inSideRoom = true;
    _pendingRoom = plan.room(roomIndex).optional!;
  }

  /// Host: a guest walked into the side-room portal.
  void onRemotePortal() {
    if (inSideRoom || inShop || phase != RoomPhase.unlocked) return;
    if (plan.room(roomIndex).optional == null) return;
    for (final t in world.children.whereType<SideStairs>().toList()) {
      t.removeFromParent();
    }
    _enterSideRoom();
  }

  // ---- co-op: falling, spectating, reviving ----

  /// Slot of the partner the fallen hero watches.
  int? spectating;

  /// Who the camera follows while this hero is down.
  RemotePlayer? get spectateTarget {
    if (!player.isDead) return null;
    bool ok(RemotePlayer? r) => r != null && !r.gone && !r.dead && r.visible;
    final chosen = remotes[spectating];
    if (ok(chosen)) return chosen;
    for (final r in remotes.values) {
      if (ok(r)) return r;
    }
    return null;
  }

  /// Name of the partner being watched.
  String? get spectatingName {
    final t = spectateTarget;
    return t == null ? null : (t.name.isEmpty ? 'your partner' : t.name);
  }

  /// Watch the next standing partner.
  void cycleSpectate() {
    final standing = [
      for (final r in remotes.values)
        if (!r.gone && !r.dead) r.slot,
    ]..sort();
    if (standing.isEmpty) return;
    final now = spectateTarget?.slot;
    final i = now == null ? -1 : standing.indexOf(now);
    spectating = standing[(i + 1) % standing.length];
  }

  /// A fallen hero rises with half health.
  void revive() {
    if (!player.isDead) return;
    player.revive((player.maxHp * 0.5).round());
    fx
      ..ring(player.position, 110, 0xFFFFE8A0, life: 0.9, width: 12)
      ..burst(player.position, 0xFFFFE070, count: 36, gravity: -120)
      ..text(player.position, 'Revived', 0xFFFFE870, size: 16);
    Sfx.play('revive');
    onRevived?.call();
  }

  bool _wiped = false;

  /// Host: ends the session once every hero is down.
  void _checkWipe() {
    if (_wiped || coop == null || !player.isDead || _partnersAlive) return;
    _wiped = true;
    coop!.sendPartyWiped();
    onPartyWiped?.call();
  }

  /// A partner left; the others play on.
  void partnerLeft(int slot) {
    final r = remotes[slot];
    if (r == null) return;
    r
      ..gone = true
      ..visible = false;
    if (slot != 0) onPartnerLeft?.call(r.name.isEmpty ? 'A partner' : r.name);
  }

  // ---- frame loop ----

  @override
  void update(double dt) {
    // Long frames (app resumed, slow device) must not tunnel through walls.
    final real = math.min(dt, 0.05);
    var step = real;
    if (_hitStop > 0) {
      _hitStop -= real;
      step = real * 0.1;
    } else if (_slowMo > 0) {
      _slowMo -= real;
      step = real * 0.35;
    }
    clock += step;
    _updateLeap(step);
    _updateScene(real);
    final controls = !inScene && !player.isDead;
    if (joystick.isVisible != controls) {
      joystick.isVisible = controls;
      for (final b in camera.viewport.children.whereType<ActionButton>()) {
        b.isVisible = controls;
      }
    }
    if (!inScene) _calm = math.max(0, _calm - step);
    super.update(step);
    if (attackHeld) attack();
    if (!isGuest) _updateBurns(step);
    _updateSpin(step);
    _separate(step);
    _moveCamera(real);
    coop?.update(real);
    if (isGuest) return;
    _checkWipe();
    if (player.isDead && !_partnersAlive) return;
    if (phase == RoomPhase.combat && _pendingRoom == null) {
      // Reinforcements arrive when the wave is nearly beaten.
      if (_moreWaves && _roster.length <= 1) _spawnWave();
      if (_roster.isEmpty) _clearRoom();
    }
    // Walking through the open exit leaves the room.
    if (phase == RoomPhase.unlocked &&
        heroes.any(
          (h) =>
              !h.isDead &&
              room.exit.contains(Offset(h.position.x, h.position.y)),
        )) {
      _nextRoom();
    }
    final next = _pendingRoom;
    if (next != null) {
      _pendingRoom = null;
      _loadBlueprint(next);
    }
  }

  /// Enemies push each other apart, so they surround the hero.
  void _separate(double dt) {
    for (final e in _roster) {
      // Bosses are solid: the hero cannot stand inside them.
      final d = player.position - e.position;
      final gap = e.type.radius + Player.radius - d.length;
      if (!e.isBoss || gap <= 0) continue;
      if (d.length2 < 0.01) d.setValues(0, 1);
      final push = d.normalized() * math.min(gap, 260 * dt);
      final p = room.move(
        Offset(player.x, player.y),
        Offset(push.x, push.y),
        Player.radius,
      );
      player.position.setValues(p.dx, p.dy);
    }
    if (isGuest) return;
    for (var i = 0; i < _roster.length; i++) {
      for (var j = i + 1; j < _roster.length; j++) {
        final a = _roster[i], b = _roster[j];
        final d = b.position - a.position;
        final gap = a.type.radius + b.type.radius + 4 - d.length;
        if (gap <= 0) continue;
        if (d.length2 < 0.01) d.setValues(1, 0.3 * i);
        final push = d.normalized() * math.min(gap, 120 * dt);
        for (final (e, v) in [(a, -push), (b, push)]) {
          if (e.isBoss || e.isRooted) continue;
          final p = room.move(
            Offset(e.x, e.y),
            Offset(v.x, v.y),
            e.type.radius,
          );
          e.position.setValues(p.dx, p.dy);
        }
      }
    }
  }

  /// Transition -> Next: only the new room is kept in the world. Behind every
  /// boss lies the merchant's room.
  void _nextRoom() {
    if (inShop) checkpoint();
    phase = RoomPhase.transition;
    final shop = plan.room(roomIndex).shop;
    if (shop != null && !inShop) {
      inShop = true;
      _pendingRoom = shop;
      return;
    }
    roomIndex++;
    inSideRoom = inShop = false;
    _pendingRoom = plan.room(roomIndex).blueprint;
  }

  /// Admin playtesting: leave the room at once, whatever is in it.
  /// [to] jumps straight to that room; without it the run moves on as if
  /// the exit was taken (a boss room still leads to the merchant).
  void skipRoom({int? to}) {
    if (isGuest || _pendingRoom != null || phase == RoomPhase.transition) {
      return;
    }
    if (to == null) return _nextRoom();
    phase = RoomPhase.transition;
    roomIndex = to;
    inSideRoom = inShop = false;
    _pendingRoom = plan.room(roomIndex).blueprint;
  }

  /// The next boss (or superboss) room after the current one.
  int get nextBossRoom => _nextWhere((p) => p.isBoss);

  /// The next superboss room after the current one.
  int get nextSuperbossRoom => _nextWhere((p) => p == RoomPurpose.superboss);

  int _nextWhere(bool Function(RoomPurpose) test) {
    var i = roomIndex + 1;
    while (!test(DungeonGenerator.purposeFor(i))) {
      i++;
    }
    return i;
  }

  void _loadBlueprint(RoomBlueprint bp) {
    phase = RoomPhase.transition;
    for (final e in _roster) {
      e.removeFromParent();
    }
    _roster.clear();
    for (final c in world.children.toList()) {
      if (c is Enemy ||
          c is Projectile ||
          c is HeroShot ||
          c is Hazard ||
          c is Pickup ||
          c is Trigger ||
          c is SideStairs ||
          c is Merchant) {
        c.removeFromParent();
      }
    }
    fx.clear();
    _burns.clear();
    _secondWindUsed = false;
    _tenderTarget = null;
    doubleNextHit = critNextHit = false;
    blueprint = bp;
    room = TestRoom.fromBlueprint(blueprint, tileSize: tileSize);
    player.room = room;
    player.position.setFrom(_tileCentre(bp.playerSpawn));
    _spinTicks = 0;
    _buildRoomVisuals();
    _featuresPlaced = false;
    for (final r in remotes.values) {
      r.visible = false;
    }
    _moveCamera(1);
    phase = RoomPhase.combat;
    _enterRoom();
  }

  @override
  void onRemove() {
    coop?.close();
    super.onRemove();
  }

  void _clearRoom() {
    phase = RoomPhase.cleared;
    room.unlockDoors();
    Sfx.play('door');
    if (blueprint.waves.isNotEmpty && !blueprint.purpose.isBoss) {
      // A glowing side stairwell gets its own, runic version.
      final stairs = !inSideRoom && plan.room(roomIndex).optional != null;
      Sfx.play(stairs ? 'runes' : 'cleared', volume: 0.45);
    }
    phase = RoomPhase.unlocked;
    if (RootBonus.key(rootLevel(RootKind.mana)) && blueprint.waves.isNotEmpty) {
      player.restoreMp((player.maxMp / 3).round());
    }
    if (!inSideRoom && !inShop) _payRoom(roomIndex);
    _placeFeatures();
    // A fallen superboss brings every fallen hero back.
    if (blueprint.purpose == RoomPurpose.superboss &&
        !inSideRoom &&
        coop != null) {
      revive();
      coop!.sendRevive();
    }
    if (blueprint.purpose.isBoss) checkpoint();
  }
}

/// Dark vignette over the screen edges for a torch-lit dungeon mood.
class _Vignette extends Component with HasGameReference<ApeironGame> {
  _Vignette() : super(priority: -5);

  final _paint = Paint();
  Rect _rect = Rect.zero;

  @override
  void render(Canvas canvas) {
    final rect = Rect.fromLTWH(0, 0, game.size.x, game.size.y);
    if (rect != _rect) {
      _rect = rect;
      _paint.shader = const RadialGradient(
        radius: 0.9,
        colors: [Color(0x00000000), Color(0x00000000), Color(0x90000000)],
        stops: [0, 0.5, 1],
      ).createShader(rect);
    }
    canvas.drawRect(rect, _paint);
  }
}
