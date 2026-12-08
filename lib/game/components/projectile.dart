import 'dart:ui';

import 'package:flame/components.dart';

import '../combat/enemy_types.dart';
import '../world/test_room.dart';
import 'player.dart';

/// Enemy projectile: flies straight, vanishes on walls, hurts the player.
class Projectile extends PositionComponent {
  Projectile({
    required Vector2 start,
    required this.velocity,
    required this.damage,
    required this.effect,
    required this.room,
    required this.player,
  }) : super(
         position: start,
         size: Vector2.all(radius * 2),
         anchor: Anchor.center,
       );

  static const radius = 4.0;

  final Vector2 velocity;
  final int damage;
  final HitEffect effect;
  final TestRoom room;
  final Player player;
  double _life = 3;

  @override
  void update(double dt) {
    super.update(dt);
    _life -= dt;
    position.addScaled(velocity, dt);
    if (_life <= 0 || room.hitsWall(Offset(position.x, position.y), radius)) {
      removeFromParent();
      return;
    }
    if (!player.isDead &&
        position.distanceTo(player.position) <= radius + Player.radius) {
      if (player.takeDamage(damage, effect: effect)) removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    canvas.drawCircle(c, radius, Paint()..color = const Color(0xFFE0A040));
  }
}
