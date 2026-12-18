import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../art/game_art.dart';
import '../combat/enemy_types.dart';
import '../../ui/fonts.dart';
import '../components/player.dart';
import '../components/projectile.dart';

/// A co-op partner as seen on this client, moved by network updates. Damage
/// dealt to it is forwarded to the partner's own client.
class RemotePlayer extends PositionComponent implements Damageable {
  RemotePlayer({required this.slot, required this.onDamage})
    : super(size: Vector2.all(Player.radius * 2), anchor: Anchor.center);

  final int slot;

  /// Sends the hit to the partner (raw damage and effect).
  final void Function(int raw, HitEffect effect) onDamage;

  final Vector2 netPosition = Vector2.zero();
  Color color = const Color(0xFF2F6E8E);
  int hp = 100;
  int maxHp = 100;
  bool dead = false;

  /// Hero class name (`warrior`, `mage`...), picks the sprite.
  String heroClass = 'warrior';
  String name = '';

  /// Hidden while the partner is in another room.
  bool visible = false;

  /// The partner left the session.
  bool gone = false;
  double _invulnerable = 0;
  double _t = 0;
  bool _moving = false;
  bool _flip = false;
  TextPainter? _label;
  String _labelText = '';

  @override
  bool get isDead => dead || !visible || gone;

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
    String? heroClass,
    String? name,
  }) {
    final first = !visible;
    netPosition.setValues(x, y);
    if (first) position.setFrom(netPosition);
    this.hp = hp;
    this.maxHp = maxHp;
    this.color = Color(color);
    this.dead = dead;
    if (heroClass != null) this.heroClass = heroClass;
    if (name != null) this.name = name;
    visible = !gone;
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
    if (!visible || gone) return;
    final c = Offset(size.x / 2, size.y / 2);
    if (dead) {
      // A faint gravestone-grey marker where the partner fell.
      canvas.drawOval(
        Rect.fromCenter(center: c + const Offset(0, 6), width: 22, height: 9),
        Paint()..color = const Color(0x66000000),
      );
      _drawName(canvas, c, faded: true);
      return;
    }
    final base = GameArt.heroSprites[heroClass] ?? 'knight_m';
    final frames = GameArt.ready
        ? GameArt.character(base, moving: _moving)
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
    _drawName(canvas, c);
  }

  void _drawName(Canvas canvas, Offset c, {bool faded = false}) {
    if (name.isEmpty) return;
    final key = '$name|$faded';
    if (_label == null || _labelText != key) {
      _labelText = key;
      _label = TextPainter(
        text: TextSpan(
          text: name,
          style: TextStyle(
            fontFamily: UiFont.pixel,
            fontSize: 6,
            color: Color(faded ? 0x78E8DCC0 : 0xE6E8DCC0),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
    }
    final label = _label!;
    label.paint(canvas, Offset(c.dx - label.width / 2, -16));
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
