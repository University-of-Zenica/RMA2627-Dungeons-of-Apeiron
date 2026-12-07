import 'dart:ui';

import 'package:flame/components.dart';

import '../world/test_room.dart';

/// Hero placeholder: a coloured disc moved by the joystick, blocked by walls.
class Player extends PositionComponent {
  Player({required this.room, required this.joystick, required Vector2 start})
    : super(
        position: start,
        size: Vector2.all(radius * 2),
        anchor: Anchor.center,
      );

  static const radius = 11.0;
  static const speed = 110.0;

  final TestRoom room;
  final JoystickComponent joystick;

  @override
  void update(double dt) {
    super.update(dt);
    if (joystick.direction == JoystickDirection.idle) return;
    final d = joystick.relativeDelta * speed * dt;
    final p = room.move(
      Offset(position.x, position.y),
      Offset(d.x, d.y),
      radius,
    );
    position.setValues(p.dx, p.dy);
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    canvas.drawCircle(c, radius, Paint()..color = const Color(0xFF8E2F2F));
    canvas.drawCircle(
      c,
      radius,
      Paint()
        ..color = const Color(0x8A000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }
}
