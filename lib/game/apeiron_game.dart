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
import 'combat/enemy_types.dart';
import 'combat/equipment.dart';
import 'combat/progression.dart';
import 'combat/shop.dart';
import 'components/action_button.dart';
import 'components/boss.dart';
import 'components/effects.dart';
import 'components/enemy.dart';
import 'components/hud.dart';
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
/// [victory] is reached after the last room of the dungeon.
enum RoomPhase { combat, cleared, unlocked, transition, victory }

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
    this.onDeath,
    this.onVictory,
    this.onShop,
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
  final inventory = Inventory();
  final int attackPower;
  final int defense;
  final double speed;
  final Color? heroColor;
  final void Function()? onDeath;
  final void Function()? onVictory;

  /// Called when the hero meets the merchant (UI pauses the game).
  final void Function()? onShop;

  /// Co-op link (null = single player). The guest mirrors the host's world.
  final CoopLink? coop;

  /// Guest only: the host finished the dungeon or left.
  final void Function({required bool victory})? onCoopEnd;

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
  int xpEarned = 0;
  int gold = 0;
  int level = 1;
  int roomIndex = 0;
  bool inSideRoom = false;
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
  late final JoystickComponent joystick;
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
    blueprint = plan.rooms.first.blueprint;
    room = TestRoom.fromBlueprint(blueprint, tileSize: tileSize);
    world.add(fx);
    _buildRoomVisuals();

    joystick = JoystickComponent(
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
      style: kAttackStyles[characterClass]!,
      maxHp: maxHp,
      maxMp: maxMp,
      attackPower: attackPower,
      defense: defense,
      speed: speed,
      start: _tileCentre(blueprint.playerSpawn),
    );
    player.spriteBase = GameArt.heroSprites[characterClass.name];
    if (heroColor != null) player.bodyColor = heroColor!;
    player.onDeath = () => onDeath?.call();
    world.add(player);

    final link = coop;
    if (link != null) {
      remote = RemotePlayer(onDamage: link.sendDamage);
      world.add(remote!);
      link.attach(this);
    }

    if (!isGuest) _startRoom();

    camera.viewport.addAll([
      _Vignette(),
      joystick,
      ActionButton(
        label: '',
        icon: player.style.weapon,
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
    camera.viewfinder.zoom = (size.y / 205).clamp(1.8, 5.0);
  }

  void shake(double amount) => _shake = math.max(_shake, amount);

  /// Follows the hero smoothly, leaning towards the aim, inside the room.
  void _moveCamera(double dt) {
    final view = size / camera.viewfinder.zoom;
    double axis(double want, double view, double room) => view >= room
        ? room / 2
        : want.clamp(view / 2, room - view / 2).toDouble();
    final want = player.position + player.aim * 14;
    final goal = Vector2(
      axis(want.x, view.x, room.width),
      axis(want.y, view.y, room.height),
    );
    final now = camera.viewfinder.position;
    final next = now + (goal - now) * math.min(1, dt * 9);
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

  void _startRoom() {
    phase = RoomPhase.combat;
    _wave = 0;
    final boss = blueprint.bossSpawn;
    if (boss != null) {
      _addEnemy(
        Boss(
          type: bossForRoom(blueprint.index),
          difficulty: blueprint.difficulty,
          start: _tileCentre(boss),
        ),
      );
    } else {
      _spawnWave();
    }
    if (_roster.isEmpty) _clearRoom();
  }

  bool get _moreWaves => _wave < blueprint.waves.length;

  void _spawnWave() {
    if (!_moreWaves) return;
    final bp = blueprint;
    final wave = _wave++;
    final roll = SeededRandom.derived(seed, [bp.index, 4242, wave]);
    final eliteAt =
        bp.purpose == RoomPurpose.challenge ||
            bp.index >= 2 && roll.chance(0.2 + 0.015 * bp.index)
        ? roll.nextInt(bp.waves[wave].length)
        : -1;
    for (final (slot, spot) in bp.waves[wave].indexed) {
      final type = CombatMath.pickType(bp.index, slot, roll.nextInt(8));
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
      // Rats come in packs.
      if (type.id == 'rat') spawn(type, at + Vector2(8, 6));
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

  /// Boss helpers arrive in a circle around [boss].
  void summon(Enemy boss, String typeId, int count) {
    final type = kEnemyTypes.firstWhere((t) => t.id == typeId);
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
    return e.elite != EliteKind.none || busy < 3 + roomIndex ~/ 5;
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
    if (!player.canAttack) return;
    _aim();
    final step = player.beginAttack();
    if (step == null) return;
    coop?.noteAttack();
    final aim = player.aim, angle = math.atan2(aim.y, aim.x);
    final shot = player.style.shot;
    if (shot != null) {
      Sfx.play(shot == HeroShotKind.arrow ? 'swing' : 'shoot', volume: 0.35);
      world.add(
        HeroShot(
          start: player.position + aim * 14,
          velocity: aim * (shot == HeroShotKind.arrow ? 430.0 : 330.0),
          damage: _roll(step.power),
          kind: shot,
          knock: step.knock,
          heavy: step.heavy,
          blast: step.blast,
          pierce: step.pierce,
          heal: step.heal,
        ),
      );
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
      );
      if (step.heal > 0) player.heal(step.heal);
    }
  }

  void dodge() {
    if (!player.dodge()) return;
    Sfx.play('dodge', volume: 0.5);
    fx.burst(player.position, 0xFFB0A890, count: 8, speed: 70, size: 4);
  }

  /// Damage of one hero hit; 10% are criticals.
  int _roll(double power) {
    final crit = _combatRng.chance(0.1) ? 1.75 : 1.0;
    final spread = 0.92 + _combatRng.nextDouble() * 0.16;
    return math.max(1, (player.attackPower * power * crit * spread).round());
  }

  /// Any damage to an enemy goes through here. Host: applies it, with kill
  /// rewards. Guest: asks the host to do it.
  void strike(
    Enemy e,
    int dmg, {
    Vector2? from,
    double knock = 0,
    bool heavy = false,
  }) {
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
      coop!.sendHit(e.netId, dmg, knock: knock, heavy: heavy);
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

  /// Host: a hit reported by the guest.
  void applyRemoteHit(
    int enemyId,
    int dmg, {
    double knock = 0,
    bool heavy = false,
  }) {
    for (final e in _roster) {
      if (e.netId == enemyId) {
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
    if (!player.spendMp(a.mpCost, rankedCooldown(a, level))) return false;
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
    }
    return KeyEventResult.handled;
  }

  // ---- co-op mirroring (guest) ----

  /// Shared reward for a kill made on the host.
  void gainReward(int xp, int goldAmount) {
    kills++;
    xpEarned += xp;
    gold += goldAmount;
    _applyLevelUps();
  }

  /// Switch to the host's room.
  void mirrorRoom(int index, bool side) {
    if (index == roomIndex && side == inSideRoom && _mirrored) return;
    _mirrored = true;
    roomIndex = index;
    inSideRoom = side;
    _loadBlueprint(
      side ? plan.rooms[index].optional! : plan.rooms[index].blueprint,
    );
  }

  bool _mirrored = false;

  /// Follow the host's room phase (doors open when it is unlocked).
  void mirrorPhase(RoomPhase next) {
    if (next == RoomPhase.unlocked && phase != RoomPhase.unlocked) {
      room.unlockDoors();
    }
    phase = next;
  }

  // ---- equipment, rewards, shop ----

  /// Equips bag item [itemIndex], applying stat deltas to the hero.
  void equip(int itemIndex) {
    final before = inventory.bonus;
    inventory.equip(itemIndex);
    _applyBonusDelta(before);
  }

  void unequip(EquipSlot slot) {
    final before = inventory.bonus;
    inventory.unequip(slot);
    _applyBonusDelta(before);
  }

  void _applyBonusDelta(({int attack, int defense, int maxHp, int maxMp}) b) {
    final n = inventory.bonus;
    player.attackPower += n.attack - b.attack;
    player.defense += n.defense - b.defense;
    player.maxHp += n.maxHp - b.maxHp;
    player.maxMp += n.maxMp - b.maxMp;
    player.hp = player.hp.clamp(1, player.maxHp);
    player.mp = player.mp.clamp(0, player.maxMp);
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
      ..burst(enemy.position, enemy.type.color, count: 14, size: 5, life: 0.6)
      ..ring(enemy.position, enemy.type.radius * 2.2, 0xFFFFFFFF, life: 0.2);
    final special = enemy.elite != EliteKind.none;
    if (enemy.elite == EliteKind.volatile || enemy.type.id == 'bomber') {
      addHazard(
        at: enemy.position,
        radius: 46,
        delay: 0.55,
        damage: enemy.damage,
        hurtsEnemies: true,
      );
    }
    if (enemy.isBoss) {
      fx.explosion(enemy.position, 120, 0xFFFFE0A0, enemy.type.color);
      shake(12);
      player.heal((player.maxHp * 0.3).round());
      // Helpers crumble with their master.
      for (final e in _roster.toList()) {
        fx.burst(e.position, 0xFF8A7A90, count: 12);
        removeEnemy(e);
      }
    }
    kills++;
    final xp = enemy.type.xp * (special ? 3 : 1);
    xpEarned += xp;
    final drop = special
        ? LootDrop(LootKind.potion, 25 + roomIndex)
        : LootTable.roll(
            SeededRandom.derived(seed, [roomIndex, kills, 9001]),
            boss: enemy.isBoss,
            room: roomIndex,
          );
    if (drop != null) _drop(drop, enemy.position);
    final gear = GearTable.roll(
      SeededRandom.derived(seed, [roomIndex, kills, 777]),
      boss: enemy.isBoss,
      room: roomIndex,
    );
    if (gear != null) {
      _drop(LootDrop(LootKind.item, gear), enemy.position + Vector2(16, 0));
    }
    var goldShare = special ? 10 + roomIndex : 0;
    gold += goldShare;
    if (drop != null && drop.kind == LootKind.gold) goldShare += drop.amount;
    coop?.sendReward(xp, goldShare);
    _applyLevelUps();
  }

  void _drop(LootDrop drop, Vector2 at) =>
      world.add(Pickup(drop: drop, at: openSpotNear(at, 8)));

  void _applyLevelUps() {
    final newLevel = Progression.levelForXp(xpEarned);
    if (level < newLevel) {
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
      player.heal(Progression.hpPerLevel);
    }
  }

  /// Applies a collected [LootDrop].
  void collect(LootDrop drop) {
    Sfx.play('pickup');
    switch (drop.kind) {
      case LootKind.potion:
        player.heal(drop.amount);
      case LootKind.gold:
        gold += drop.amount;
        fx.text(player.position, '+${drop.amount} gold', 0xFFFFD860);
      case LootKind.item:
        inventory.add(drop.amount);
        fx.text(player.position, kEquipment[drop.amount].name, 0xFF9AD8F0);
      case LootKind.blessing:
        player.heal(player.maxHp);
        player.attackPower += drop.amount;
        fx.text(player.position, 'Blessed: +${drop.amount} attack', 0xFFE0C0FF);
    }
  }

  /// Buys [item] with gold; returns false if the hero cannot afford it.
  bool buy(ShopItem item) {
    if (gold < item.price) return false;
    gold -= item.price;
    switch (item.effect) {
      case ShopEffect.heal:
        player.heal(item.amount);
      case ShopEffect.maxHp:
        player.maxHp += item.amount;
        player.heal(item.amount);
      case ShopEffect.attack:
        player.attackPower += item.amount;
      case ShopEffect.defense:
        player.defense += item.amount;
    }
    return true;
  }

  Vector2 _tileCentre(TilePos t) =>
      Vector2((t.x + 0.5) * tileSize, (t.y + 0.5) * tileSize);

  /// Places what a cleared room offers: portal to its side room (main rooms),
  /// the merchant (after bosses), and side-room rewards.
  void _placeFeatures() {
    if (_featuresPlaced) return;
    _featuresPlaced = true;
    final bp = blueprint;
    void reward(LootKind kind, int amount, int skip) => world.add(
      Pickup(
        drop: LootDrop(kind, amount),
        at: _tileCentre(bp.featureSpot(skip: skip)),
      ),
    );
    if (inSideRoom) {
      switch (bp.purpose) {
        case RoomPurpose.treasure:
          for (var i = 0; i < 3; i++) {
            reward(LootKind.gold, 20 + bp.index * 2, i * 7);
          }
          reward(LootKind.potion, 40, 25);
        case RoomPurpose.shrine:
          reward(LootKind.blessing, 3, 0);
        case RoomPurpose.challenge:
          for (var i = 0; i < 3; i++) {
            reward(LootKind.gold, 30 + bp.index * 3, i * 5);
          }
        case RoomPurpose.combat:
        case RoomPurpose.boss:
          break;
      }
      return;
    }
    if (bp.purpose == RoomPurpose.boss) {
      world.add(
        Trigger(
          at: _tileCentre(bp.featureSpot()),
          color: const Color(0xFFC09A3A),
          onTouch: () => onShop?.call(),
        ),
      );
    }
    if (plan.rooms[roomIndex].optional != null) {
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
    _pendingRoom = plan.rooms[roomIndex].optional!;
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
    super.update(step);
    if (attackHeld) attack();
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

  /// Transition -> Next: only the new room is kept in the world.
  void _nextRoom() {
    phase = RoomPhase.transition;
    if (!inSideRoom && roomIndex + 1 >= plan.rooms.length) {
      phase = RoomPhase.victory;
      coop?.sendEnd(victory: true);
      onVictory?.call();
      return;
    }
    roomIndex++;
    inSideRoom = false;
    _pendingRoom = plan.rooms[roomIndex].blueprint;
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
          c is Trigger) {
        c.removeFromParent();
      }
    }
    fx.clear();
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
    if (!isGuest) _startRoom();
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
    _placeFeatures();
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
