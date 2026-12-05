import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';

/// Root Flame game. Phase 1: renders an empty stone floor to prove the
/// Flutter <-> Flame integration. World, player and camera arrive in Phase 2.
class ApeironGame extends FlameGame {
  ApeironGame() : super(world: World());

  static const tileSize = 32.0;

  @override
  Color backgroundColor() => const Color(0xFF0B0907);

  @override
  Future<void> onLoad() async {
    const cols = 20, rows = 12;
    final light = Paint()..color = const Color(0xFF3A332B);
    final dark = Paint()..color = const Color(0xFF302A23);
    for (var x = 0; x < cols; x++) {
      for (var y = 0; y < rows; y++) {
        world.add(
          RectangleComponent(
            position: Vector2(x * tileSize, y * tileSize),
            size: Vector2.all(tileSize - 1),
            paint: (x + y).isEven ? light : dark,
          ),
        );
      }
    }
    camera.viewfinder
      ..anchor = Anchor.center
      ..position = Vector2(cols * tileSize / 2, rows * tileSize / 2);
  }
}
