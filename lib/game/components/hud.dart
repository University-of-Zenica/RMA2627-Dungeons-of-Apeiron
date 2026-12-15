import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../apeiron_game.dart';
import '../generation/dungeon_generator.dart';
import 'enemy.dart';

/// Screen-space HUD: hero bars, boss bar, room title, banners and arrows
/// pointing at the last enemies or the exit.
class Hud extends PositionComponent {
  Hud(this.game) : super(priority: 100);

  final ApeironGame game;
  static final _paint = Paint();
  final _texts = <String, TextPainter>{};
  double _t = 0;
  double _shownHp = 1;
  double _titleAge = 0;
  Object? _titleRoom;

  @override
  void update(double dt) {
    _t += dt;
    _titleAge += dt;
    if (!identical(_titleRoom, game.blueprint)) {
      _titleRoom = game.blueprint;
      _titleAge = 0;
    }
    // The bar lags behind the real value so that hits are visible.
    final hp = game.player.hp / game.player.maxHp;
    _shownHp += (hp - _shownHp) * math.min(1, dt * 5);
  }

  @override
  void render(Canvas canvas) {
    if (game.inScene) return _scene(canvas, game.size);
    final p = game.player;
    const x = 112.0, y = 14.0, w = 180.0;
    final hp = p.hp / p.maxHp;
    _bar(canvas, x, y, w, 15, hp, 0xFFB83232, ghost: _shownHp);
    _bar(canvas, x, y + 18, w * 0.8, 8, p.mp / p.maxMp, 0xFF3A6AB8);
    _text(canvas, '${p.hp} / ${p.maxHp}', x + 6, y, 11);
    _text(
      canvas,
      'Lv ${game.level}    ${game.gold} gold    ${game.aperon} Aperon    '
      '${game.inShop
          ? 'Merchant'
          : game.inSideRoom
          ? 'Side room'
          : 'Room ${game.roomIndex + 1}'}',
      x + 2,
      y + 29,
      12,
    );

    final size = game.size;
    final bosses = game.enemies.where((e) => e.isBoss && !e.isDead);
    if (bosses.isNotEmpty) _bossBar(canvas, bosses.first, size.x);

    if (p.isDead) {
      _centred(canvas, 'You have fallen', size.y * 0.3, 24);
    } else if (game.phase == RoomPhase.unlocked) {
      _centred(canvas, 'The way is open', 46, 16, color: 0xFFFFE08A);
      if (game.canLeaveSafely) {
        _centred(
          canvas,
          'Progress saved - you may leave safely',
          68,
          12,
          color: 0xFF9AD88A,
        );
      }
    }
    if (_titleAge < 2.6) _title(canvas, size);
    _arrows(canvas, size);
  }

  void _title(Canvas canvas, Vector2 size) {
    final alpha =
        (math.min(1, math.min(_titleAge * 3, (2.6 - _titleAge) * 2)) * 255)
            .round()
            .clamp(0, 255);
    final bp = game.blueprint;
    canvas.saveLayer(null, Paint()..color = Color.fromARGB(alpha, 0, 0, 0));
    _centred(canvas, bp.name, size.y * 0.2, 26, color: 0xFFE8D5A0);
    _centred(canvas, DungeonGenerator.bundleName(bp), size.y * 0.2 + 32, 13);
    canvas.restore();
  }

  /// Boss intro: black bars, the name, and for superbosses a slow build-up.
  void _scene(Canvas canvas, Vector2 size) {
    final f = game.sceneProgress, grand = game.isSuperScene;
    final slide = math.min(1.0, math.min(f / 0.12, (1 - f) / 0.1)).clamp(0, 1);
    final bar = size.y * (grand ? 0.17 : 0.13) * slide;
    _paint.color = const Color(0xFF000000);
    canvas.drawRect(Rect.fromLTWH(0, 0, size.x, bar), _paint);
    canvas.drawRect(Rect.fromLTWH(0, size.y - bar, size.x, bar), _paint);
    if (grand && game.reveal < 1) {
      // The room goes dark until the superboss steps out.
      _paint.color = Color.fromARGB(
        (150 * slide * (1 - game.reveal)).round(),
        0,
        0,
        0,
      );
      canvas.drawRect(Rect.fromLTWH(0, 0, size.x, size.y), _paint);
    }
    final bosses = game.enemies.where((e) => e.isBoss);
    if (bosses.isEmpty || game.reveal <= 0) return;
    final type = bosses.first.type;
    final shown = (game.reveal * type.name.length * 1.3).ceil().clamp(
      1,
      type.name.length,
    );
    final y = size.y - bar - (grand ? 92 : 70);
    _centred(
      canvas,
      type.name.substring(0, shown).toUpperCase(),
      y,
      grand ? 40 : 28,
      color: grand ? 0xFFFFC870 : 0xFFE8D5A0,
    );
    if (game.reveal >= 1) {
      _centred(canvas, type.title, y + (grand ? 50 : 36), grand ? 16 : 13);
    }
  }

  void _bossBar(Canvas canvas, Enemy boss, double width) {
    final w = math.min(300.0, width * 0.33), x = width / 2 - w / 2;
    _bar(canvas, x, 20, w, 12, boss.hp / boss.maxHp, 0xFFC0402A);
    _centred(canvas, boss.type.name, 2, 13, color: 0xFFE8D5A0);
  }

  /// Arrows at the screen edge: red to the last enemies, gold to the exit.
  void _arrows(Canvas canvas, Vector2 size) {
    void arrow(Vector2 world, int color) {
      final s = game.camera.localToGlobal(world);
      const m = 26.0;
      if (s.x > 0 && s.y > 0 && s.x < size.x && s.y < size.y) return;
      final c = size / 2, d = s - c;
      final k = math.min(
        (size.x / 2 - m) / math.max(1, d.x.abs()),
        (size.y / 2 - m) / math.max(1, d.y.abs()),
      );
      final at = c + d * k;
      canvas.save();
      canvas.translate(at.x, at.y);
      canvas.rotate(math.atan2(d.y, d.x));
      final r = 9 + math.sin(_t * 6) * 1.5;
      _paint.color = Color(color);
      canvas.drawPath(
        Path()
          ..moveTo(r + 3, 0)
          ..lineTo(-r * .7, -r)
          ..lineTo(-r * .2, 0)
          ..lineTo(-r * .7, r)
          ..close(),
        _paint,
      );
      canvas.restore();
    }

    if (game.phase == RoomPhase.unlocked) {
      final e = game.room.exit.center;
      arrow(Vector2(e.dx, e.dy), 0xFFFFD870);
    } else if (game.enemies.length <= 4) {
      for (final e in game.enemies) {
        arrow(e.position, 0xDDE04030);
      }
    }
  }

  void _bar(
    Canvas canvas,
    double x,
    double y,
    double w,
    double h,
    double f,
    int color, {
    double ghost = 0,
  }) {
    _paint.color = const Color(0xFFB89B5E);
    canvas.drawRect(Rect.fromLTWH(x - 2, y - 2, w + 4, h + 4), _paint);
    _paint.color = const Color(0xFF15100D);
    canvas.drawRect(Rect.fromLTWH(x - 1, y - 1, w + 2, h + 2), _paint);
    if (ghost > f) {
      _paint.color = const Color(0xFFE8C060);
      canvas.drawRect(Rect.fromLTWH(x, y, w * ghost.clamp(0, 1), h), _paint);
    }
    final fill = w * f.clamp(0, 1);
    _paint.color = Color(color);
    canvas.drawRect(Rect.fromLTWH(x, y, fill, h), _paint);
    _paint.color = const Color(0x40FFFFFF);
    canvas.drawRect(Rect.fromLTWH(x, y, fill, h * 0.35), _paint);
  }

  void _centred(
    Canvas canvas,
    String s,
    double y,
    double fs, {
    int color = 0xFFF2E6C9,
  }) {
    final tp = _layout(s, fs, color);
    tp.paint(canvas, Offset(game.size.x / 2 - tp.width / 2, y));
  }

  void _text(Canvas canvas, String s, double x, double y, double fs) =>
      _layout(s, fs, 0xFFF2E6C9).paint(canvas, Offset(x, y));

  /// Text layout is expensive, so finished layouts are reused.
  TextPainter _layout(String s, double fs, int color) {
    if (_texts.length > 60) _texts.clear();
    return _texts['$s|$fs|$color'] ??= TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: Color(color),
          fontSize: fs,
          fontWeight: FontWeight.bold,
          shadows: const [
            Shadow(
              offset: Offset(1, 1),
              blurRadius: 2,
              color: Color(0xFF000000),
            ),
          ],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }
}
