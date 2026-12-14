import 'dart:ui';

import 'package:flame/components.dart';

import '../combat/enemy_types.dart';
import '../components/player.dart';

/// The co-op partner as seen on this client: a disc moved by network
/// updates. Damage dealt to it is forwarded to the partner's own client.
class RemotePlayer extends PositionComponent implements Damageable {
  RemotePlayer({required this.onDamage})
    : super(size: Vector2.all(Player.radius * 2), anchor: Anchor.center);

  /// Sends the hit to the partner (raw damage and effect).
  final void Function(int raw, HitEffect effect) onDamage;

  final Vector2 netPosition = Vector2.zero();
  Color color = const Color(0xFF2F6E8E);
  int hp = 100;
  int maxHp = 100;
  bool dead = false;

  /// Hidden while the partner is in another room.
  bool visible = false;
  double _invulnerable = 0;

  @override
  bool get isDead => dead || !visible;

  @override
  bool takeDamage(int raw, {HitEffect effect = HitEffect.none}) {
    if (isDead || _invulnerable > 0) return false;
    _invulnerable = Player.invulnerableTime;
    onDamage(raw, effect);
    return true;
  }

  /// Applies a position/state update from the partner.
  void apply({
    required double x,
    required double y,
    required int hp,
    required int maxHp,
    required int color,
    required bool dead,
  }) {
    final first = !visible;
    netPosition.setValues(x, y);
    if (first) position.setFrom(netPosition);
    this.hp = hp;
    this.maxHp = maxHp;
    this.color = Color(color);
    this.dead = dead;
    visible = true;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_invulnerable > 0) _invulnerable -= dt;
    position.lerp(netPosition, (dt * 14).clamp(0, 1).toDouble());
  }

  @override
  void render(Canvas canvas) {
    if (!visible || dead) return;
    final c = Offset(size.x / 2, size.y / 2);
    canvas.drawCircle(c, Player.radius, Paint()..color = color);
    canvas.drawCircle(
      c,
      Player.radius,
      Paint()
        ..color = const Color(0x8A000000)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final w = Player.radius * 2;
    canvas.drawRect(
      Rect.fromLTWH(0, -7, w, 3),
      Paint()..color = const Color(0xAA000000),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, -7, w * (hp / maxHp).clamp(0, 1), 3),
      Paint()..color = const Color(0xFF4FA05A),
    );
  }
}

/// Guest-side stand-in for a host projectile (position only).
class GhostProjectile extends PositionComponent {
  GhostProjectile(Vector2 at)
    : super(position: at, size: Vector2.all(8), anchor: Anchor.center);

  @override
  void render(Canvas canvas) {
    canvas.drawCircle(
      const Offset(4, 4),
      4,
      Paint()..color = const Color(0xFFE0A040),
    );
  }
}
