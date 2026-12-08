import 'package:flame/components.dart';
import 'package:flame/experimental.dart' show Rectangle;
import 'package:flame/game.dart';
import 'package:flame/input.dart';
import 'package:flutter/material.dart';

import 'combat/enemy_types.dart';
import 'components/enemy.dart';
import 'components/hud.dart';
import 'components/player.dart';
import 'generation/dungeon_generator.dart';
import 'generation/room_blueprint.dart';
import 'generation/seeded_random.dart';
import 'world/test_room.dart';

/// Room flow: Combat -> Cleared -> Unlocked (Transition/Next arrive in Phase 5).
enum RoomPhase { combat, cleared, unlocked }

/// Root Flame game (Phase 4): the first generated room with enemies, a
/// joystick-driven player with an attack button, HUD and door unlocking.
class ApeironGame extends FlameGame {
  ApeironGame({
    this.seed = 1,
    this.maxHp = 100,
    this.attackPower = 10,
    this.defense = 5,
    this.speed = 110,
    this.attackRange = 52,
    this.onDeath,
  }) : super(world: World());

  final int seed;
  final int maxHp;
  final int attackPower;
  final int defense;
  final double speed;
  final double attackRange;
  final void Function()? onDeath;

  RoomPhase phase = RoomPhase.combat;
  int kills = 0;
  int xpEarned = 0;

  /// Enemies act only while the room is in combat.
  bool get roomActive => phase == RoomPhase.combat;
  Iterable<Enemy> get enemies => world.children.whereType<Enemy>();
  late final RoomBlueprint blueprint;

  static const tileSize = 32.0;

  late final TestRoom room;
  late final JoystickComponent joystick;
  late final Player player;

  @override
  Color backgroundColor() => const Color(0xFF0B0907);

  @override
  Future<void> onLoad() async {
    blueprint = const DungeonGenerator().generate(seed).rooms.first.blueprint;
    room = TestRoom.fromBlueprint(blueprint, tileSize: tileSize);

    final light = Paint()..color = const Color(0xFF3A332B);
    final dark = Paint()..color = const Color(0xFF302A23);
    for (var x = 0; x < room.cols; x++) {
      for (var y = 0; y < room.rows; y++) {
        world.add(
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
      world.add(
        RectangleComponent(
          position: Vector2(w.left, w.top),
          size: Vector2(w.width, w.height),
          paint: wallEdge,
        ),
      );
      world.add(
        RectangleComponent(
          position: Vector2(w.left + 1, w.top + 1),
          size: Vector2(w.width - 2, w.height - 2),
          paint: wallPaint,
        ),
      );
    }

    for (final d in doorRects) {
      world.add(_DoorTile(room: room, rect: d, paint: doorPaint));
    }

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
      attackPower: attackPower,
      defense: defense,
      speed: speed,
      attackRange: attackRange,
      start: Vector2(
        (blueprint.playerSpawn.x + 0.5) * tileSize,
        (blueprint.playerSpawn.y + 1) * tileSize,
      ),
    );
    player.onDeath = () => onDeath?.call();
    world.add(player);

    final roll = SeededRandom.derived(seed, [blueprint.index, 4242]);
    var slot = 0;
    for (final s in blueprint.enemySpawns) {
      world.add(
        Enemy(
          type: CombatMath.pickType(blueprint.index, slot++, roll.nextInt(8)),
          difficulty: blueprint.difficulty,
          start: Vector2((s.x + 0.5) * tileSize, (s.y + 0.5) * tileSize),
        ),
      );
    }
    if (blueprint.enemySpawns.isEmpty) _clearRoom();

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
    camera.viewport.add(Hud(this));

    camera.viewfinder.anchor = Anchor.center;
    camera.viewfinder.zoom = 1.6;
    camera.follow(player);
    camera.setBounds(Rectangle.fromLTWH(0, 0, room.width, room.height));
  }

  /// Player swing: damages every enemy in range.
  void attack() {
    player.attack(enemies, (e) {
      final enemy = e as Enemy;
      enemy.hurt(player.attackPower);
      if (enemy.isDead) {
        kills++;
        xpEarned += enemy.type.xp;
      }
    });
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (phase == RoomPhase.combat && !player.isDead && enemies.isEmpty) {
      _clearRoom();
    }
  }

  void _clearRoom() {
    phase = RoomPhase.cleared;
    room.unlockDoors();
    phase = RoomPhase.unlocked;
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
