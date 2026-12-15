import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame/input.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../features/character/domain/character_class.dart';
import 'art/game_art.dart';
import 'art/sfx.dart';
import 'combat/abilities.dart';
import 'combat/attack_style.dart';
import 'combat/bosses.dart';
import 'combat/enemy_types.dart';
import 'combat/gear.dart';
import 'combat/progression.dart';
import 'combat/run_save.dart';
import 'combat/utility_items.dart';
import 'components/action_button.dart';
import 'components/boss.dart';
import 'components/effects.dart';
import 'components/enemy.dart';
import 'components/hud.dart';
import 'components/item_belt.dart';
import 'components/pickup.dart';
import 'components/player.dart';
import 'components/projectile.dart';
import 'coop/coop_link.dart';
import 'coop/coop_transport.dart';
import 'coop/remote_player.dart';
import 'generation/dungeon_generator.dart';
import 'generation/room_blueprint.dart';
import 'generation/seeded_random.dart';
import 'world/room_view.dart';
import 'world/test_room.dart';

/// Room flow: Combat -> Cleared -> Unlocked -> Transition -> next room.
enum RoomPhase { combat, cleared, unlocked, transition }

/// The joystick; hidden while a boss makes its entrance.
class HudJoystick extends JoystickComponent with HasVisibility {
  HudJoystick({super.knob, super.background, super.margin});
}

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
    this.useArt = false,
  }) : super(world: World());

  /// Load sprites and sounds (off in unit tests, which draw plain shapes).
  final bool useArt;

  final int seed;
  final int maxHp;
  final int maxMp;
  final CharacterClass characterClass;

  /// Ids of the worn gear; it cannot be changed during a run.
  final List<String> gear;
  late final loadout = Loadout.of(characterClass, gear);
  GearStats get stats => loadout.stats;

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

  RemotePlayer? remote;
  bool get isGuest => coop?.role == CoopRole.guest;

  /// Living-or-dead heroes present in this room (local + visible partner).
  Iterable<Damageable> get heroes sync* {
    yield player;
    final r = remote;
    if (r != null && r.visible) yield r;
  }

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

  /// Leaving now keeps the run (single player only).
  bool get canLeaveSafely =>
      coop == null &&
      !player.isDead &&
      (inShop ||
          !inSideRoom &&
              blueprint.purpose.isBoss &&
              phase == RoomPhase.unlocked);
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
  late final HudJoystick joystick;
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
        Sfx.startAmbient();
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

    joystick = HudJoystick(
      knob: CircleComponent(
        radius: 24,
        paint: Paint()..color = const Color(0xCCB89B5E),
      ),
      background: CircleComponent(
        radius: 56,
        paint: Paint()..color = const Color(0x55000000),
      ),
      margin: const EdgeInsets.only(left: 44, bottom: 30),
    );

    player = Player(
      room: room,
      joystick: joystick,
      style: loadout.weapon.style!,
      stats: stats,
      maxHp: maxHp + stats.hp,
      maxMp: maxMp + stats.mp,
      attackPower: attackPower,
      defense: defense,
      speed: speed * (1 + stats.speed),
      start: _tileCentre(blueprint.playerSpawn),
    );
    player.spriteBase = GameArt.heroSprites[characterClass.name];
    if (heroColor != null) player.bodyColor = heroColor!;
    player
      ..onDeath = (() => onDeath?.call())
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
    }
    world.add(player);

    final link = coop;
    if (link != null) {
      remote = RemotePlayer(onDamage: link.sendDamage);
      world.add(remote!);
      link.attach(this);
    }

    _enterRoom();

    camera.viewport.addAll([
      _Vignette(),
      joystick,
      ActionButton(
        label: '',
        icon: player.style.weapon,
        recolor: player.style.recolor,
        radius: 42,
        color: const Color(0xFF8E2F2F),
        margin: const EdgeInsets.only(right: 40, bottom: 28),
        onPressed: () {
          attackHeld = true;
          attack();
        },
        onReleased: () => attackHeld = false,
      ),
      ActionButton(
        label: 'SKILL',
        radius: 30,
        color: const Color(0xFF3A5A8E),
        margin: const EdgeInsets.only(right: 116, bottom: 94),
        onPressed: useAbility,
        cooldown: () => player.abilityCooldownFraction,
        enabled: () => player.mp >= ability.mpCost,
      ),
      ActionButton(
        label: 'DODGE',
        radius: 30,
        color: const Color(0xFF3F6B4A),
        margin: const EdgeInsets.only(right: 138, bottom: 20),
        onPressed: dodge,
        cooldown: () => player.dodgeCooldownFraction,
      ),
      ItemBelt(this),
      Hud(this),
    ]);
    camera.viewfinder.anchor = Anchor.center;
    _moveCamera(1);
  }

  // ---- camera ----

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    // About 6.5 tiles of height on every screen.
    _zoom = (size.y / 205).clamp(1.8, 5.0);
    camera.viewfinder.zoom = _zoom;
  }

  double _zoom = 2;

  void shake(double amount) => _shake = math.max(_shake, amount);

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
    final want = star?.position ?? player.position + player.aim * 14;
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

  void _startRoom() {
    phase = RoomPhase.combat;
    _wave = 0;
    final boss = blueprint.bossSpawn;
    if (boss != null) {
      _addEnemy(
        Boss(
          type: bossForRoom(seed, blueprint.index),
          difficulty: blueprint.difficulty,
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
            damage: _roll(step.power),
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
    for (final e in _roster.toList()) {
      final d = e.position - player.position;
      final dist = d.length;
      if (dist > step.reach + e.type.radius) continue;
      // Very close enemies are always hit; others must be inside the arc.
      if (dist > 20 && d.normalized().dot(aim) < math.cos(step.halfArc)) {
        continue;
      }
      strike(
        e,
        _roll(step.power),
        from: player.position,
        knock: step.knock,
        heavy: step.heavy,
        trait: player.style.trait,
      );
      if (step.heal > 0) player.heal(step.heal);
    }
  }

  void dodge() {
    if (inScene || !player.dodge()) return;
    Sfx.play('dodge', volume: 0.5);
    fx.burst(player.position, 0xFFB0A890, count: 8, speed: 70, size: 4);
  }

  /// Damage of one hero hit; at least 10% are criticals.
  int _roll(double power) {
    final crit = _combatRng.chance(0.1 + stats.crit) ? 1.75 : 1.0;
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
        player.heal((player.maxHp * 0.015).ceil());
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
      final left = _burns[e]!;
      if (e.isDead || left < 1) {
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
    Sfx.play('pickup');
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
    } else {
      return null;
    }
    fx
      ..ring(player.position, 130, 0xFFFFB040, life: 0.8, width: 12)
      ..burst(player.position, 0xFFFFD070, count: 40, speed: 200, gravity: -80)
      ..text(player.position, 'Death denied', 0xFFFFD870, size: 16);
    Sfx.play('levelup');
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
  );

  /// Stores the run if this is a safe moment.
  void checkpoint() {
    if (canLeaveSafely) onCheckpoint?.call(snapshot());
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
    fx.text(player.position, '+$earned Aperon', 0xFFC8A8F8, size: 13);
  }

  /// Host: a hit reported by the guest.
  void applyRemoteHit(
    int enemyId,
    int dmg, {
    double knock = 0,
    bool heavy = false,
    bool chill = false,
  }) {
    for (final e in _roster) {
      if (e.netId == enemyId) {
        if (chill) e.chill(1.5);
        strike(e, dmg, from: remote?.position, knock: knock, heavy: heavy);
        return;
      }
    }
  }

  AbilityData get ability => kAbilities[characterClass]!;
  int get abilityLevel => abilityRank(level);

  /// Casts the class ability (costs MP, has a cooldown). Returns true if cast.
  bool useAbility() {
    final a = ability;
    if (inScene) return false;
    final wait = rankedCooldown(a, level) * (1 - stats.cooldown);
    if (!player.spendMp(a.mpCost, wait)) return false;
    _calm = 0;
    Sfx.play('ability');
    _aim();
    final power = rankedPower(a, level);
    switch (a.kind) {
      case AbilityKind.whirlwind:
        player.spin(0.75);
        _spinTicks = 3;
        _spinTimer = 0;
        _updateSpin(0);
      case AbilityKind.healingAura:
        player.heal((player.maxHp * power).round());
        fx
          ..ring(player.position, 95, 0xFFFFE890, life: 0.6, width: 10)
          ..ring(player.position, 60, 0xFF8CE88C, life: 0.5)
          ..burst(
            player.position,
            0xFFB8F0A0,
            count: 30,
            speed: 120,
            size: 5,
            life: 1,
            gravity: -120,
          );
        _shockwave(95, 1.5);
      case AbilityKind.shieldWall:
        player.shield(power);
        fx.ring(player.position, 80, 0xFFB8DCFF, width: 9);
        _shockwave(80, 0.8);
        shake(4);
      case AbilityKind.multishot:
        final count = 4 + abilityLevel;
        final angle = math.atan2(player.aim.y, player.aim.x);
        for (var i = 0; i < count; i++) {
          final d = angle + (i - (count - 1) / 2) * 0.14;
          world.add(
            HeroShot(
              start: player.position + player.aim * 12,
              velocity: Vector2(math.cos(d), math.sin(d)) * 450,
              damage: _roll(power),
              kind: HeroShotKind.arrow,
              knock: 180,
              heavy: true,
              pierce: 1,
            ),
          );
        }
        shake(2);
      case AbilityKind.fireball:
        world.add(
          HeroShot(
            start: player.position + player.aim * 16,
            velocity: player.aim * 270,
            damage: _roll(power),
            kind: HeroShotKind.fireball,
            knock: 320,
            heavy: true,
            blast: 70,
          ),
        );
    }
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
    final range = ability.range;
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
          _roll(rankedPower(ability, level) * 0.45),
          from: player.position,
          knock: _spinTicks == 0 ? 300 : 40,
          heavy: _spinTicks == 0,
        );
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
    if (next == RoomPhase.unlocked && phase != RoomPhase.unlocked) {
      room.unlockDoors();
      if (inShop) _placeFeatures();
    }
    phase = next;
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
      _drop(drop, enemy.position + Vector2(i * 22, 0));
    }
    final bonus = special ? 10 + roomIndex ~/ 2 : 0;
    _gainGold(bonus);
    coop?.sendReward(
      xp,
      drops
          .where((d) => d.kind == LootKind.gold)
          .fold(bonus, (a, d) => a + d.amount),
    );
    _applyLevelUps();
  }

  void _drop(LootDrop drop, Vector2 at) =>
      world.add(Pickup(drop: drop, at: openSpotNear(at, 8)));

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
    if (gold < price || !bag.add(item)) return false;
    gold -= price;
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
          Trigger(
            at: _tileCentre(bp.featureSpot(skip: 6)),
            color: const Color(0xFF3A7AC0),
            onTouch: _enterSideRoom,
          ),
        );
    }
  }

  void _enterSideRoom() {
    inSideRoom = true;
    _pendingRoom = plan.room(roomIndex).optional!;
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
    }
    _updateScene(real);
    if (joystick.isVisible == inScene) {
      joystick.isVisible = !inScene;
      for (final b in camera.viewport.children.whereType<ActionButton>()) {
        b.isVisible = !inScene;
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
    if (player.isDead && remote?.visible != true) return;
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
          if (e.isBoss) continue;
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
          c is Merchant) {
        c.removeFromParent();
      }
    }
    fx.clear();
    _burns.clear();
    blueprint = bp;
    room = TestRoom.fromBlueprint(blueprint, tileSize: tileSize);
    player.room = room;
    player.position.setFrom(_tileCentre(bp.playerSpawn));
    _spinTicks = 0;
    _buildRoomVisuals();
    _featuresPlaced = false;
    remote?.visible = false;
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
    phase = RoomPhase.unlocked;
    if (!inSideRoom && !inShop) _payRoom(roomIndex);
    _placeFeatures();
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
