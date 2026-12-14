import 'package:flame/components.dart';
import 'package:flame/experimental.dart' show Rectangle;
import 'package:flame/game.dart';
import 'package:flame/input.dart';
import 'package:flutter/material.dart';

import '../features/character/domain/character_class.dart';
import 'combat/abilities.dart';
import 'combat/enemy_types.dart';
import 'combat/equipment.dart';
import 'combat/progression.dart';
import 'combat/shop.dart';
import 'coop/coop_link.dart';
import 'coop/coop_transport.dart';
import 'coop/remote_player.dart';
import 'components/enemy.dart';
import 'components/hud.dart';
import 'components/pickup.dart';
import 'components/projectile.dart';
import 'components/player.dart';
import 'generation/dungeon_generator.dart';
import 'generation/room_blueprint.dart';
import 'generation/seeded_random.dart';
import 'world/test_room.dart';

/// Room flow: Combat -> Cleared -> Unlocked -> Transition -> next room.
/// [victory] is reached after the last room of the dungeon.
enum RoomPhase { combat, cleared, unlocked, transition, victory }

/// Root Flame game (Phase 4): the first generated room with enemies, a
/// joystick-driven player with an attack button, HUD and door unlocking.
class ApeironGame extends FlameGame {
  ApeironGame({
    this.seed = 1,
    this.maxHp = 100,
    this.maxMp = 50,
    this.characterClass = CharacterClass.warrior,
    this.attackPower = 10,
    this.defense = 5,
    this.speed = 110,
    this.attackRange = 52,
    this.heroColor,
    this.onDeath,
    this.onVictory,
    this.onShop,
    this.coop,
    this.onCoopEnd,
  }) : super(world: World());

  final int seed;
  final int maxHp;
  final int maxMp;
  final CharacterClass characterClass;
  final inventory = Inventory();
  final int attackPower;
  final int defense;
  final double speed;
  final double attackRange;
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
  bool _challengeRewarded = false;
  late final DungeonPlan plan;
  Component? _roomRoot;

  /// Enemies act only while the room is in combat.
  bool get roomActive => phase == RoomPhase.combat;
  Iterable<Enemy> get enemies => world.children.whereType<Enemy>();
  late RoomBlueprint blueprint;

  static const tileSize = 32.0;

  late TestRoom room;
  late final JoystickComponent joystick;
  late final Player player;

  @override
  Color backgroundColor() => const Color(0xFF0B0907);

  @override
  Future<void> onLoad() async {
    plan = const DungeonGenerator().generate(seed);
    blueprint = plan.rooms.first.blueprint;
    room = TestRoom.fromBlueprint(blueprint, tileSize: tileSize);
    _buildRoomVisuals();

    joystick = JoystickComponent(
      knob: CircleComponent(
        radius: 22,
        paint: Paint()..color = const Color(0xCCB89B5E),
      ),
      background: CircleComponent(
        radius: 52,
        paint: Paint()..color = const Color(0x55000000),
      ),
      margin: const EdgeInsets.only(left: 48, bottom: 36),
    );
    camera.viewport.add(joystick);

    player = Player(
      room: room,
      joystick: joystick,
      maxHp: maxHp,
      maxMp: maxMp,
      attackPower: attackPower,
      defense: defense,
      speed: speed,
      attackRange: attackRange,
      start: Vector2(
        (blueprint.playerSpawn.x + 0.5) * tileSize,
        (blueprint.playerSpawn.y + 1) * tileSize,
      ),
    );
    if (heroColor != null) player.bodyColor = heroColor!;
    player.onDeath = () => onDeath?.call();
    world.add(player);

    final link = coop;
    if (link != null) {
      remote = RemotePlayer(onDamage: link.sendDamage);
      world.add(remote!);
      link.attach(this);
    }

    if (!isGuest) _spawnEnemies();

    camera.viewport.add(
      HudButtonComponent(
        button:
            CircleComponent(
              radius: 38,
              paint: Paint()..color = const Color(0xAA8E2F2F),
            )..add(
              TextComponent(
                text: 'ATTACK',
                anchor: Anchor.center,
                position: Vector2.all(38),
                textRenderer: TextPaint(
                  style: const TextStyle(
                    color: Color(0xFFF2E6C9),
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        margin: const EdgeInsets.only(right: 56, bottom: 36),
        size: Vector2.all(76),
        onPressed: attack,
      ),
    );
    camera.viewport.add(
      HudButtonComponent(
        button:
            CircleComponent(
              radius: 30,
              paint: Paint()..color = const Color(0xAA3A5A8E),
            )..add(
              TextComponent(
                text: 'SKILL',
                anchor: Anchor.center,
                position: Vector2.all(30),
                textRenderer: TextPaint(
                  style: const TextStyle(
                    color: Color(0xFFF2E6C9),
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        margin: const EdgeInsets.only(right: 140, bottom: 40),
        size: Vector2.all(60),
        onPressed: useAbility,
      ),
    );
    camera.viewport.add(Hud(this));

    camera.viewfinder.anchor = Anchor.center;
    camera.viewfinder.zoom = 1.6;
    camera.follow(player);
    camera.setBounds(Rectangle.fromLTWH(0, 0, room.width, room.height));
  }

  void _buildRoomVisuals() {
    _roomRoot?.removeFromParent();
    final root = Component(priority: -10);
    _roomRoot = root;
    world.add(root);
    final light = Paint()..color = const Color(0xFF3A332B);
    final dark = Paint()..color = const Color(0xFF302A23);
    for (var x = 0; x < room.cols; x++) {
      for (var y = 0; y < room.rows; y++) {
        root.add(
          RectangleComponent(
            position: Vector2(x * tileSize, y * tileSize),
            size: Vector2.all(tileSize),
            paint: (x + y).isEven ? light : dark,
          ),
        );
      }
    }
    final doorPaint = Paint()..color = const Color(0xFF6B4A2B);
    final wallPaint = Paint()..color = const Color(0xFF5A5148);
    final wallEdge = Paint()..color = const Color(0xFF241F1A);
    final doorRects = room.doors.toList();
    for (final w in room.walls.where((w) => !doorRects.contains(w))) {
      root.add(
        RectangleComponent(
          position: Vector2(w.left, w.top),
          size: Vector2(w.width, w.height),
          paint: wallEdge,
        ),
      );
      root.add(
        RectangleComponent(
          position: Vector2(w.left + 1, w.top + 1),
          size: Vector2(w.width - 2, w.height - 2),
          paint: wallPaint,
        ),
      );
    }

    for (final d in doorRects) {
      root.add(_DoorTile(room: room, rect: d, paint: doorPaint));
    }
  }

  void _spawnEnemies() {
    final bp = blueprint;
    if (bp.purpose == RoomPurpose.boss && bp.bossSpawn != null) {
      final b = bp.bossSpawn!;
      world.add(
        Enemy(
          type: bossForRoom(bp.index),
          difficulty: bp.difficulty,
          start: Vector2((b.x + 0.5) * tileSize, (b.y + 0.5) * tileSize),
        ),
      );
    }
    final roll = SeededRandom.derived(seed, [bp.index, 4242]);
    var slot = 0;
    for (final s in bp.enemySpawns) {
      world.add(
        Enemy(
          type: CombatMath.pickType(bp.index, slot++, roll.nextInt(8)),
          difficulty: bp.difficulty,
          start: Vector2((s.x + 0.5) * tileSize, (s.y + 0.5) * tileSize),
        ),
      );
    }
    if (enemies.isEmpty) _clearRoom();
  }

  /// Player swing: damages every enemy in range.
  void attack() {
    player.attack(enemies, (e) => _damageEnemy(e as Enemy, player.attackPower));
  }

  /// Host: applies damage and kill rewards. Guest: asks the host to do it.
  void _damageEnemy(Enemy e, int dmg) {
    if (isGuest) {
      coop!.sendHit(e.netId, dmg);
      return;
    }
    e.hurt(dmg);
    if (e.isDead) _onEnemyKilled(e);
  }

  /// Host: a hit reported by the guest.
  void applyRemoteHit(int enemyId, int dmg) {
    for (final e in enemies) {
      if (e.netId == enemyId && !e.isDead) {
        _damageEnemy(e, dmg);
        return;
      }
    }
  }

  /// Guest: shared reward for a kill made on the host.
  void gainReward(int xp, int goldAmount) {
    kills++;
    xpEarned += xp;
    gold += goldAmount;
    _applyLevelUps();
  }

  /// Guest: switch to the host's room.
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

  /// Guest: follow the host's room phase (doors open when it is unlocked).
  void mirrorPhase(RoomPhase next) {
    if (next == RoomPhase.unlocked && phase != RoomPhase.unlocked) {
      room.unlockDoors();
    }
    phase = next;
  }

  AbilityData get ability => kAbilities[characterClass]!;
  int get abilityLevel => abilityRank(level);

  /// Casts the class ability (costs MP, has a cooldown). Returns true if cast.
  bool useAbility() {
    final a = ability;
    if (!player.spendMp(a.mpCost, rankedCooldown(a, level))) return false;
    final power = rankedPower(a, level);
    final dmg = (player.attackPower * power).round();
    void hit(Enemy e) => _damageEnemy(e, dmg);

    final foes = enemies.toList();
    double dist(Enemy e) => e.position.distanceTo(player.position);
    switch (a.kind) {
      case AbilityKind.whirlwind:
        for (final e in foes.where((e) => dist(e) <= a.range)) {
          hit(e);
        }
      case AbilityKind.healingAura:
        player.heal((player.maxHp * power).round());
      case AbilityKind.shieldWall:
        player.shield(power);
      case AbilityKind.multishot:
        final near = foes.where((e) => dist(e) <= a.range).toList()
          ..sort((x, y) => dist(x).compareTo(dist(y)));
        for (final e in near.take(2 + abilityRank(level))) {
          hit(e);
        }
      case AbilityKind.fireball:
        final near = foes.where((e) => dist(e) <= a.range).toList()
          ..sort((x, y) => dist(x).compareTo(dist(y)));
        if (near.isNotEmpty) {
          final centre = near.first.position.clone();
          for (final e in foes.where(
            (e) => e.position.distanceTo(centre) <= 60,
          )) {
            hit(e);
          }
        }
    }
    return true;
  }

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

  void _onEnemyKilled(Enemy enemy) {
    kills++;
    xpEarned += enemy.type.xp;
    final drop = LootTable.roll(
      SeededRandom.derived(seed, [roomIndex, kills, 9001]),
      boss: enemy.isBoss,
      room: roomIndex,
    );
    if (drop != null) world.add(Pickup(drop: drop, at: enemy.position.clone()));
    final gear = GearTable.roll(
      SeededRandom.derived(seed, [roomIndex, kills, 777]),
      boss: enemy.isBoss,
      room: roomIndex,
    );
    if (gear != null) {
      world.add(
        Pickup(
          drop: LootDrop(LootKind.item, gear),
          at: enemy.position.clone() + Vector2(14, 0),
        ),
      );
    }
    var goldShare = 0;
    if (drop != null && drop.kind == LootKind.gold) goldShare = drop.amount;
    coop?.sendReward(enemy.type.xp, goldShare);
    _applyLevelUps();
  }

  void _applyLevelUps() {
    final newLevel = Progression.levelForXp(xpEarned);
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
    switch (drop.kind) {
      case LootKind.potion:
        player.heal(drop.amount);
      case LootKind.gold:
        gold += drop.amount;
      case LootKind.item:
        inventory.add(drop.amount);
      case LootKind.blessing:
        player.heal(player.maxHp);
        player.attackPower += drop.amount;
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
    if (inSideRoom) {
      switch (bp.purpose) {
        case RoomPurpose.treasure:
          for (var i = 0; i < 3; i++) {
            world.add(
              Pickup(
                drop: LootDrop(LootKind.gold, 20 + bp.index * 2),
                at: _tileCentre(bp.featureSpot(skip: i * 7)),
              ),
            );
          }
          world.add(
            Pickup(
              drop: const LootDrop(LootKind.potion, 40),
              at: _tileCentre(bp.featureSpot(skip: 25)),
            ),
          );
        case RoomPurpose.shrine:
          world.add(
            Pickup(
              drop: const LootDrop(LootKind.blessing, 3),
              at: _tileCentre(bp.featureSpot()),
            ),
          );
        case RoomPurpose.challenge:
          if (!_challengeRewarded) {
            _challengeRewarded = true;
            for (var i = 0; i < 3; i++) {
              world.add(
                Pickup(
                  drop: LootDrop(LootKind.gold, 30 + bp.index * 3),
                  at: _tileCentre(bp.featureSpot(skip: i * 5)),
                ),
              );
            }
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
    _loadBlueprint(plan.rooms[roomIndex].optional!);
  }

  @override
  void update(double dt) {
    super.update(dt);
    coop?.update(dt);
    if (isGuest) return;
    if (player.isDead && remote?.visible != true) return;
    if (phase == RoomPhase.combat && enemies.isEmpty) {
      _clearRoom();
    }
    // Walking through an unlocked exit door leaves the room.
    if (phase == RoomPhase.unlocked &&
        heroes.any(
          (h) => !h.isDead && h.position.x > room.width - tileSize * 0.75,
        )) {
      _nextRoom();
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
    _loadBlueprint(plan.rooms[roomIndex].blueprint);
  }

  void _loadBlueprint(RoomBlueprint bp) {
    phase = RoomPhase.transition;
    for (final c in world.children.toList()) {
      if (c is Enemy || c is Projectile || c is Pickup || c is Trigger) {
        c.removeFromParent();
      }
    }
    blueprint = bp;
    room = TestRoom.fromBlueprint(blueprint, tileSize: tileSize);
    player.room = room;
    player.position.setValues(
      (blueprint.playerSpawn.x + 0.5) * tileSize,
      (blueprint.playerSpawn.y + 1) * tileSize,
    );
    _buildRoomVisuals();
    _featuresPlaced = false;
    _challengeRewarded = false;
    phase = RoomPhase.combat;
    remote?.visible = false;
    if (!isGuest) _spawnEnemies();
  }

  @override
  void onRemove() {
    coop?.close();
    super.onRemove();
  }

  void _clearRoom() {
    phase = RoomPhase.cleared;
    room.unlockDoors();
    phase = RoomPhase.unlocked;
    _placeFeatures();
  }
}

/// Door tile: drawn only while it is still locked (opaque).
class _DoorTile extends RectangleComponent {
  _DoorTile({required this.room, required Rect rect, required Paint paint})
    : _rect = rect,
      super(
        position: Vector2(rect.left, rect.top),
        size: Vector2(rect.width, rect.height),
        paint: paint,
      );

  final TestRoom room;
  final Rect _rect;

  @override
  void update(double dt) {
    super.update(dt);
    if (!room.walls.contains(_rect)) removeFromParent();
  }
}
