import 'dart:ui';

import 'package:flame/components.dart';

import '../art/game_art.dart';
import '../combat/enemy_types.dart';
import '../components/player.dart';
import '../components/projectile.dart';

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
  double _t = 0;
  bool _moving = false;
  bool _flip = false;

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
    _t += dt;
    if (_invulnerable > 0) _invulnerable -= dt;
    final before = position.clone();
    position.lerp(netPosition, (dt * 14).clamp(0, 1).toDouble());
    priority = position.y.round();
    _moving = (position - before).length2 > 0.0005;
    if (_moving && (position.x - before.x).abs() > 0.02) {
      _flip = position.x < before.x;
    }
  }

  @override
  void render(Canvas canvas) {
    if (!visible || dead) return;
    final c = Offset(size.x / 2, size.y / 2);
    final frames = GameArt.ready
        ? GameArt.character('knight_f', moving: _moving)
        : null;
    if (frames != null) {
      final feet = Offset(c.dx, c.dy + Player.radius + 2);
      GameArt.shadow(canvas, feet, Player.radius);
      GameArt.drawAnim(
        canvas,
        frames,
        _t,
        feet,
        GameArt.heroScale,
        flip: _flip,
        tint: color.withAlpha(90),
        fps: _moving ? 12 : 6,
      );
    } else {
      canvas.drawCircle(c, Player.radius, Paint()..color = color);
      canvas.drawCircle(
        c,
        Player.radius,
        Paint()
          ..color = const Color(0x8A000000)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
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

/// Guest-side stand-in for a host projectile (visual only).
class GhostProjectile extends PositionComponent {
  GhostProjectile(Vector2 at, this.kind, this.heading)
    : super(position: at, priority: 60000);

  final ShotKind kind;
  final double heading;

  @override
  void render(Canvas canvas) => drawShot(canvas, kind, heading, 0);
}
