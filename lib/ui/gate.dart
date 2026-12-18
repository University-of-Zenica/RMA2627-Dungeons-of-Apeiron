import 'dart:math' as math;
import 'dart:ui';

import '../game/generation/seeded_random.dart';
import 'grad.dart';
import 'paint.dart';
import 'skin.dart';

/// The dungeon gate on the main menu: a stone arch with an iron-bound door,
/// steps, and two torches in wall sconces lighting the stones.
abstract final class UiGate {
  static const _black = Color(0xFF000000);
  static const _ironHi = Color(0xFF8A8E92);
  static const _iron = Color(0xFF4A4D51);
  static const _ironLo = Color(0xFF1C1D1F);

  static Paint _fill(Color c) => Paint()..color = c;
  static Color _a(Color c, double o) => c.withValues(alpha: o);

  /// [lit] when pressed: the light behind the grille flares.
  static void paint(Canvas c, Rect r, UiSkin s, {bool lit = false}) {
    c.save();
    c.clipRect(r);
    final rnd = SeededRandom(4242);
    final k = r.height / 200;
    final wall = s.isLight
        ? UiSkinShade.darker(s, .35)
        : UiSkinShade.darker(kStoneSkin, .3);
    UiPaint.surface(c, r, wall, seed: 31, plank: 26 * k, vignette: false);

    final cx = r.center.dx;
    final floorY = r.bottom - 22 * k;
    final doorW = math.min(r.width * .32, r.height * .56);
    final doorH = r.height * .7;
    final springY = floorY - doorH + doorW / 2;
    final t = doorW * .2;

    _torchLight(c, r, s, cx, springY, doorW, t, k, under: true);
    _arch(c, s, rnd, cx, springY, floorY, doorW, t, k);
    _door(c, s, rnd, cx, springY, floorY, doorW, k, lit);
    _steps(c, s, cx, floorY, doorW, r, k);
    _torchLight(c, r, s, cx, springY, doorW, t, k, under: false);

    // Darkness pressing in from the edges and the ceiling.
    c.drawRect(
      r,
      Paint()
        ..shader = uiLinear(
          r.topCenter,
          r.bottomCenter,
          [_a(_black, .55), _a(_black, 0), _a(_black, 0), _a(_black, .45)],
          [0, .35, .8, 1],
        ),
    );
    c.drawRect(
      r,
      Paint()
        ..shader = uiRadial(
          r.center,
          r.longestSide * .6,
          [_a(_black, 0), _a(_black, .7)],
          [.55, 1],
        ),
    );
    c.restore();
  }

  static Path _opening(double cx, double springY, double floorY, double w) {
    final half = w / 2;
    return Path()
      ..moveTo(cx - half, floorY)
      ..lineTo(cx - half, springY)
      ..arcToPoint(Offset(cx + half, springY), radius: Radius.circular(half))
      ..lineTo(cx + half, floorY)
      ..close();
  }

  static Color _stoneTone(UiSkin s, SeededRandom rnd) {
    final base = s.isLight ? const Color(0xFFB8AC96) : const Color(0xFF5E5A54);
    final v = rnd.nextDouble();
    return Color.lerp(
      base,
      v < .5 ? _black : const Color(0xFF8E887E),
      (v - .5).abs() * .5,
    )!;
  }

  static void _arch(
    Canvas c,
    UiSkin s,
    SeededRandom rnd,
    double cx,
    double springY,
    double floorY,
    double w,
    double t,
    double k,
  ) {
    final inner = w / 2;
    final outer = inner + t;
    final mortar = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4 * k
      ..color = _a(_black, .75);
    // Shadow the arch throws on the wall.
    c.drawPath(
      _opening(cx, springY, floorY, w + t * 2.6).shift(Offset(3 * k, 4 * k)),
      Paint()
        ..color = _a(_black, .55)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6 * k),
    );
    // Jambs: stacked blocks, alternately long and short.
    for (final side in [-1.0, 1.0]) {
      var y = floorY;
      var long = false;
      while (y > springY + 1) {
        final h = math.min(t * 1.05, y - springY);
        final bw = long ? t * 1.35 : t;
        final x0 = side < 0 ? cx - inner - bw : cx + inner;
        final block = Rect.fromLTWH(x0, y - h, bw, h);
        _block(c, block, _stoneTone(s, rnd), k);
        c.drawRect(block, mortar);
        y -= h;
        long = !long;
      }
    }
    // Wedge stones round the arch, the keystone proud of the rest.
    const n = 9;
    for (var i = 0; i < n; i++) {
      final a0 = math.pi + math.pi * i / n;
      final a1 = math.pi + math.pi * (i + 1) / n;
      final key = i == n ~/ 2;
      final out = key ? outer + t * .35 : outer;
      final spread = key ? .04 : 0.0;
      Offset at(double a, double rad) =>
          Offset(cx + math.cos(a) * rad, springY + math.sin(a) * rad);
      final wedge = Path()
        ..moveTo(at(a0 - spread, inner).dx, at(a0 - spread, inner).dy)
        ..lineTo(at(a0 - spread, out).dx, at(a0 - spread, out).dy)
        ..lineTo(at(a1 + spread, out).dx, at(a1 + spread, out).dy)
        ..lineTo(at(a1 + spread, inner).dx, at(a1 + spread, inner).dy)
        ..close();
      final tone = key
          ? Color.lerp(_stoneTone(s, rnd), const Color(0xFF9A9286), .25)!
          : _stoneTone(s, rnd);
      final mid = (a0 + a1) / 2;
      c.drawPath(
        wedge,
        Paint()
          ..shader = uiLinear(at(mid, out), at(mid, inner), [
            Color.lerp(tone, const Color(0xFFFFFFFF), .12)!,
            tone,
            Color.lerp(tone, _black, .4)!,
          ]),
      );
      c.drawPath(wedge, mortar);
      if (key) {
        // A worn carving on the keystone.
        final kc = at(mid, (inner + out) / 2);
        c.drawCircle(kc, t * .22, _fill(_a(_black, .35)));
        c.drawCircle(
          kc,
          t * .22,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2 * k
            ..color = _a(const Color(0xFFFFFFFF), .12),
        );
      }
    }
  }

  static void _block(Canvas c, Rect b, Color tone, double k) {
    c.drawRect(
      b,
      Paint()
        ..shader = uiLinear(b.topLeft, b.bottomRight, [
          Color.lerp(tone, const Color(0xFFFFFFFF), .1)!,
          tone,
          Color.lerp(tone, _black, .45)!,
        ]),
    );
  }

  static void _door(
    Canvas c,
    UiSkin s,
    SeededRandom rnd,
    double cx,
    double springY,
    double floorY,
    double w,
    double k,
    bool lit,
  ) {
    final opening = _opening(cx, springY, floorY, w);
    final box = opening.getBounds();
    c.save();
    c.clipPath(opening);
    c.drawRect(box, _fill(const Color(0xFF0B0705)));
    // Planks.
    const planks = 5;
    final pw = w / planks;
    for (var i = 0; i < planks; i++) {
      final x = box.left + i * pw;
      final tone = Color.lerp(
        const Color(0xFF4A2D16),
        const Color(0xFF2B1709),
        rnd.nextDouble() * .6,
      )!;
      final plank = Rect.fromLTWH(
        x + .8 * k,
        box.top,
        pw - 1.6 * k,
        box.height,
      );
      c.drawRect(
        plank,
        Paint()
          ..shader = uiLinear(
            plank.centerLeft,
            plank.centerRight,
            [
              Color.lerp(tone, _black, .3)!,
              Color.lerp(tone, const Color(0xFF8A5A30), .18)!,
              tone,
              Color.lerp(tone, _black, .45)!,
            ],
            [0, .3, .7, 1],
          ),
      );
      // Grain.
      for (var g = 0; g < 3; g++) {
        final gx = plank.left + plank.width * (.2 + rnd.nextDouble() * .6);
        final grain = Path()..moveTo(gx, plank.top);
        for (var y = plank.top; y < plank.bottom; y += 8 * k) {
          grain.lineTo(gx + math.sin(y * .07 + g) * 1.4 * k, y);
        }
        c.drawPath(
          grain,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = .7 * k
            ..color = _a(_black, .3),
        );
      }
    }
    // The light behind the grille.
    final grille = Rect.fromCenter(
      center: Offset(cx, springY - w * .1),
      width: w * .24,
      height: w * .2,
    );
    c.drawCircle(
      grille.center,
      w * (lit ? .5 : .3),
      Paint()
        ..shader = uiRadial(grille.center, w * (lit ? .5 : .3), [
          _a(const Color(0xFFFF7A2A), lit ? .55 : .28),
          _a(const Color(0xFFFF7A2A), 0),
        ]),
    );
    final hole = RRect.fromRectAndCorners(
      grille,
      topLeft: Radius.circular(grille.width / 2),
      topRight: Radius.circular(grille.width / 2),
    );
    c.drawRRect(hole, _fill(const Color(0xFF120804)));
    c.drawRRect(
      hole,
      Paint()
        ..shader = uiRadial(
          grille.center,
          grille.width * .7,
          [
            lit ? const Color(0xFFFFC060) : const Color(0xFFE0602A),
            _a(const Color(0xFF7A1E08), .8),
            _a(const Color(0xFF120804), 1),
          ],
          [0, .45, 1],
        ),
    );
    for (var i = 1; i < 4; i++) {
      final x = grille.left + grille.width * i / 4;
      c.drawLine(
        Offset(x, grille.top),
        Offset(x, grille.bottom),
        Paint()
          ..strokeWidth = 2 * k
          ..color = _ironLo,
      );
    }
    c.drawRRect(
      hole,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2 * k
        ..color = _iron,
    );
    // Iron straps with rivets.
    for (final f in [.34, .78]) {
      final y = springY + (floorY - springY) * f;
      final strap = Rect.fromLTWH(box.left, y - w * .035, w, w * .07);
      c.drawRect(
        strap,
        Paint()
          ..shader = uiLinear(strap.topCenter, strap.bottomCenter, [
            _ironHi,
            _iron,
            _ironLo,
          ]),
      );
      for (var i = 0; i < 6; i++) {
        final at = Offset(
          strap.left + strap.width * (i + .5) / 6,
          strap.center.dy,
        );
        c.drawCircle(at, 1.6 * k, _fill(_ironLo));
        c.drawCircle(at - Offset(.4 * k, .4 * k), .8 * k, _fill(_ironHi));
      }
    }
    // Ring pull.
    final ring = Offset(cx + w * .26, springY + (floorY - springY) * .56);
    c.drawCircle(ring - Offset(0, 3 * k), 3 * k, _fill(_iron));
    c.drawCircle(
      ring + Offset(0, 3 * k),
      6 * k,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 * k
        ..color = _ironLo,
    );
    c.drawCircle(
      ring + Offset(-.5 * k, 2.5 * k),
      6 * k,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .8 * k
        ..color = _ironHi,
    );
    // Shadow of the arch on the door.
    c.drawRect(
      box,
      Paint()
        ..shader = uiLinear(
          box.topCenter,
          box.bottomCenter,
          [_a(_black, .65), _a(_black, .1), _a(_black, .35)],
          [0, .4, 1],
        ),
    );
    c.restore();
  }

  static void _steps(
    Canvas c,
    UiSkin s,
    double cx,
    double floorY,
    double w,
    Rect r,
    double k,
  ) {
    final tone = s.isLight ? const Color(0xFFA89C86) : const Color(0xFF4E4A45);
    for (var i = 0; i < 2; i++) {
      final width = w * (1.5 + i * .6);
      final top = floorY + i * 10 * k;
      final step = Rect.fromLTWH(cx - width / 2, top, width, 10 * k);
      c.drawRect(
        Rect.fromLTWH(step.left, step.top, step.width, 3 * k),
        _fill(Color.lerp(tone, const Color(0xFFFFFFFF), .12)!),
      );
      c.drawRect(
        Rect.fromLTWH(
          step.left,
          step.top + 3 * k,
          step.width,
          step.height - 3 * k,
        ),
        _fill(Color.lerp(tone, _black, .35)!),
      );
    }
  }

  /// The torches. Drawn twice: [under] the arch is the light on the wall,
  /// after it the sconces, flames and a warm wash over everything.
  static void _torchLight(
    Canvas c,
    Rect r,
    UiSkin s,
    double cx,
    double springY,
    double w,
    double t,
    double k, {
    required bool under,
  }) {
    final reach = r.width / 2 - w / 2 - t;
    for (final side in [-1.0, 1.0]) {
      final x = cx + side * (w / 2 + t + reach * .42);
      final flameAt = Offset(x, springY - 6 * k);
      if (under) {
        c.drawCircle(
          flameAt,
          r.height * .6,
          Paint()
            ..shader = uiRadial(
              flameAt,
              r.height * .6,
              [_a(s.glow, .3), _a(s.glow, .08), _a(s.glow, 0)],
              [0, .45, 1],
            ),
        );
        continue;
      }
      // Sconce: wall plate, arm, cup; then the torch.
      final plate = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: flameAt + Offset(0, 40 * k),
          width: 9 * k,
          height: 18 * k,
        ),
        Radius.circular(2 * k),
      );
      c.drawRRect(plate.shift(Offset(1.5 * k, 2 * k)), _fill(_a(_black, .5)));
      c.drawRRect(
        plate,
        Paint()
          ..shader = uiLinear(
            plate.outerRect.topLeft,
            plate.outerRect.bottomRight,
            [_ironHi, _iron, _ironLo],
          ),
      );
      for (final dy in [-5.5, 5.5]) {
        c.drawCircle(plate.center + Offset(0, dy * k), 1.3 * k, _fill(_ironLo));
      }
      final arm = Path()
        ..moveTo(plate.center.dx, plate.center.dy)
        ..quadraticBezierTo(
          plate.center.dx + side * 9 * k,
          plate.center.dy - 6 * k,
          flameAt.dx,
          flameAt.dy + 22 * k,
        );
      c.drawPath(
        arm,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * k
          ..color = _ironLo,
      );
      // Torch handle, wrapped head, iron cup.
      final stick = Rect.fromCenter(
        center: flameAt + Offset(0, 18 * k),
        width: 5 * k,
        height: 30 * k,
      );
      c.drawRect(
        stick,
        Paint()
          ..shader = uiLinear(stick.centerLeft, stick.centerRight, [
            const Color(0xFF6A4424),
            const Color(0xFF3A2210),
            const Color(0xFF1E1006),
          ]),
      );
      final head = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: flameAt + Offset(0, 4 * k),
          width: 9 * k,
          height: 10 * k,
        ),
        Radius.circular(2.5 * k),
      );
      c.drawRRect(head, _fill(const Color(0xFF2A1A10)));
      for (final dy in [-2.0, 1.5]) {
        c.drawLine(
          head.center + Offset(-4.5 * k, dy * k),
          head.center + Offset(4.5 * k, dy * k + 1.2 * k),
          Paint()
            ..strokeWidth = 1 * k
            ..color = const Color(0xFF4E3420),
        );
      }
      final cup = Rect.fromCenter(
        center: flameAt + Offset(0, 22 * k),
        width: 11 * k,
        height: 4 * k,
      );
      c.drawRect(
        cup,
        Paint()
          ..shader = uiLinear(cup.topCenter, cup.bottomCenter, [
            _ironHi,
            _ironLo,
          ]),
      );
      // Smoke, then fire.
      for (var i = 0; i < 3; i++) {
        final p = flameAt - Offset(side * i * 2 * k, 26 * k + i * 12 * k);
        c.drawCircle(
          p,
          (8 + i * 4) * k,
          Paint()
            ..color = _a(const Color(0xFF8A8680), .07 - i * .015)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 5 * k),
        );
      }
      c.drawCircle(
        flameAt - Offset(0, 8 * k),
        26 * k,
        Paint()
          ..shader = uiRadial(flameAt - Offset(0, 8 * k), 26 * k, [
            _a(s.glow, .55),
            _a(s.glow, 0),
          ]),
      );
      UiPaint.flame(c, flameAt, 11 * k);
      // Warm wash on the near stones.
      c.drawCircle(
        flameAt,
        r.height * .45,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = uiRadial(flameAt, r.height * .45, [
            _a(s.glow, .12),
            _a(s.glow, 0),
          ]),
      );
    }
  }
}
