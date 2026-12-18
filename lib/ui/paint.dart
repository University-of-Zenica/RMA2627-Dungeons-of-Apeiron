import 'dart:math' as math;
import 'dart:ui';

import '../game/generation/seeded_random.dart';
import 'skin.dart';
import 'grad.dart';

/// Canvas drawing for the whole interface: boards, frames, banners, buttons,
/// fields, bars and decorations, in the colours of a [UiSkin]. Pure `dart:ui`,
/// so the Flutter menus and the Flame HUD draw exactly the same things.
abstract final class UiPaint {
  static const _black = Color(0xFF000000);
  static const _white = Color(0xFFFFFFFF);

  static Color _a(Color c, double opacity) => c.withValues(alpha: opacity);
  static Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  static Paint _fill(Color c) => Paint()..color = c;

  /// Lines are drawn on the interface's pixel grid (see `pixel.dart`):
  /// never thinner than one pixel, and bolder than a vector drawing would
  /// use, like hand-placed pixel art.
  static Paint _stroke(Color c, double w) => Paint()
    ..color = c
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(2.0, w * 1.5);

  static Shader _vertical(Rect r, List<Color> colors, [List<double>? stops]) =>
      uiLinear(r.topCenter, r.bottomCenter, colors, stops);

  // ---------------------------------------------------------------- surfaces

  /// A board's face: planks, stone blocks or marble slabs.
  static void surface(
    Canvas c,
    Rect r,
    UiSkin s, {
    int seed = 1,
    double plank = 46,
    bool vignette = true,
    bool lite = false,
  }) {
    c.save();
    c.clipRect(r);
    c.drawRect(
      r,
      Paint()
        ..shader = _vertical(
          r,
          [s.boardLight, s.board, s.boardDark],
          [0, .5, 1],
        ),
    );
    final rnd = SeededRandom(seed);
    switch (s.material) {
      case SkinMaterial.wood:
        _wood(c, r, s, rnd, plank, lite);
      case SkinMaterial.stone:
        _stone(c, r, s, rnd, plank * .78, lite);
      case SkinMaterial.marble:
        _marble(c, r, s, rnd, lite);
    }
    if (!lite) _grime(c, r, s, rnd);
    if (vignette) {
      // Light falls from above, off-centre; the corners sink into shadow.
      c.drawRect(
        r,
        Paint()
          ..shader = uiRadial(
            Offset(r.left + r.width * .42, r.top - r.height * .1),
            r.longestSide * .95,
            [_a(_black, 0), _a(_black, s.isLight ? .16 : .38)],
            [.35, 1],
          ),
      );
      c.drawRect(
        r,
        Paint()
          ..shader = uiRadial(
            r.center,
            r.longestSide * .62,
            [_a(_black, 0), _a(_black, s.isLight ? .22 : .5)],
            [.5, 1],
          ),
      );
    }
    c.restore();
  }

  /// Age: soot and damp stains, scuffs, and dirt gathered low down.
  static void _grime(Canvas c, Rect r, UiSkin s, SeededRandom rnd) {
    final stains = (r.width * r.height / 9000).clamp(3, 40).round();
    final dirt = s.isLight ? const Color(0xFF4A3A26) : _black;
    for (var i = 0; i < stains; i++) {
      final at = Offset(
        r.left + rnd.nextDouble() * r.width,
        r.top + math.pow(rnd.nextDouble(), .7) * r.height,
      );
      final rad = 8 + rnd.nextDouble() * math.min(70, r.shortestSide * .35);
      c.drawCircle(
        at,
        rad,
        Paint()
          ..shader = uiRadial(at, rad, [
            _a(dirt, (s.isLight ? .05 : .1) + rnd.nextDouble() * .12),
            _a(dirt, 0),
          ]),
      );
    }
    for (var i = 0; i < stains ~/ 3; i++) {
      final at = Offset(
        r.left + rnd.nextDouble() * r.width,
        r.top + rnd.nextDouble() * r.height,
      );
      final len = 6 + rnd.nextDouble() * 18;
      final a = rnd.nextDouble() * math.pi;
      c.drawLine(
        at,
        at + Offset(math.cos(a), math.sin(a)) * len,
        _stroke(_a(_white, s.isLight ? .12 : .05), 1),
      );
    }
    // Grime settles at the bottom.
    c.drawRect(
      r,
      Paint()
        ..shader = _vertical(
          r,
          [_a(dirt, 0), _a(dirt, 0), _a(dirt, s.isLight ? .12 : .28)],
          [0, .6, 1],
        ),
    );
  }

  static void _wavy(
    Canvas c,
    double x0,
    double x1,
    double y,
    double amp,
    double freq,
    double phase,
    Paint p,
  ) {
    final path = Path()..moveTo(x0, y + math.sin(phase) * amp);
    for (var x = x0 + 10; x <= x1 + 10; x += 10) {
      path.lineTo(x, y + math.sin(x * freq + phase) * amp);
    }
    c.drawPath(path, p);
  }

  static void _wood(
    Canvas c,
    Rect r,
    UiSkin s,
    SeededRandom rnd,
    double plank,
    bool lite,
  ) {
    for (var top = r.top; top < r.bottom; top += plank) {
      final h = math.min(plank, r.bottom - top);
      final band = Rect.fromLTWH(r.left, top, r.width, h);
      // Every plank a slightly different tone.
      final shade = rnd.nextDouble();
      c.drawRect(
        band,
        _fill(
          shade < .5
              ? _a(s.boardDark, .25 * (1 - shade * 2))
              : _a(s.boardLight, .18 * (shade - .5) * 2),
        ),
      );
      c.save();
      c.clipRect(band);
      final lines = lite ? 3 : (h / 5).round();
      for (var i = 0; i < lines; i++) {
        final dark = rnd.chance(.7);
        _wavy(
          c,
          r.left,
          r.right,
          top + rnd.nextDouble() * h,
          .6 + rnd.nextDouble() * 1.6,
          .008 + rnd.nextDouble() * .02,
          rnd.nextDouble() * 6,
          _stroke(
            dark ? _a(s.boardDark, .35) : _a(s.boardLight, .22),
            .6 + rnd.nextDouble() * .9,
          ),
        );
      }
      if (!lite && rnd.chance(.55)) {
        // A knot with rings round it.
        final k = Offset(
          r.left + rnd.nextDouble() * r.width,
          top + h * (.3 + rnd.nextDouble() * .4),
        );
        final w = 6 + rnd.nextDouble() * 8;
        for (var ring = 0; ring < 3; ring++) {
          c.drawOval(
            Rect.fromCenter(
              center: k,
              width: w * (1 + ring * .9),
              height: w * (.45 + ring * .3),
            ),
            _stroke(_a(s.boardDark, .45 - ring * .12), 1),
          );
        }
        c.drawOval(
          Rect.fromCenter(center: k, width: w * .7, height: w * .3),
          _fill(_a(s.boardDark, .6)),
        );
      }
      // Plank ends.
      var x = r.left + rnd.nextDouble() * 160;
      while (x < r.right) {
        c.drawLine(
          Offset(x, top),
          Offset(x, top + h),
          _stroke(_a(s.boardDark, .55), 1.4),
        );
        c.drawLine(
          Offset(x + 1.4, top),
          Offset(x + 1.4, top + h),
          _stroke(_a(s.boardLight, .16), 1),
        );
        x += 140 + rnd.nextDouble() * 220;
      }
      c.restore();
      // Seam between planks.
      c.drawLine(
        Offset(r.left, top + h - 1),
        Offset(r.right, top + h - 1),
        _stroke(_a(_black, .5), 2),
      );
      c.drawLine(
        Offset(r.left, top + h + 1),
        Offset(r.right, top + h + 1),
        _stroke(_a(s.boardLight, .2), 1),
      );
    }
  }

  static void _stone(
    Canvas c,
    Rect r,
    UiSkin s,
    SeededRandom rnd,
    double row,
    bool lite,
  ) {
    c.drawRect(r, _fill(_a(s.boardDark, .85)));
    var odd = false;
    for (var top = r.top; top < r.bottom; top += row) {
      var x = r.left - (odd ? row * .9 : 0) - rnd.nextDouble() * 20;
      odd = !odd;
      while (x < r.right) {
        final w = row * (1.6 + rnd.nextDouble() * 1.2);
        final brick = RRect.fromRectAndRadius(
          Rect.fromLTWH(x + 1.5, top + 1.5, w - 3, row - 3),
          const Radius.circular(3),
        );
        final tone = rnd.nextDouble();
        final base = tone < .5
            ? _mix(s.board, s.boardDark, (.5 - tone) * .7)
            : _mix(s.board, s.boardLight, (tone - .5) * .7);
        c.drawRRect(
          brick,
          Paint()
            ..shader = _vertical(brick.outerRect, [
              _mix(base, s.boardLight, .25),
              base,
              _mix(base, s.boardDark, .3),
            ]),
        );
        c.drawLine(
          brick.outerRect.topLeft + const Offset(2, .5),
          brick.outerRect.topRight + const Offset(-2, .5),
          _stroke(_a(s.boardLight, .45), 1),
        );
        c.drawLine(
          brick.outerRect.bottomLeft + const Offset(2, -.5),
          brick.outerRect.bottomRight + const Offset(-2, -.5),
          _stroke(_a(_black, .4), 1.2),
        );
        if (!lite) {
          for (var i = 0; i < 6; i++) {
            c.drawCircle(
              Offset(
                brick.left + rnd.nextDouble() * brick.width,
                brick.top + rnd.nextDouble() * brick.height,
              ),
              .6 + rnd.nextDouble(),
              _fill(_a(rnd.chance(.5) ? s.boardDark : s.boardLight, .35)),
            );
          }
          if (rnd.chance(.15)) {
            var p = Offset(
              brick.left + rnd.nextDouble() * brick.width,
              brick.top + 2,
            );
            final crack = Path()..moveTo(p.dx, p.dy);
            for (var i = 0; i < 4; i++) {
              p += Offset(rnd.nextDouble() * 10 - 5, brick.height / 4.5);
              crack.lineTo(p.dx, p.dy);
            }
            c.drawPath(crack, _stroke(_a(_black, .45), 1));
          }
        }
        x += w;
      }
    }
  }

  static void _marble(Canvas c, Rect r, UiSkin s, SeededRandom rnd, bool lite) {
    for (var i = 0; i < (lite ? 2 : 6); i++) {
      c.drawCircle(
        Offset(
          r.left + rnd.nextDouble() * r.width,
          r.top + rnd.nextDouble() * r.height,
        ),
        r.shortestSide * (.2 + rnd.nextDouble() * .4),
        Paint()
          ..color = _a(_white, .12)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30),
      );
    }
    final veins = lite ? 2 : (r.width * r.height / 26000).clamp(3, 14).round();
    for (var i = 0; i < veins; i++) {
      var p = Offset(
        r.left + rnd.nextDouble() * r.width,
        r.top + rnd.nextDouble() * r.height,
      );
      final path = Path()..moveTo(p.dx, p.dy);
      final dir = rnd.nextDouble() * math.pi;
      for (var k = 0; k < 7; k++) {
        final a = dir + rnd.nextDouble() * 1.2 - .6;
        final len = 20 + rnd.nextDouble() * 40;
        final q = p + Offset(math.cos(a) * len, math.sin(a) * len);
        final mid =
            Offset.lerp(p, q, .5)! +
            Offset(rnd.nextDouble() * 12 - 6, rnd.nextDouble() * 12 - 6);
        path.quadraticBezierTo(mid.dx, mid.dy, q.dx, q.dy);
        p = q;
      }
      c.drawPath(
        path,
        _stroke(
          _a(s.boardDark, .22 + rnd.nextDouble() * .2),
          .7 + rnd.nextDouble() * 1.4,
        ),
      );
    }
    // Slab joints.
    for (var y = r.top + 120; y < r.bottom; y += 120) {
      c.drawLine(
        Offset(r.left, y),
        Offset(r.right, y),
        _stroke(_a(s.boardDark, .35), 1.2),
      );
      c.drawLine(
        Offset(r.left, y + 1.5),
        Offset(r.right, y + 1.5),
        _stroke(_a(_white, .35), 1),
      );
    }
  }

  // ------------------------------------------------------------------ frames

  /// A thick carved frame with metal trim, corner fittings and side gems.
  static void frame(
    Canvas c,
    RRect outer,
    UiSkin s, {
    double thickness = 14,
    bool fittings = true,
    bool gems = true,
  }) {
    final inner = outer.deflate(thickness);
    // Shadow and outline outside the frame only, never over the board.
    c.save();
    c.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(outer.outerRect.inflate(40))
        ..addRRect(inner),
    );
    c.drawRRect(
      outer.shift(const Offset(0, 6)).inflate(2),
      _fill(_a(_black, .55))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    c.drawRRect(outer.inflate(3), _fill(_a(_black, .9)));
    c.restore();
    final ring = Path()
      ..fillType = PathFillType.evenOdd
      ..addRRect(outer)
      ..addRRect(inner);
    c.drawPath(
      ring,
      Paint()
        ..shader = _vertical(outer.outerRect, [
          s.frameLight,
          s.frame,
          s.frameDark,
        ]),
    );
    c.save();
    c.clipPath(ring);
    // Mouldings run round the frame.
    // One bold groove, not many hairlines.
    final groove = thickness * .5;
    c.drawRRect(outer.deflate(groove), _stroke(_a(_black, .45), 2));
    c.drawRRect(outer.deflate(groove + 2), _stroke(_a(s.frameLight, .3), 1.4));
    if (s.material == SkinMaterial.stone) {
      // Blocks along the frame.
      final r = outer.outerRect;
      for (var x = r.left + 40; x < r.right; x += 56) {
        c.drawLine(
          Offset(x, r.top),
          Offset(x, r.top + thickness),
          _stroke(_a(_black, .5), 1.5),
        );
        c.drawLine(
          Offset(x, r.bottom - thickness),
          Offset(x, r.bottom),
          _stroke(_a(_black, .5), 1.5),
        );
      }
      for (var y = r.top + 40; y < r.bottom; y += 56) {
        c.drawLine(
          Offset(r.left, y),
          Offset(r.left + thickness, y),
          _stroke(_a(_black, .5), 1.5),
        );
        c.drawLine(
          Offset(r.right - thickness, y),
          Offset(r.right, y),
          _stroke(_a(_black, .5), 1.5),
        );
      }
    }
    c.restore();
    // Bevel light and shadow.
    c.drawRRect(
      outer.deflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..shader = uiLinear(
          outer.outerRect.topLeft,
          outer.outerRect.bottomRight,
          [_a(s.frameLight, .9), _a(s.frameDark, .9)],
        ),
    );
    // Metal trim on the inner edge, and the shadow it casts on the board.
    c.save();
    c.clipRRect(inner);
    c.drawRRect(
      inner.inflate(4),
      _stroke(_a(_black, .6), 10)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    c.restore();
    c.drawRRect(inner.inflate(2), _stroke(_black, 4.4));
    c.drawRRect(
      inner.inflate(2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..shader = uiLinear(
          inner.outerRect.topLeft,
          inner.outerRect.bottomRight,
          [s.trimLight, s.trim, s.trimDark],
        ),
    );
    if (fittings) {
      final r = outer.outerRect;
      final f = thickness * 1.25;
      for (final p in [
        r.topLeft + Offset(f * .55, f * .55),
        r.topRight + Offset(-f * .55, f * .55),
        r.bottomLeft + Offset(f * .55, -f * .55),
        r.bottomRight + Offset(-f * .55, -f * .55),
      ]) {
        fitting(c, p, f, s);
      }
    }
    if (gems) {
      final r = outer.outerRect;
      gem(
        c,
        Offset(r.left + thickness / 2, r.center.dy),
        thickness * .9,
        s.glow,
      );
      gem(
        c,
        Offset(r.right - thickness / 2, r.center.dy),
        thickness * .9,
        s.glow,
      );
    }
  }

  /// Corner plate: square and riveted on wood and stone, a rosette on marble.
  static void fitting(Canvas c, Offset at, double size, UiSkin s) {
    final rect = Rect.fromCenter(center: at, width: size, height: size);
    if (s.material == SkinMaterial.marble) {
      c.drawCircle(at, size * .5, _fill(_a(_black, .5)));
      c.drawCircle(
        at,
        size * .45,
        Paint()
          ..shader = uiRadial(at - Offset(size * .15, size * .15), size * .6, [
            s.trimLight,
            s.trim,
            s.trimDark,
          ]),
      );
      for (var i = 0; i < 8; i++) {
        final a = i * math.pi / 4;
        c.drawCircle(
          at + Offset(math.cos(a), math.sin(a)) * size * .27,
          size * .08,
          _fill(_a(s.trimDark, .8)),
        );
      }
      c.drawCircle(at, size * .1, _fill(s.trimLight));
      return;
    }
    final plate = RRect.fromRectAndRadius(rect, Radius.circular(size * .18));
    c.drawRRect(plate.inflate(1), _fill(_a(_black, .7)));
    c.drawRRect(
      plate,
      Paint()
        ..shader = uiLinear(rect.topLeft, rect.bottomRight, [
          s.trimLight,
          s.trim,
          s.trimDark,
        ]),
    );
    c.drawRRect(plate.deflate(size * .14), _stroke(_a(s.trimDark, .8), 1));
    _rivet(c, at, size * .17, s);
  }

  static void _rivet(Canvas c, Offset at, double r, UiSkin s) {
    c.drawCircle(at + Offset(r * .2, r * .3), r, _fill(_a(_black, .5)));
    c.drawCircle(
      at,
      r,
      Paint()
        ..shader = uiRadial(at - Offset(r * .4, r * .4), r * 1.4, [
          s.trimLight,
          s.trim,
          s.trimDark,
        ]),
    );
  }

  /// A cut gem with a soft glow.
  static void gem(Canvas c, Offset at, double size, Color color) {
    c.drawCircle(
      at,
      size * 1.1,
      Paint()
        ..shader = uiRadial(at, size * 1.1, [_a(color, .55), _a(color, 0)]),
    );
    final h = size * .62, w = size * .38;
    final path = Path()
      ..moveTo(at.dx, at.dy - h)
      ..lineTo(at.dx + w, at.dy)
      ..lineTo(at.dx, at.dy + h)
      ..lineTo(at.dx - w, at.dy)
      ..close();
    c.drawPath(path, _stroke(_a(_black, .7), 2.2));
    c.drawPath(
      path,
      Paint()
        ..shader = uiLinear(at - Offset(w, h), at + Offset(w, h), [
          _mix(color, _white, .7),
          color,
          _mix(color, _black, .45),
        ]),
    );
    c.drawPath(
      Path()
        ..moveTo(at.dx, at.dy - h)
        ..lineTo(at.dx - w, at.dy)
        ..lineTo(at.dx, at.dy)
        ..close(),
      _fill(_a(_white, .35)),
    );
  }

  // -------------------------------------------------------------- decoration

  /// Vines, chains, frieze or festive trimmings round a board.
  static void decor(
    Canvas c,
    Rect r,
    UiSkin s, {
    int seed = 5,
    double scale = 1,
    bool corners = true,
  }) {
    final rnd = SeededRandom(seed);
    switch (s.decor) {
      case SkinDecor.vines:
        _vineSet(c, r, s, rnd, scale, corners, dense: true);
      case SkinDecor.chains:
        _vineSet(c, r, s, rnd, scale * .85, corners, dense: false);
      case SkinDecor.laurel:
        _vineSet(c, r, s, rnd, scale * .8, corners, dense: false);
      case SkinDecor.festive:
        _festive(c, r, s, rnd, scale);
    }
  }

  static void _vineSet(
    Canvas c,
    Rect r,
    UiSkin s,
    SeededRandom rnd,
    double k,
    bool corners, {
    required bool dense,
  }) {
    final w = r.width, h = r.height;
    final reachX = math.min(w * .26, 220.0), reachY = math.min(h * .5, 200.0);
    final leaves = dense ? 1.0 : .35;
    vine(
      c,
      [
        Offset(r.left + reachX, r.top - 3),
        Offset(r.left + reachX * .55, r.top + 4),
        Offset(r.left + 4, r.top - 2),
        Offset(r.left - 3, r.top + reachY * .4),
        Offset(r.left + 3, r.top + reachY),
      ],
      s,
      rnd,
      k,
      leaves,
    );
    vine(
      c,
      [
        Offset(r.right - reachX, r.top - 2),
        Offset(r.right - reachX * .5, r.top + 3),
        Offset(r.right - 2, r.top - 3),
        Offset(r.right + 3, r.top + reachY * .5),
        Offset(r.right - 2, r.top + reachY * .85),
      ],
      s,
      rnd,
      k,
      leaves,
    );
    if (!corners) return;
    vine(
      c,
      [
        Offset(r.left - 2, r.bottom - reachY * .7),
        Offset(r.left + 3, r.bottom - reachY * .2),
        Offset(r.left + 6, r.bottom + 2),
        Offset(r.left + reachX * .7, r.bottom - 2),
      ],
      s,
      rnd,
      k,
      leaves,
    );
    vine(
      c,
      [
        Offset(r.right + 2, r.bottom - reachY * .6),
        Offset(r.right - 3, r.bottom - 6),
        Offset(r.right - reachX * .6, r.bottom + 3),
      ],
      s,
      rnd,
      k,
      leaves,
    );
  }

  /// A twisted stem through [points] with leaves along it.
  static void vine(
    Canvas c,
    List<Offset> points,
    UiSkin s,
    SeededRandom rnd,
    double k, [
    double leafiness = 1,
  ]) {
    final path = Path()..moveTo(points.first.dx, points.first.dy);
    for (var i = 1; i < points.length; i++) {
      final a = points[i - 1], b = points[i];
      final mid =
          Offset.lerp(a, b, .5)! +
          Offset(rnd.nextDouble() * 14 - 7, rnd.nextDouble() * 14 - 7) * k;
      path.quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy);
    }
    const stem = Color(0xFF3E2814), stemLight = Color(0xFF7A5430);
    c.drawPath(
      path.shift(Offset(1.5 * k, 2.5 * k)),
      _stroke(_a(_black, .45), 5.5 * k),
    );
    c.drawPath(path, _stroke(stem, 5 * k)..strokeCap = StrokeCap.round);
    c.drawPath(
      path.shift(Offset(-.8 * k, -1 * k)),
      _stroke(stemLight, 1.6 * k)..strokeCap = StrokeCap.round,
    );
    // A thinner tendril winding round the stem.
    for (final metric in path.computeMetrics()) {
      final twist = Path();
      for (var d = 0.0; d < metric.length; d += 4) {
        final t = metric.getTangentForOffset(d)!;
        final n = Offset(-t.vector.dy, t.vector.dx);
        final p = t.position + n * math.sin(d * .09) * 3.6 * k;
        d == 0 ? twist.moveTo(p.dx, p.dy) : twist.lineTo(p.dx, p.dy);
      }
      c.drawPath(twist, _stroke(stem, 2 * k)..strokeCap = StrokeCap.round);
      if (leafiness <= 0) continue;
      var d = 6.0 + rnd.nextDouble() * 10;
      var side = 1.0;
      while (d < metric.length) {
        final t = metric.getTangentForOffset(d)!;
        final angle =
            math.atan2(t.vector.dy, t.vector.dx) +
            side * (.9 + rnd.nextDouble() * .5);
        leaf(c, t.position, angle, (7 + rnd.nextDouble() * 6) * k, s.leaf);
        if (rnd.chance(.35)) {
          leaf(
            c,
            t.position,
            angle + side * .6,
            (5 + rnd.nextDouble() * 4) * k,
            s.leaf,
          );
        }
        side = -side;
        d += (14 + rnd.nextDouble() * 16) * k / leafiness;
      }
    }
  }

  static void leaf(Canvas c, Offset at, double angle, double size, Color tone) {
    c.save();
    c.translate(at.dx, at.dy);
    c.rotate(angle);
    final shape = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(size * .5, -size * .55, size * 1.7, 0)
      ..quadraticBezierTo(size * .5, size * .55, 0, 0)
      ..close();
    c.drawPath(shape.shift(const Offset(1, 1.5)), _fill(_a(_black, .35)));
    c.drawPath(
      shape,
      Paint()
        ..shader = uiLinear(Offset(0, -size * .5), Offset(0, size * .5), [
          _mix(tone, _white, .3),
          tone,
          _mix(tone, _black, .45),
        ]),
    );
    c.drawLine(
      Offset(size * .1, 0),
      Offset(size * 1.4, 0),
      _stroke(_a(_mix(tone, _white, .5), .8), size * .08),
    );
    c.restore();
  }

  static void _festive(Canvas c, Rect r, UiSkin s, SeededRandom rnd, double k) {
    snowCap(c, r, rnd, k);
    lights(
      c,
      Offset(r.left + 8, r.top + 4),
      Offset(r.right - 8, r.top + 4),
      s,
      rnd,
      k,
      sag: 18 * k,
    );
    lights(
      c,
      Offset(r.left + 4, r.top + 8),
      Offset(r.left + 4, r.bottom - 10),
      s,
      rnd,
      k,
      sag: 10 * k,
    );
    lights(
      c,
      Offset(r.right - 4, r.top + 8),
      Offset(r.right - 4, r.bottom - 10),
      s,
      rnd,
      k,
      sag: 10 * k,
    );
    for (final p in [r.topLeft, r.topRight, r.bottomLeft, r.bottomRight]) {
      holly(c, p, 18 * k, rnd);
    }
  }

  /// Snow lying on the top edge of [r], with icicles.
  static void snowCap(Canvas c, Rect r, SeededRandom rnd, double k) {
    final top = r.top;
    final path = Path()..moveTo(r.left - 4, top + 3);
    var x = r.left - 4;
    while (x < r.right + 4) {
      final step = (18 + rnd.nextDouble() * 26) * k;
      final rise = (5 + rnd.nextDouble() * 6) * k;
      path.quadraticBezierTo(x + step / 2, top - rise, x + step, top);
      x += step;
    }
    x = r.right + 4;
    path.lineTo(x, top + 4 * k);
    while (x > r.left - 4) {
      final step = (14 + rnd.nextDouble() * 30) * k;
      final drop = (2 + rnd.nextDouble() * (rnd.chance(.3) ? 12 : 5)) * k;
      path.quadraticBezierTo(
        x - step / 2,
        top + 4 * k + drop,
        x - step,
        top + 4 * k,
      );
      x -= step;
    }
    path.close();
    c.drawPath(path.shift(Offset(0, 2 * k)), _fill(_a(_black, .3)));
    c.drawPath(
      path,
      Paint()
        ..shader = uiLinear(
          Offset(0, top - 10 * k),
          Offset(0, top + 14 * k),
          const [Color(0xFFFFFFFF), Color(0xFFE6EEF8), Color(0xFFB4C4DA)],
        ),
    );
    // Icicles.
    for (var i = 0; i < (r.width / 70).round(); i++) {
      final ix = r.left + 20 + rnd.nextDouble() * (r.width - 40);
      final len = (8 + rnd.nextDouble() * 14) * k;
      final w = (2.5 + rnd.nextDouble() * 2) * k;
      final ice = Path()
        ..moveTo(ix - w, top + 5 * k)
        ..lineTo(ix + w, top + 5 * k)
        ..lineTo(ix, top + 5 * k + len)
        ..close();
      c.drawPath(
        ice,
        Paint()
          ..shader = uiLinear(Offset(ix - w, 0), Offset(ix + w, 0), const [
            Color(0xFFFFFFFF),
            Color(0xFFA8C8E8),
          ]),
      );
    }
  }

  /// A sagging string of warm lights from [a] to [b].
  static void lights(
    Canvas c,
    Offset a,
    Offset b,
    UiSkin s,
    SeededRandom rnd,
    double k, {
    double sag = 14,
  }) {
    final len = (b - a).distance;
    final n = math.max(2, (len / (70 * k)).round());
    final wire = Path()..moveTo(a.dx, a.dy);
    final bulbs = <Offset>[];
    final dir = (b - a) / len;
    final normal = Offset(-dir.dy, dir.dx).dy < 0
        ? -Offset(-dir.dy, dir.dx)
        : Offset(-dir.dy, dir.dx);
    for (var i = 0; i < n; i++) {
      final p0 = Offset.lerp(a, b, i / n)!,
          p1 = Offset.lerp(a, b, (i + 1) / n)!;
      final mid = Offset.lerp(p0, p1, .5)! + normal * sag;
      wire.quadraticBezierTo(mid.dx, mid.dy, p1.dx, p1.dy);
      for (final t in const [.25, .5, .75]) {
        final q = Offset.lerp(
          Offset.lerp(p0, mid, t)!,
          Offset.lerp(mid, p1, t)!,
          t,
        )!;
        bulbs.add(q);
      }
    }
    c.drawPath(wire, _stroke(const Color(0xFF1E2A1A), 1.4 * k));
    const warm = [
      Color(0xFFFFE08A),
      Color(0xFFFFC65A),
      Color(0xFFFFF1B8),
      Color(0xFFFFB24A),
    ];
    for (final (i, p) in bulbs.indexed) {
      final col = warm[i % warm.length];
      c.drawCircle(
        p + Offset(0, 3 * k),
        9 * k,
        Paint()
          ..shader = uiRadial(p + Offset(0, 3 * k), 9 * k, [
            _a(col, .6),
            _a(col, 0),
          ]),
      );
      c.drawOval(
        Rect.fromCenter(
          center: p + Offset(0, 3 * k),
          width: 4.4 * k,
          height: 6 * k,
        ),
        _fill(col),
      );
      c.drawCircle(p + Offset(-.8 * k, 2 * k), 1 * k, _fill(_white));
    }
  }

  /// Three holly leaves and berries.
  static void holly(Canvas c, Offset at, double size, SeededRandom rnd) {
    const green = Color(0xFF2E7A36);
    for (var i = 0; i < 3; i++) {
      final a = -math.pi / 2 + (i - 1) * 1.1 + rnd.nextDouble() * .3;
      c.save();
      c.translate(at.dx, at.dy);
      c.rotate(a);
      final l = size;
      final p = Path()..moveTo(0, 0);
      for (var j = 1; j <= 4; j++) {
        p.lineTo(l * j / 4 - l * .06, -l * .22 * (j.isOdd ? 1.3 : .7));
      }
      p.lineTo(l, 0);
      for (var j = 3; j >= 1; j--) {
        p.lineTo(l * j / 4 + l * .06, l * .22 * (j.isOdd ? 1.3 : .7));
      }
      p.close();
      c.drawPath(p.shift(const Offset(1, 1.5)), _fill(_a(_black, .4)));
      c.drawPath(
        p,
        Paint()
          ..shader = uiLinear(Offset(0, -l * .3), Offset(0, l * .3), [
            _mix(green, _white, .25),
            green,
            _mix(green, _black, .45),
          ]),
      );
      c.drawLine(Offset.zero, Offset(l * .9, 0), _stroke(_a(_white, .35), 1));
      c.restore();
    }
    for (final o in const [Offset(-3, 1), Offset(3, 2), Offset(0, -3)]) {
      final b = at + o * (size / 14);
      c.drawCircle(b, size * .17, _fill(const Color(0xFF7A0E12)));
      c.drawCircle(b, size * .14, _fill(const Color(0xFFD7262C)));
      c.drawCircle(
        b - Offset(size * .05, size * .05),
        size * .05,
        _fill(_white),
      );
    }
  }

  /// Greek key frieze across [r].
  static void meander(Canvas c, Rect r, Color color) {
    final h = r.height, u = h * 1.15;
    final line = _stroke(color, math.max(1.2, h * .13))
      ..strokeJoin = StrokeJoin.miter;
    c.save();
    c.clipRect(r);
    for (var x = r.left; x < r.right; x += u) {
      final path = Path()
        ..moveTo(x, r.bottom - h * .1)
        ..lineTo(x, r.top + h * .1)
        ..lineTo(x + u * .8, r.top + h * .1)
        ..lineTo(x + u * .8, r.top + h * .7)
        ..lineTo(x + u * .35, r.top + h * .7)
        ..lineTo(x + u * .35, r.top + h * .4)
        ..moveTo(x, r.bottom - h * .1)
        ..lineTo(x + u, r.bottom - h * .1);
      c.drawPath(path, line);
    }
    c.restore();
  }

  /// Iron chain hanging from [top] to [bottom].
  static void chain(Canvas c, Offset top, Offset bottom, UiSkin s, double k) {
    final len = (bottom - top).distance;
    final dir = (bottom - top) / len;
    final angle = math.atan2(dir.dy, dir.dx);
    final link = 11 * k;
    for (var d = 0.0, i = 0; d < len; d += link * .75, i++) {
      final p = top + dir * d;
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate(angle);
      final rect = i.isEven
          ? Rect.fromCenter(
              center: Offset.zero,
              width: link,
              height: link * .62,
            )
          : Rect.fromCenter(
              center: Offset.zero,
              width: link,
              height: link * .22,
            );
      c.drawOval(
        rect.shift(const Offset(1, 1)),
        _stroke(_a(_black, .6), 2.4 * k),
      );
      c.drawOval(rect, _stroke(s.trimDark, 2.6 * k));
      c.drawOval(rect, _stroke(_a(s.trimLight, .6), 1 * k));
      c.restore();
    }
  }

  // ------------------------------------------------------------- the crest

  /// Shield with two crossed swords, set on top of a board.
  static void crest(Canvas c, Offset at, double size, UiSkin s) {
    final k = size / 60;
    // Carved plaque behind.
    final plaque = Path()
      ..moveTo(at.dx - 62 * k, at.dy + 4 * k)
      ..quadraticBezierTo(at.dx - 40 * k, at.dy - 16 * k, at.dx, at.dy - 16 * k)
      ..quadraticBezierTo(
        at.dx + 40 * k,
        at.dy - 16 * k,
        at.dx + 62 * k,
        at.dy + 4 * k,
      )
      ..quadraticBezierTo(at.dx + 30 * k, at.dy + 14 * k, at.dx, at.dy + 14 * k)
      ..quadraticBezierTo(
        at.dx - 30 * k,
        at.dy + 14 * k,
        at.dx - 62 * k,
        at.dy + 4 * k,
      )
      ..close();
    c.drawPath(plaque.shift(Offset(0, 3 * k)), _fill(_a(_black, .55)));
    c.drawPath(
      plaque,
      Paint()
        ..shader = _vertical(plaque.getBounds(), [
          s.frameLight,
          s.frame,
          s.frameDark,
        ]),
    );
    c.drawPath(plaque, _stroke(s.trimDark, 1.6 * k));
    for (final side in const [-1.0, 1.0]) {
      sword(
        c,
        at + Offset(side * 36 * k, 8 * k),
        side * -0.75 + (side > 0 ? math.pi : 0),
        30 * k,
        s,
      );
    }
    shield(c, at + Offset(0, 2 * k), 34 * k, s);
  }

  static void sword(Canvas c, Offset hilt, double angle, double len, UiSkin s) {
    c.save();
    c.translate(hilt.dx, hilt.dy);
    c.rotate(angle);
    final w = len * .11;
    final blade = Path()
      ..moveTo(len * .1, -w)
      ..lineTo(len * .85, -w)
      ..lineTo(len, 0)
      ..lineTo(len * .85, w)
      ..lineTo(len * .1, w)
      ..close();
    c.drawPath(blade.shift(const Offset(1, 1.5)), _fill(_a(_black, .5)));
    c.drawPath(
      blade,
      Paint()
        ..shader = uiLinear(Offset(0, -w), Offset(0, w), const [
          Color(0xFFFFFFFF),
          Color(0xFFC7CCD2),
          Color(0xFF6C737C),
        ]),
    );
    c.drawPath(blade, _stroke(const Color(0xFF2A2C30), len * .03));
    // Guard, grip and pommel.
    c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(len * .08, 0),
          width: len * .08,
          height: w * 5,
        ),
        Radius.circular(w),
      ),
      _fill(s.trim),
    );
    c.drawRect(
      Rect.fromLTWH(-len * .2, -w * .7, len * .24, w * 1.4),
      _fill(const Color(0xFF4A2A14)),
    );
    c.drawCircle(Offset(-len * .23, 0), w * 1.1, _fill(s.trimLight));
    c.restore();
  }

  /// A heater shield in the skin's metal with a darker field.
  static void shield(Canvas c, Offset at, double size, UiSkin s) {
    final w = size * .5, h = size * .6;
    Path shape(double inset) {
      final ww = w - inset, hh = h - inset;
      return Path()
        ..moveTo(at.dx - ww, at.dy - hh * .85)
        ..quadraticBezierTo(
          at.dx,
          at.dy - hh * 1.15,
          at.dx + ww,
          at.dy - hh * .85,
        )
        ..lineTo(at.dx + ww, at.dy - hh * .1)
        ..quadraticBezierTo(
          at.dx + ww * .85,
          at.dy + hh * .7,
          at.dx,
          at.dy + hh,
        )
        ..quadraticBezierTo(
          at.dx - ww * .85,
          at.dy + hh * .7,
          at.dx - ww,
          at.dy - hh * .1,
        )
        ..close();
    }

    final outer = shape(0);
    c.drawPath(outer.shift(Offset(1.5, 2.5)), _fill(_a(_black, .55)));
    c.drawPath(
      outer,
      Paint()
        ..shader = uiLinear(at - Offset(w, h), at + Offset(w, h), [
          s.trimLight,
          s.trim,
          s.trimDark,
        ]),
    );
    final field = shape(size * .09);
    c.drawPath(
      field,
      Paint()
        ..shader = uiLinear(at - Offset(0, h), at + Offset(0, h), [
          _mix(s.trim, _white, .2),
          _mix(s.trim, s.trimDark, .35),
          s.trimDark,
        ]),
    );
    c.drawLine(
      at - Offset(0, h * .85),
      at + Offset(0, h * .85),
      _stroke(_a(s.trimLight, .8), size * .05),
    );
    c.drawPath(outer, _stroke(_a(_black, .7), size * .035));
    c.drawPath(field, _stroke(_a(s.trimLight, .5), size * .02));
  }

  // ------------------------------------------------------------------ banner

  /// Ribbon banner across [r]: a curved band with folded tails.
  static void banner(Canvas c, Rect r, UiSkin s) {
    final w = r.width, h = r.height;
    final band = Rect.fromLTRB(
      r.left + w * .07,
      r.top,
      r.right - w * .07,
      r.bottom - h * .16,
    );
    final bend = h * .12;
    Path bandPath(Rect b) => Path()
      ..moveTo(b.left, b.top + bend)
      ..quadraticBezierTo(b.center.dx, b.top - bend, b.right, b.top + bend)
      ..lineTo(b.right, b.bottom + bend * .4)
      ..quadraticBezierTo(
        b.center.dx,
        b.bottom - bend * 1.2,
        b.left,
        b.bottom + bend * .4,
      )
      ..close();

    // Tails behind the band.
    for (final left in [true, false]) {
      final x0 = left ? r.left : r.right;
      final x1 = left ? band.left + w * .06 : band.right - w * .06;
      final top = band.top + h * .32, bottom = r.bottom;
      final notch = left ? x0 + w * .035 : x0 - w * .035;
      final tail = Path()
        ..moveTo(x1, top)
        ..lineTo(x0, top + h * .06)
        ..lineTo(notch, (top + bottom) / 2 + h * .03)
        ..lineTo(x0, bottom)
        ..lineTo(x1, bottom - h * .06)
        ..close();
      c.drawPath(tail.shift(const Offset(0, 4)), _fill(_a(_black, .5)));
      c.drawPath(
        tail,
        Paint()
          ..shader = _vertical(tail.getBounds(), [
            _mix(s.frame, s.frameDark, .3),
            s.frameDark,
          ]),
      );
      c.drawPath(tail, _stroke(s.trimDark, 2.2));
      c.drawPath(tail, _stroke(_a(s.trim, .7), 1));
      // The fold where the tail meets the band.
      final fold = Path()
        ..moveTo(left ? band.left : band.right, band.bottom - bend * .2)
        ..lineTo(x1, bottom - h * .06)
        ..lineTo(left ? band.left : band.right, band.bottom + bend * .4)
        ..close();
      c.drawPath(fold, _fill(_mix(s.frameDark, _black, .4)));
    }

    final main = bandPath(band);
    c.drawPath(
      main.shift(const Offset(0, 6)),
      _fill(_a(_black, .55))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    c.drawPath(
      main,
      Paint()..shader = _vertical(band, [s.frameLight, s.frame, s.frameDark]),
    );
    c.save();
    c.clipPath(main);
    final rnd = SeededRandom(band.width.round());
    if (s.material == SkinMaterial.wood) {
      for (var i = 0; i < 14; i++) {
        _wavy(
          c,
          band.left,
          band.right,
          band.top + rnd.nextDouble() * band.height,
          1.2,
          .01 + rnd.nextDouble() * .01,
          rnd.nextDouble() * 6,
          _stroke(_a(s.frameDark, .35), .9),
        );
      }
    } else {
      surface(
        c,
        band.inflate(bend),
        s.copyAsBanner,
        seed: 9,
        plank: 30,
        vignette: false,
        lite: true,
      );
    }
    c.drawRect(
      band.inflate(bend),
      Paint()
        ..shader = _vertical(
          band,
          [_a(_white, .14), _a(_white, 0), _a(_black, .25)],
          [0, .4, 1],
        ),
    );
    c.restore();
    // Gold edging, a hair inside the outline.
    c.drawPath(main, _stroke(_a(_black, .8), 4.5));
    c.drawPath(
      main,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..shader = _vertical(band, [s.trimLight, s.trim, s.trimDark]),
    );
    final innerBand = band.deflate(math.min(7, h * .07));
    c.drawPath(bandPath(innerBand), _stroke(_a(s.trimDark, .7), 1));
    // Jewel on top.
    gem(c, Offset(band.center.dx, band.top - bend * .1), h * .11, s.glow);
    if (s.decor == SkinDecor.festive) {
      snowCap(
        c,
        Rect.fromLTWH(band.left + 6, band.top + bend * .2, band.width - 12, 8),
        SeededRandom(3),
        .9,
      );
      holly(c, Offset(band.left + 8, band.top + bend), 16, SeededRandom(4));
      holly(c, Offset(band.right - 8, band.top + bend), 16, SeededRandom(5));
    } else {
      final rv = SeededRandom(11);
      vine(
        c,
        [
          Offset(band.left + band.width * .2, band.top + bend * .9),
          Offset(band.left + band.width * .12, band.top - 2),
          Offset(band.left + 4, band.top + bend * 1.6),
        ],
        s,
        rv,
        .7,
        s.decor == SkinDecor.vines ? 1 : .4,
      );
      vine(
        c,
        [
          Offset(band.right - band.width * .2, band.top + bend * .9),
          Offset(band.right - band.width * .1, band.top - 3),
          Offset(band.right - 4, band.top + bend * 1.8),
        ],
        s,
        rv,
        .7,
        s.decor == SkinDecor.vines ? 1 : .4,
      );
    }
  }

  /// Small parchment plaque with pointed ends (banner subtitles, labels).
  static void plaque(Canvas c, Rect r, UiSkin s) {
    final p = r.height * .45;
    final path = Path()
      ..moveTo(r.left, r.center.dy)
      ..lineTo(r.left + p, r.top)
      ..lineTo(r.right - p, r.top)
      ..lineTo(r.right, r.center.dy)
      ..lineTo(r.right - p, r.bottom)
      ..lineTo(r.left + p, r.bottom)
      ..close();
    c.drawPath(path.shift(const Offset(0, 3)), _fill(_a(_black, .5)));
    c.drawPath(path, _stroke(_a(_black, .8), 5));
    c.drawPath(
      path,
      Paint()
        ..shader = _vertical(r, const [
          Color(0xFFF6E7C1),
          Color(0xFFE7CF98),
          Color(0xFFCDAE6E),
        ]),
    );
    c.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4
        ..shader = _vertical(r, [s.trimLight, s.trim, s.trimDark]),
    );
  }

  // ----------------------------------------------------------------- buttons

  /// A plank button; [primary] is the glossy amber call to action.
  static void button(
    Canvas c,
    RRect r,
    UiSkin s, {
    bool primary = false,
    bool pressed = false,
    bool selected = false,
    bool enabled = true,
    int seed = 7,
  }) {
    if (pressed) r = r.shift(const Offset(0, 2));
    if (!pressed) {
      c.drawRRect(
        r.shift(const Offset(0, 3)),
        _fill(_a(_black, .5))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
    }
    if (selected || (primary && enabled)) {
      c.drawRRect(
        r.inflate(2),
        _fill(_a(s.trim, selected ? .75 : .35))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
      );
    }
    c.drawRRect(r.inflate(2.5), _fill(_a(_black, .92)));
    c.drawRRect(
      r,
      Paint()
        ..shader = uiLinear(r.outerRect.topLeft, r.outerRect.bottomRight, [
          s.trimLight,
          s.trim,
          s.trimDark,
        ]),
    );
    final face = r.deflate(4);
    if (primary) {
      c.drawRRect(
        face,
        Paint()
          ..shader = _vertical(face.outerRect, const [
            Color(0xFFF7C35C),
            Color(0xFFDC8E2C),
            Color(0xFFA9581A),
          ]),
      );
      final gloss = RRect.fromRectAndCorners(
        Rect.fromLTWH(
          face.left + 3,
          face.top + 2,
          face.width - 6,
          face.height * .42,
        ),
        topLeft: face.tlRadius,
        topRight: face.trRadius,
      );
      c.drawRRect(
        gloss,
        Paint()
          ..shader = _vertical(gloss.outerRect, [
            _a(_white, .45),
            _a(_white, .05),
          ]),
      );
      c.drawRRect(
        face.deflate(2.5),
        _stroke(_a(const Color(0xFFFFE6A8), .55), 1),
      );
    } else {
      c.drawRRect(face, _fill(s.frameDark));
      final wood = face.deflate(2.5);
      c.save();
      c.clipRRect(wood);
      final tone = selected ? s.copyBrighter : s;
      surface(
        c,
        wood.outerRect,
        tone,
        seed: seed,
        plank: 200,
        vignette: false,
        lite: true,
      );
      c.drawRect(
        wood.outerRect,
        Paint()
          ..shader = _vertical(
            wood.outerRect,
            [_a(_white, s.isLight ? .25 : .12), _a(_white, 0), _a(_black, .28)],
            [0, .45, 1],
          ),
      );
      c.restore();
      c.drawRRect(wood, _stroke(_a(s.trim, .55), 1));
      c.drawRRect(wood.deflate(3), _stroke(_a(s.frameDark, .35), .8));
    }
    if (s.decor == SkinDecor.festive && r.width > 90) {
      snowCap(
        c,
        Rect.fromLTWH(r.left + 3, r.top + 1, r.width - 6, 4),
        SeededRandom(seed + r.width.round()),
        .55,
      );
    }
    if (pressed) c.drawRRect(r, _fill(_a(_black, .2)));
    if (!enabled) c.drawRRect(r.inflate(2.5), _fill(_a(_black, .45)));
  }

  /// Round wooden button for back / close, the icon is drawn on top.
  static void roundButton(
    Canvas c,
    Offset at,
    double radius,
    UiSkin s, {
    bool pressed = false,
  }) {
    c.drawCircle(
      at + const Offset(0, 3),
      radius,
      _fill(_a(_black, .5))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    c.drawCircle(at, radius + 1, _fill(_a(_black, .85)));
    c.drawCircle(
      at,
      radius,
      Paint()
        ..shader = uiLinear(
          at - Offset(radius, radius),
          at + Offset(radius, radius),
          [s.trimLight, s.trim, s.trimDark],
        ),
    );
    c.drawCircle(
      at,
      radius * .82,
      Paint()
        ..shader = uiRadial(
          at - Offset(radius * .3, radius * .4),
          radius * 1.2,
          [s.frameLight, s.frame, s.frameDark],
        ),
    );
    c.drawCircle(at, radius * .82, _stroke(_a(_black, .6), 1.2));
    if (pressed) c.drawCircle(at, radius, _fill(_a(_black, .25)));
  }

  // ------------------------------------------------------------------ fields

  /// A sunken field: text inputs, list wells, item slots.
  static void inset(
    Canvas c,
    RRect r,
    UiSkin s, {
    bool focused = false,
    Color? glow,
  }) {
    if (focused) {
      c.drawRRect(
        r.inflate(2),
        _fill(_a(s.trim, .55))
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }
    c.drawRRect(r.inflate(2.5), _fill(_a(_black, .9)));
    c.drawRRect(
      r,
      Paint()
        ..shader = uiLinear(r.outerRect.topLeft, r.outerRect.bottomRight, [
          s.trimLight,
          s.trim,
          s.trimDark,
        ]),
    );
    c.drawRRect(r.deflate(4), _fill(s.frameDark));
    final well = r.deflate(6);
    c.drawRRect(
      well,
      Paint()
        ..shader = _vertical(well.outerRect, [
          _mix(s.inset, _black, s.isLight ? .1 : .35),
          s.inset,
          _mix(s.inset, s.boardLight, .12),
        ]),
    );
    if (glow != null) {
      c.drawRRect(
        well,
        Paint()
          ..shader = uiRadial(well.center, well.outerRect.shortestSide * .75, [
            _a(glow, .5),
            _a(glow, 0),
          ]),
      );
    }
    c.save();
    c.clipRRect(well);
    c.drawRRect(
      well.shift(const Offset(0, 2)).inflate(3),
      _stroke(_a(_black, .55), 6)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );
    c.restore();
  }

  // -------------------------------------------------------------------- bars

  /// Framed bar (health, mana, experience, boss) filled to [f].
  static void bar(
    Canvas c,
    Rect r,
    UiSkin s,
    double f,
    Color fill, {
    double ghost = 0,
  }) {
    final h = r.height;
    final outer = RRect.fromRectAndRadius(
      r.inflate(3),
      Radius.circular(h * .5 + 3),
    );
    c.drawRRect(outer.inflate(2.5), _fill(_a(_black, .9)));
    c.drawRRect(
      outer,
      Paint()
        ..shader = _vertical(outer.outerRect, [
          s.trimLight,
          s.trim,
          s.trimDark,
        ]),
    );
    final well = RRect.fromRectAndRadius(r, Radius.circular(h * .5));
    c.drawRRect(well, _fill(const Color(0xFF140C08)));
    c.save();
    c.clipRRect(well);
    if (ghost > f) {
      c.drawRect(
        Rect.fromLTWH(r.left, r.top, r.width * ghost.clamp(0, 1), h),
        _fill(const Color(0xFFF2D27A)),
      );
    }
    final fr = Rect.fromLTWH(r.left, r.top, r.width * f.clamp(0, 1), h);
    c.drawRect(
      fr,
      Paint()
        ..shader = _vertical(
          fr,
          [_mix(fill, _white, .35), fill, _mix(fill, _black, .45)],
          [0, .45, 1],
        ),
    );
    c.drawRect(
      Rect.fromLTWH(fr.left, fr.top + h * .12, fr.width, h * .22),
      _fill(_a(_white, .28)),
    );
    // Notches every tenth.
    for (var i = 1; i < 10; i++) {
      final x = r.left + r.width * i / 10;
      c.drawLine(
        Offset(x, r.top),
        Offset(x, r.bottom),
        _stroke(_a(_black, .22), 1),
      );
    }
    c.restore();
  }

  // --------------------------------------------------------------- backdrop

  /// The scene behind the boards, for the whole screen.
  static void backdrop(Canvas c, Rect r, UiSkin s, {int seed = 21}) {
    final rnd = SeededRandom(seed);
    c.drawRect(
      r,
      Paint()
        ..shader = uiRadial(
          r.center - Offset(0, r.height * .15),
          r.longestSide * .7,
          [s.backdropTop, s.backdropBottom],
        ),
    );
    switch (s.id) {
      case 'stone':
        _dungeonHall(c, r, s, rnd);
      case 'marble':
        _ruins(c, r, s, rnd);
      case 'frost':
        _winterNight(c, r, s, rnd);
      default:
        _forest(c, r, s, rnd);
    }
    // Darken the edges.
    c.drawRect(
      r,
      Paint()
        ..shader = uiRadial(
          r.center,
          r.longestSide * .62,
          [_a(_black, 0), _a(_black, s.isLight ? .5 : .82)],
          [.35, 1],
        ),
    );
  }

  static void _foliage(
    Canvas c,
    Offset at,
    double size,
    Color tone,
    SeededRandom rnd,
    double dir,
  ) {
    for (var i = 0; i < 26; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = rnd.nextDouble() * size;
      final p = at + Offset(math.cos(a) * d, math.sin(a) * d * .8);
      leaf(
        c,
        p,
        dir + rnd.nextDouble() * 1.6 - .8,
        size * (.12 + rnd.nextDouble() * .1),
        _mix(tone, _black, .3 + rnd.nextDouble() * .4),
      );
    }
  }

  static void _forest(Canvas c, Rect r, UiSkin s, SeededRandom rnd) {
    c.drawCircle(
      r.center - Offset(0, r.height * .1),
      r.shortestSide * .55,
      Paint()
        ..shader = uiRadial(
          r.center - Offset(0, r.height * .1),
          r.shortestSide * .55,
          [_a(const Color(0xFF5A3E22), .55), _a(const Color(0xFF5A3E22), 0)],
        ),
    );
    final size = r.shortestSide * .32;
    _foliage(
      c,
      r.topLeft + Offset(size * .3, size * .2),
      size,
      s.leaf,
      rnd,
      .8,
    );
    _foliage(
      c,
      r.topRight + Offset(-size * .3, size * .2),
      size,
      s.leaf,
      rnd,
      2.4,
    );
    _foliage(
      c,
      r.bottomLeft + Offset(size * .3, -size * .2),
      size,
      s.leaf,
      rnd,
      -.8,
    );
    _foliage(
      c,
      r.bottomRight + Offset(-size * .3, -size * .2),
      size,
      s.leaf,
      rnd,
      -2.4,
    );
  }

  static void _torch(Canvas c, Offset at, double k, UiSkin s) {
    c.drawCircle(
      at,
      70 * k,
      Paint()..shader = uiRadial(at, 70 * k, [_a(s.glow, .45), _a(s.glow, 0)]),
    );
    c.drawRect(
      Rect.fromCenter(
        center: at + Offset(0, 16 * k),
        width: 6 * k,
        height: 26 * k,
      ),
      _fill(const Color(0xFF2A1A10)),
    );
    c.drawRect(
      Rect.fromCenter(
        center: at + Offset(0, 4 * k),
        width: 14 * k,
        height: 7 * k,
      ),
      _fill(s.trimDark),
    );
    flame(c, at - Offset(0, 4 * k), 12 * k);
  }

  /// A small flame (torches, the Enter Dungeon door).
  static void flame(Canvas c, Offset base, double size) {
    Path tongue(double w, double h) => Path()
      ..moveTo(base.dx - w, base.dy)
      ..quadraticBezierTo(
        base.dx - w * 1.1,
        base.dy - h * .5,
        base.dx,
        base.dy - h,
      )
      ..quadraticBezierTo(
        base.dx + w * 1.1,
        base.dy - h * .5,
        base.dx + w,
        base.dy,
      )
      ..quadraticBezierTo(base.dx, base.dy + w * .5, base.dx - w, base.dy)
      ..close();
    c.drawPath(tongue(size * .55, size * 1.6), _fill(const Color(0xFFE2531C)));
    c.drawPath(tongue(size * .4, size * 1.2), _fill(const Color(0xFFFFA62E)));
    c.drawPath(tongue(size * .22, size * .75), _fill(const Color(0xFFFFF0A8)));
  }

  static void _dungeonHall(Canvas c, Rect r, UiSkin s, SeededRandom rnd) {
    final dark = UiSkinShade.darker(s, .45);
    surface(c, r, dark, seed: 77, plank: 52, vignette: false);
    // Archway in the middle.
    final arch = Path()
      ..moveTo(r.center.dx - r.width * .2, r.bottom)
      ..lineTo(r.center.dx - r.width * .2, r.top + r.height * .35)
      ..arcToPoint(
        Offset(r.center.dx + r.width * .2, r.top + r.height * .35),
        radius: Radius.circular(r.width * .2),
      )
      ..lineTo(r.center.dx + r.width * .2, r.bottom)
      ..close();
    c.drawPath(
      arch,
      Paint()
        ..shader = uiRadial(r.center, r.width * .25, [
          _a(_black, .9),
          _a(_black, .55),
        ]),
    );
    final k = r.shortestSide / 420;
    _torch(c, Offset(r.left + r.width * .1, r.top + r.height * .28), k, s);
    _torch(c, Offset(r.right - r.width * .1, r.top + r.height * .28), k, s);
    chain(
      c,
      Offset(r.left + r.width * .04, r.top),
      Offset(r.left + r.width * .04, r.top + r.height * .22),
      s,
      k,
    );
    chain(
      c,
      Offset(r.right - r.width * .04, r.top),
      Offset(r.right - r.width * .04, r.top + r.height * .22),
      s,
      k,
    );
  }

  static void _ruins(Canvas c, Rect r, UiSkin s, SeededRandom rnd) {
    final k = r.shortestSide / 420;
    final cave = Rect.fromCenter(
      center: Offset(r.center.dx, r.top + r.height * .35),
      width: r.width * .5,
      height: r.height * .75,
    );
    c.drawOval(
      cave,
      Paint()
        ..shader = uiRadial(cave.center, cave.width * .5, [
          const Color(0xFF2A2218),
          _a(const Color(0xFF2A2218), 0),
        ]),
    );
    for (final x in [r.left + r.width * .08, r.right - r.width * .08]) {
      final col = Rect.fromCenter(
        center: Offset(x, r.center.dy),
        width: 52 * k,
        height: r.height,
      );
      c.drawRect(
        col,
        Paint()
          ..shader = uiLinear(col.centerLeft, col.centerRight, [
            s.boardDark,
            s.boardLight,
            s.board,
            s.boardDark,
          ]),
      );
      for (var i = 1; i < 5; i++) {
        final fx = col.left + col.width * i / 5;
        c.drawLine(
          Offset(fx, col.top),
          Offset(fx, col.bottom),
          _stroke(_a(s.boardDark, .5), 1.5),
        );
      }
    }
    // Blocks along the bottom.
    final floor = Rect.fromLTRB(
      r.left,
      r.bottom - r.height * .12,
      r.right,
      r.bottom,
    );
    surface(c, floor, s, seed: 3, plank: 26, vignette: false, lite: true);
    final branch = SeededRandom(8);
    vine(
      c,
      [
        r.topLeft + Offset(r.width * .15, 0),
        r.topLeft + Offset(r.width * .05, r.height * .1),
        r.topLeft + Offset(0, r.height * .25),
      ],
      s,
      branch,
      k * 1.4,
      .8,
    );
  }

  static void _winterNight(Canvas c, Rect r, UiSkin s, SeededRandom rnd) {
    final k = r.shortestSide / 420;
    // Pines on both sides.
    for (final (x, h) in [
      (r.left + r.width * .06, r.height * .7),
      (r.left + r.width * .16, r.height * .45),
      (r.right - r.width * .06, r.height * .75),
      (r.right - r.width * .17, r.height * .5),
    ]) {
      _pine(c, Offset(x, r.bottom - r.height * .08), h, k);
    }
    // Snowy ground.
    final ground = Path()..moveTo(r.left, r.bottom);
    ground.lineTo(r.left, r.bottom - r.height * .1);
    ground.quadraticBezierTo(
      r.width * .3,
      r.bottom - r.height * .16,
      r.center.dx,
      r.bottom - r.height * .09,
    );
    ground.quadraticBezierTo(
      r.width * .75,
      r.bottom - r.height * .03,
      r.right,
      r.bottom - r.height * .12,
    );
    ground.lineTo(r.right, r.bottom);
    ground.close();
    c.drawPath(ground, _fill(const Color(0xFFD8E4F2)));
    // Lantern glow.
    for (final x in [r.left + r.width * .12, r.right - r.width * .12]) {
      final at = Offset(x, r.top + r.height * .3);
      c.drawCircle(
        at,
        60 * k,
        Paint()..shader = uiRadial(at, 60 * k, [_a(s.glow, .5), _a(s.glow, 0)]),
      );
      c.drawRect(
        Rect.fromCenter(center: at, width: 12 * k, height: 16 * k),
        _fill(_a(s.glow, .95)),
      );
      c.drawRect(
        Rect.fromCenter(center: at, width: 12 * k, height: 16 * k),
        _stroke(const Color(0xFF1A1A1A), 2 * k),
      );
    }
    // Still snow (the moving flakes are drawn by the widget).
    for (var i = 0; i < 90; i++) {
      c.drawCircle(
        Offset(
          r.left + rnd.nextDouble() * r.width,
          r.top + rnd.nextDouble() * r.height,
        ),
        .6 + rnd.nextDouble() * 1.4,
        _fill(_a(_white, .3 + rnd.nextDouble() * .4)),
      );
    }
  }

  static void _pine(Canvas c, Offset base, double h, double k) {
    const green = Color(0xFF1E3A34);
    for (var i = 0; i < 4; i++) {
      final y = base.dy - h * (i * .22);
      final w = h * (.32 - i * .06);
      final tier = Path()
        ..moveTo(base.dx - w, y)
        ..lineTo(base.dx, y - h * .38)
        ..lineTo(base.dx + w, y)
        ..close();
      c.drawPath(tier, _fill(_mix(green, _black, i * .05)));
      final snow = Path()
        ..moveTo(base.dx - w * .7, y - h * .08)
        ..lineTo(base.dx, y - h * .36)
        ..lineTo(base.dx + w * .6, y - h * .1)
        ..quadraticBezierTo(base.dx, y - h * .16, base.dx - w * .7, y - h * .08)
        ..close();
      c.drawPath(snow, _fill(_a(const Color(0xFFE8F0FA), .85)));
    }
  }
}

/// Small colour helpers used while drawing.
extension UiSkinShade on UiSkin {
  /// The same skin with brighter boards (selected buttons).
  UiSkin get copyBrighter => _with(
    board: Color.lerp(board, boardLight, .5)!,
    boardLight: Color.lerp(boardLight, const Color(0xFFFFFFFF), .15)!,
    boardDark: Color.lerp(boardDark, board, .5)!,
  );

  /// The frame colours on the board (banners on stone and marble).
  UiSkin get copyAsBanner =>
      _with(board: frame, boardLight: frameLight, boardDark: frameDark);

  static UiSkin darker(UiSkin s, double by) => s._with(
    board: Color.lerp(s.board, const Color(0xFF000000), by)!,
    boardLight: Color.lerp(s.boardLight, const Color(0xFF000000), by)!,
    boardDark: Color.lerp(s.boardDark, const Color(0xFF000000), by)!,
  );

  UiSkin _with({
    required Color board,
    required Color boardLight,
    required Color boardDark,
  }) => UiSkin(
    id: id,
    name: name,
    blurb: blurb,
    price: price,
    material: material,
    decor: decor,
    board: board,
    boardLight: boardLight,
    boardDark: boardDark,
    frame: frame,
    frameLight: frameLight,
    frameDark: frameDark,
    trim: trim,
    trimLight: trimLight,
    trimDark: trimDark,
    text: text,
    textDim: textDim,
    title: title,
    inset: inset,
    backdropTop: backdropTop,
    backdropBottom: backdropBottom,
    glow: glow,
    leaf: leaf,
  );
}
