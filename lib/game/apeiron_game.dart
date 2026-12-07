import 'package:flame/components.dart';
import 'package:flame/experimental.dart' show Rectangle;
import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'components/player.dart';
import 'generation/dungeon_generator.dart';
import 'generation/room_blueprint.dart';
import 'world/test_room.dart';

/// Root Flame game (Phase 3): the first generated room, a joystick-driven player
/// and a camera that follows the player, clamped to the room.
class ApeironGame extends FlameGame {
  ApeironGame({this.seed = 1}) : super(world: World());

  final int seed;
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
    final wallPaint = Paint()..color = const Color(0xFF5A5148);
    final wallEdge = Paint()..color = const Color(0xFF241F1A);
    for (final w in room.walls) {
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
      start: Vector2(
        (blueprint.playerSpawn.x + 0.5) * tileSize,
        (blueprint.playerSpawn.y + 1) * tileSize,
      ),
    );
    world.add(player);

    camera.viewfinder.anchor = Anchor.center;
    camera.viewfinder.zoom = 1.6;
    camera.follow(player);
    camera.setBounds(Rectangle.fromLTWH(0, 0, room.width, room.height));
  }
}
