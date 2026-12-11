import 'dart:ui';

import 'package:flame/components.dart';

import '../apeiron_game.dart';
import '../combat/progression.dart';

/// Loot lying on the floor; collected by walking over it.
class Pickup extends PositionComponent with HasGameReference<ApeironGame> {
  Pickup({required this.drop, required Vector2 at})
    : super(position: at, size: Vector2.all(14), anchor: Anchor.center);

  final LootDrop drop;

  @override
  void update(double dt) {
    super.update(dt);
    if (game.player.isDead) return;
    if (game.player.position.distanceTo(position) <= 18) {
      game.collect(drop);
      removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    final potion = drop.kind == LootKind.potion;
    final blessing = drop.kind == LootKind.blessing;
    if (drop.kind == LootKind.item) {
      canvas.drawRect(
        Rect.fromCenter(center: c, width: 12, height: 12),
        Paint()..color = const Color(0xFF5AB0C0),
      );
      canvas.drawRect(
        Rect.fromCenter(center: c, width: 12, height: 12),
        Paint()
          ..color = const Color(0xAA000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
      return;
    }
    canvas.drawCircle(
      c,
      blessing ? 9 : (potion ? 6 : 5),
      Paint()
        ..color = blessing
            ? const Color(0xFF7A5AC0)
            : (potion ? const Color(0xFFB03060) : const Color(0xFFE0B040)),
    );
    canvas.drawCircle(
      c,
      blessing ? 9 : (potion ? 6 : 5),
      Paint()
        ..color = const Color(0xAA000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }
}

/// A walk-into marker (side-room portal, merchant). Fires once, then vanishes.
class Trigger extends PositionComponent with HasGameReference<ApeironGame> {
  Trigger({required Vector2 at, required this.color, required this.onTouch})
    : super(position: at, size: Vector2.all(26), anchor: Anchor.center);

  final Color color;
  final void Function() onTouch;
  double _t = 0;

  @override
  void update(double dt) {
    super.update(dt);
    _t += dt;
    if (game.player.isDead) return;
    if (game.player.position.distanceTo(position) <= 20) {
      removeFromParent();
      onTouch();
    }
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    final pulse = 10 + 3 * (1 + (_t * 4).remainder(6.28).clamp(0, 6.28) / 6.28);
    canvas.drawCircle(c, pulse + 3, Paint()..color = color.withAlpha(60));
    canvas.drawCircle(c, pulse, Paint()..color = color.withAlpha(200));
    canvas.drawCircle(
      c,
      pulse,
      Paint()
        ..color = const Color(0xAA000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }
}
