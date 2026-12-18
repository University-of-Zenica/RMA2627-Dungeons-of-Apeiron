import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/painting.dart';

import '../../ui/icons.dart';
import '../../ui/paint.dart';
import '../../ui/fonts.dart';
import '../apeiron_game.dart';
import '../generation/dungeon_generator.dart';
import 'enemy.dart';
import 'hud_art.dart';
import '../../ui/pixel.dart';
import '../../ui/grad.dart';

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
    _heroPanel(canvas);

    final size = game.size;
    final bosses = game.enemies.where((e) => e.isBoss && !e.isDead);
    if (bosses.isNotEmpty) _bossBar(canvas, bosses.first, size.x);

    final art = game.hudArt;
    if (game.player.isDead) {
      _centred(canvas, 'You have fallen', size.y * 0.3, 26, color: 0xFFFF9A7A);
    } else if (game.phase == RoomPhase.unlocked) {
      const w = 210.0, h = 28.0;
      art.draw(
        canvas,
        'msg:open',
        const Size(w, h),
        Offset(size.x / 2 - w / 2, 10),
        (c, s) => HudArt.drawPlaque(
          c,
          s,
          art.skin,
          'The way is open',
          const Color(0xFF4A2E14),
        ),
        opacity: .5 + .5 * math.sin(_t * 3).abs(),
        text: true,
      );
      if (game.canLeaveSafely) {
        _centred(
          canvas,
          'Progress saved - you may leave safely',
          42,
          12,
          color: 0xFF9AD88A,
        );
      }
    }
    if (_titleAge < 2.6) _title(canvas, size);
    _arrows(canvas, size);
  }

  /// A framed bar on the pixel grid, baked once per pixel of fill.
  void _bar(Canvas canvas, Rect r, double f, Color fill, {double ghost = 0}) {
    final steps = (r.width / kUiPixel).round();
    final fi = (f.clamp(0, 1) * steps).round();
    final gi = (ghost.clamp(0, 1) * steps).round();
    game.hudArt.draw(
      canvas,
      'bar:${r.width}x${r.height}:${fill.toARGB32()}:$fi:$gi',
      r.size,
      r.topLeft,
      (c, size) => UiPaint.bar(
        c,
        Offset.zero & size,
        game.hudArt.skin,
        fi / steps,
        fill,
        ghost: gi / steps,
      ),
    );
  }

  /// Class medallion, health and mana, then gold, Aperon and the room.
  void _heroPanel(Canvas canvas) {
    final art = game.hudArt;
    final s = art.skin;
    final p = game.player;
    const mx = 8.0, my = 6.0, md = 56.0;
    const bx = mx + md + 2, bw = 176.0;
    // Plank behind the bars.
    art.draw(
      canvas,
      'barplate',
      const Size(bw + 22, 40),
      const Offset(bx - 12, my + 6),
      (c, size) => UiPaint.button(
        c,
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(8)),
        s,
        seed: 4,
      ),
    );
    _bar(
      canvas,
      const Rect.fromLTWH(bx + 4, my + 14, bw - 8, 13),
      p.hp / p.maxHp,
      const Color(0xFFC0302A),
      ghost: _shownHp,
    );
    _bar(
      canvas,
      const Rect.fromLTWH(bx + 4, my + 33, (bw - 8) * .8, 6),
      p.mp / p.maxMp,
      const Color(0xFF3A7FE0),
    );
    _text(canvas, '${p.hp} / ${p.maxHp}', bx + 10, my + 13.5, 10.5);
    // Medallion with the class emblem, and the level on a gem.
    art.draw(
      canvas,
      'medal:${game.characterClass.name}',
      const Size(md, md),
      const Offset(mx, my),
      (c, size) {
        final o = Offset(size.width / 2, size.height / 2);
        UiPaint.roundButton(c, o, size.width / 2 - 1, s);
        c.drawCircle(
          o,
          size.width * .34,
          Paint()..color = const Color(0x66000000),
        );
        UiIcons.paint(c, switch (game.characterClass.name) {
          'healer' => UiIcon.holyCross,
          'mage' => UiIcon.staff,
          'archer' => UiIcon.bow,
          'tank' => UiIcon.towerShield,
          _ => UiIcon.sword,
        }, Rect.fromCircle(center: o, radius: size.width * .3));
      },
    );
    art.draw(
      canvas,
      'lvlbadge',
      const Size(24, 24),
      const Offset(mx + md - 20, my + md - 20),
      (c, size) {
        final o = Offset(size.width / 2, size.height / 2);
        c.drawCircle(o, 12, Paint()..color = const Color(0xFF1C120A));
        c.drawCircle(
          o,
          11,
          Paint()
            ..shader = uiRadial(o - const Offset(3, 3), 14, [
              s.trimLight,
              s.trim,
              s.trimDark,
            ]),
        );
      },
    );
    final lv = _layout('${game.level}', 11, 0xFF3A2410, shadow: false);
    lv.paint(
      canvas,
      Offset(mx + md - 8 - lv.width / 2, my + md - 8 - lv.height / 2),
    );

    // Currency and room line, its plate as wide as what it shows.
    const ry = my + md + 4;
    final stats = [
      (UiIcon.coin, '${game.gold}'),
      (UiIcon.aperon, '${game.aperon}'),
      (
        UiIcon.door,
        game.inShop
            ? 'Merchant'
            : game.inSideRoom
            ? 'Side room'
            : 'Room ${game.roomIndex + 1}',
      ),
    ];
    var width = 10.0;
    for (final (_, v) in stats) {
      width += 11 + _layout(v, 11.5, 0xFFF6E8C8).width + 14;
    }
    // Whole steps of 16 so the plate is not re-baked on every digit.
    final plate = math.max(bw + 22, (width / 16).ceil() * 16.0);
    art.draw(
      canvas,
      'statrow:$plate',
      Size(plate, 22),
      const Offset(mx, ry),
      (c, size) => UiPaint.inset(
        c,
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(11)),
        s,
      ),
      opacity: .9,
    );
    var x = mx + 14;
    for (final (icon, value) in stats) {
      art.icon(canvas, icon, Offset(x, ry + 11), 17);
      final t = _layout(value, 11.5, 0xFFF6E8C8);
      t.paint(canvas, Offset(x + 11, ry + 11 - t.height / 2));
      x += 11 + t.width + 14;
    }
  }

  /// Bottom of the hero panel; banners start below it.
  static const panelBottom = 6.0 + 56 + 4 + 22;

  void _title(Canvas canvas, Vector2 size) {
    final opacity = math.min(
      1.0,
      math.min(_titleAge * 3, (2.6 - _titleAge) * 2),
    );
    final bp = game.blueprint;
    final art = game.hudArt;
    final w = math.min(
      size.x * .6,
      math.max(280.0, HudArt.textWidth(bp.name.toUpperCase(), 21) + 150),
    );
    const h = 76.0;
    art.draw(
      canvas,
      'title:${bp.name}',
      Size(w, h),
      Offset(size.x / 2 - w / 2, math.max(size.y * 0.17, panelBottom + 10)),
      (c, s) => HudArt.drawBanner(
        c,
        s,
        art.skin,
        bp.name,
        DungeonGenerator.bundleName(bp),
      ),
      opacity: opacity,
      text: true,
    );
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
    final art = game.hudArt;
    final w = math.min(320.0, width * 0.34), x = width / 2 - w / 2;
    _bar(
      canvas,
      Rect.fromLTWH(x, 24, w, 12),
      boss.hp / boss.maxHp,
      const Color(0xFFB8261E),
    );
    art.icon(canvas, UiIcon.skull, Offset(x - 14, 30), 26);
    art.icon(canvas, UiIcon.skull, Offset(x + w + 14, 30), 26);
    _centred(canvas, boss.type.name, 4, 14, color: 0xFFFFD36B);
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
  TextPainter _layout(String s, double fs, int color, {bool shadow = true}) {
    if (_texts.length > 60) _texts.clear();
    return _texts['$s|$fs|$color|$shadow'] ??= TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          fontFamily: UiFont.pixel,
          color: Color(color),
          fontSize: fs,
          fontWeight: FontWeight.w700,
          fontVariations: UiFont.pixelWeight(FontWeight.w700),
          shadows: shadow
              ? const [Shadow(offset: Offset(1, 1), color: Color(0xFF000000))]
              : null,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
  }
}
