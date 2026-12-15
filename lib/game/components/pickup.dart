import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';

import '../apeiron_game.dart';
import '../art/game_art.dart';
import '../combat/progression.dart';

/// Loot lying on the floor; collected by walking over it.
class Pickup extends PositionComponent with HasGameReference<ApeironGame> {
  Pickup({required this.drop, required Vector2 at})
    : super(
        position: at,
        size: Vector2.all(14),
        anchor: Anchor.center,
        priority: -300,
      );

  final LootDrop drop;
  double _t = 0;

  @override
  void update(double dt) {
    _t += dt;
    _check();
    super.update(dt);
  }

  void _check() {
    if (game.player.isDead) return;
    if (game.player.position.distanceTo(position) <= 18) {
      if (game.collect(drop)) removeFromParent();
    }
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(size.x / 2, size.y / 2);
    if (GameArt.ready) {
      final bob = Offset(0, math.sin(_t * 4) * 1.5);
      final name = switch (drop.kind) {
        LootKind.heart => 'ui_heart_full',
        LootKind.blessing => 'flask_big_blue',
        LootKind.item => drop.item!.icon,
        LootKind.gold => 'coin_anim',
      };
      final frames = GameArt.frames(name);
      if (frames != null) {
        GameArt.shadow(canvas, c + const Offset(0, 8), 5);
        GameArt.drawAnim(
          canvas,
          frames,
          _t,
          c + bob + const Offset(0, 9),
          name == 'coin_anim' ? 2 : 1.6,
          fps: 6,
          recolor: drop.item?.recolor,
        );
        return;
      }
    }
    final potion = drop.kind == LootKind.heart;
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
    : super(
        position: at,
        size: Vector2.all(26),
        anchor: Anchor.center,
        priority: -300,
      );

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

/// The wandering merchant. Opens the shop whenever the hero walks up, and
/// again after stepping away.
class Merchant extends PositionComponent with HasGameReference<ApeironGame> {
  Merchant({required Vector2 at, required this.onTouch})
    : super(position: at, size: Vector2.all(24), anchor: Anchor.center) {
    priority = at.y.round();
  }

  final void Function() onTouch;
  double _t = 0;
  bool _armed = true;
  static final _glow = Paint()..color = const Color(0x40E0B050);

  @override
  void update(double dt) {
    _t += dt;
    final d = game.player.position.distanceTo(position);
    if (d > 70) _armed = true;
    if (_armed && d <= 38 && !game.player.isDead) {
      _armed = false;
      onTouch();
    }
  }

  @override
  void render(Canvas canvas) {
    const feet = Offset(12, 24);
    canvas.drawOval(
      Rect.fromCenter(
        center: feet,
        width: 62 + math.sin(_t * 3) * 6,
        height: 26,
      ),
      _glow,
    );
    final frames = GameArt.ready
        ? GameArt.character('doc', moving: false)
        : null;
    if (frames == null) {
      canvas.drawCircle(const Offset(12, 12), 12, _glow);
      return;
    }
    GameArt.shadow(canvas, feet, 11);
    GameArt.drawAnim(
      canvas,
      frames,
      _t,
      feet,
      1.7,
      fps: 6,
      flip: game.player.x < position.x,
    );
    final coin = GameArt.frames('coin_anim');
    if (coin != null) {
      final bob = math.sin(_t * 3) * 3;
      GameArt.drawAnim(canvas, coin, _t, Offset(12, -24 + bob), 2, fps: 6);
    }
  }
}
