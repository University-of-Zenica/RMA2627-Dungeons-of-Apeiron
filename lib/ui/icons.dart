import 'dart:math' as math;
import 'dart:ui';

import 'grad.dart';
import 'pixel.dart';

/// Painted icons in the interface's illustrated style: gradients, a dark ink
/// outline and a soft shadow. Every icon is drawn in a 100 x 100 box.
enum UiIcon {
  coin,
  coins,
  aperon,
  aperonPile,
  pouch,
  chest,
  trophy,
  torches,
  profile,
  door,
  envelope,
  padlock,
  key,
  swords,
  heart,
  mana,
  sword,
  shield,
  towerShield,
  bow,
  staff,
  holyCross,
  skull,
  scroll,
  hourglass,
  backpack,
  banner,
  crown,
  helmet,
  anvil,
  dye,
  palette,
  card,
  ledger,
  plus,
  trash,
  check,
  close,
  back,
  logout,
  info,
  boot,
  star,
  party,
  globe,
  flag,
  bolt,
  wind,
  fire,
  person,
  play,
  medal,
  gear,
  lute,
  horn,
}

abstract final class UiIcons {
  static const _ink = Color(0xFF1C120A);
  static const _white = Color(0xFFFFFFFF);
  static const _black = Color(0xFF000000);

  static const gold = [Color(0xFFFFF0A0), Color(0xFFF2B93B), Color(0xFF9A5E12)];
  static const silver = [
    Color(0xFFFFFFFF),
    Color(0xFFBFC6CE),
    Color(0xFF5E6670),
  ];
  static const bronze = [
    Color(0xFFFFD2A0),
    Color(0xFFC07A3A),
    Color(0xFF6A3814),
  ];
  static const wood = [Color(0xFFB07A44), Color(0xFF7A4A24), Color(0xFF3E220E)];
  static const leather = [
    Color(0xFFC08A50),
    Color(0xFF8A5528),
    Color(0xFF4A2810),
  ];
  static const stone = [
    Color(0xFFCFC8BC),
    Color(0xFF8E877C),
    Color(0xFF4E4840),
  ];
  static const crystal = [
    Color(0xFFE6FBFF),
    Color(0xFF6FD3F5),
    Color(0xFF6A3FD0),
  ];
  static const red = [Color(0xFFFF9A8A), Color(0xFFD8302A), Color(0xFF6A0E0E)];
  static const blue = [Color(0xFFA8DCFF), Color(0xFF3A7FE0), Color(0xFF14306E)];
  static const green = [
    Color(0xFFC8F0A0),
    Color(0xFF5FA236),
    Color(0xFF1E4A14),
  ];
  static const parchment = [
    Color(0xFFFFF6DC),
    Color(0xFFE9D3A0),
    Color(0xFFB08E52),
  ];
  static const bone = [Color(0xFFFFFFF4), Color(0xFFE2D8C0), Color(0xFF8E826A)];

  /// Pixel-art icons dropped in from `assets/images/gen/icons/<name>.png`
  /// (see docs/SPRITE_LIST.md); they replace the drawn icon of that name.
  static final overrides = <UiIcon, Image>{};

  /// Grid the drawn icons are baked onto, in pixels per side.
  static const grid = 16;

  static final _baked = <(UiIcon, int?), Image>{};
  static final _blit = Paint()..filterQuality = FilterQuality.none;

  /// Draws [icon] into [r] as pixel art: the drawing is baked onto a
  /// [grid] x [grid] image with hard edges and a solid dark outline, then
  /// scaled up without smoothing, like the dungeon's sprites.
  /// [tint] colours the dye bottle and the banner.
  static void paint(Canvas c, UiIcon icon, Rect r, {Color? tint}) {
    if (!Pixelated.enabled) return paintVector(c, icon, r, tint: tint);
    final image =
        overrides[icon] ??
        (_baked[(icon, tint?.toARGB32())] ??= _bake(icon, tint));
    c.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      r,
      _blit,
    );
  }

  static Image _bake(UiIcon icon, Color? tint) {
    const n = grid;
    var rec = PictureRecorder();
    paintVector(
      Canvas(rec),
      icon,
      const Rect.fromLTWH(1, 1, n - 2.0, n - 2.0),
      tint: tint,
    );
    final soft = rec.endRecording().toImageSync(n, n);
    // Pixels are either solid or empty: alpha is pushed to 0 or 1.
    final hard = Paint()
      ..colorFilter = const ColorFilter.matrix([
        1, 0, 0, 0, 0, //
        0, 1, 0, 0, 0, //
        0, 0, 1, 0, 0, //
        0, 0, 0, 12, -5.5 * 255,
      ]);
    final ink = Paint()
      ..colorFilter = const ColorFilter.mode(
        Color(0xFF140C08),
        BlendMode.srcIn,
      );
    rec = PictureRecorder();
    final c = Canvas(rec);
    for (final o in const [
      Offset(1, 0),
      Offset(-1, 0),
      Offset(0, 1),
      Offset(0, -1),
    ]) {
      c
        ..saveLayer(null, ink)
        ..drawImage(soft, o, hard)
        ..restore();
    }
    c.drawImage(soft, Offset.zero, hard);
    final image = rec.endRecording().toImageSync(n, n);
    soft.dispose();
    return image;
  }

  /// The smooth drawing behind the pixel icon, in a 100 x 100 box.
  static void paintVector(Canvas c, UiIcon icon, Rect r, {Color? tint}) {
    c.save();
    c.translate(r.left, r.top);
    c.scale(r.width / 100, r.height / 100);
    switch (icon) {
      case UiIcon.coin:
        _coin(c, const Offset(50, 50), 40);
      case UiIcon.coins:
        _coins(c);
      case UiIcon.aperon:
        _crystal(c, const Offset(50, 52), 1);
      case UiIcon.aperonPile:
        _crystal(c, const Offset(30, 64), .62);
        _crystal(c, const Offset(72, 62), .66);
        _crystal(c, const Offset(50, 48), .9);
      case UiIcon.pouch:
        _pouch(c);
      case UiIcon.chest:
        _chest(c);
      case UiIcon.trophy:
        _trophy(c);
      case UiIcon.torches:
        _torches(c);
      case UiIcon.profile:
        _sword(c, const Offset(20, 86), -math.pi / 4, 80);
        _sword(c, const Offset(80, 86), -3 * math.pi / 4, 80);
        _shield(c, const Offset(50, 52), 60, red);
      case UiIcon.door:
        _door(c);
      case UiIcon.envelope:
        _envelope(c);
      case UiIcon.padlock:
        _padlock(c);
      case UiIcon.key:
        _key(c);
      case UiIcon.swords:
        _sword(c, const Offset(18, 84), -math.pi / 4, 86);
        _sword(c, const Offset(82, 84), -3 * math.pi / 4, 86);
      case UiIcon.heart:
        _heart(c);
      case UiIcon.mana:
        _drop(c, blue);
      case UiIcon.sword:
        _sword(c, const Offset(18, 84), -math.pi / 4, 92);
      case UiIcon.shield:
        _shield(c, const Offset(50, 50), 80, blue);
      case UiIcon.towerShield:
        _towerShield(c);
      case UiIcon.bow:
        _bow(c);
      case UiIcon.staff:
        _staff(c);
      case UiIcon.holyCross:
        _cross(c);
      case UiIcon.skull:
        _skull(c);
      case UiIcon.scroll:
        _scroll(c);
      case UiIcon.hourglass:
        _hourglass(c);
      case UiIcon.backpack:
        _backpack(c);
      case UiIcon.banner:
        _banner(c, tint ?? const Color(0xFF8E2F2F));
      case UiIcon.crown:
        _crown(c);
      case UiIcon.helmet:
        _helmet(c);
      case UiIcon.anvil:
        _anvil(c);
      case UiIcon.dye:
        _dye(c, tint ?? const Color(0xFF8E2F2F));
      case UiIcon.palette:
        _palette(c);
      case UiIcon.card:
        _card(c);
      case UiIcon.ledger:
        _ledger(c);
      case UiIcon.plus:
        _plus(c);
      case UiIcon.trash:
        _trash(c);
      case UiIcon.check:
        _check(c);
      case UiIcon.close:
        _close(c);
      case UiIcon.back:
        _back(c);
      case UiIcon.logout:
        _logout(c);
      case UiIcon.info:
        _info(c);
      case UiIcon.boot:
        _boot(c);
      case UiIcon.star:
        _star(c, const Offset(50, 52), 44, gold);
      case UiIcon.party:
        _party(c);
      case UiIcon.globe:
        _globe(c);
      case UiIcon.flag:
        _flag(c, tint ?? const Color(0xFF2F5E8E));
      case UiIcon.bolt:
        _bolt(c);
      case UiIcon.wind:
        _wind(c);
      case UiIcon.fire:
        _fire(c, const Offset(50, 88), 1);
      case UiIcon.person:
        _person(c, const Offset(50, 50), 1, silver);
      case UiIcon.play:
        _play(c);
      case UiIcon.medal:
        _medal(c);
      case UiIcon.gear:
        _gear(c);
      case UiIcon.lute:
        _lute(c);
      case UiIcon.horn:
        _horn(c);
    }
    c.restore();
  }

  // ----------------------------------------------------------------- helpers

  static Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  /// Shadow, gradient body and ink outline.
  static void _body(
    Canvas c,
    Path p,
    List<Color> g, {
    double line = 4,
    bool shadow = true,
    Offset from = const Offset(15, 5),
    Offset to = const Offset(85, 95),
  }) {
    if (shadow) {
      c.drawPath(
        p.shift(const Offset(2.5, 4)),
        Paint()..color = _black.withValues(alpha: .35),
      );
    }
    if (line > 0) {
      c.drawPath(
        p,
        Paint()
          ..color = _ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = line
          ..strokeJoin = StrokeJoin.round,
      );
    }
    c.drawPath(p, Paint()..shader = uiLinear(from, to, g, const [0, .45, 1]));
  }

  static void _shine(Canvas c, Path p, [double a = .4]) =>
      c.drawPath(p, Paint()..color = _white.withValues(alpha: a));

  static Paint _line(Color col, double w) => Paint()
    ..color = col
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static Path _circle(Offset o, double r) =>
      Path()..addOval(Rect.fromCircle(center: o, radius: r));

  static Path _rrect(Rect r, double radius) =>
      Path()..addRRect(RRect.fromRectAndRadius(r, Radius.circular(radius)));

  static Path _poly(List<Offset> pts) => Path()..addPolygon(pts, true);

  static List<Color> _tones(Color base) => [
    _mix(base, _white, .45),
    base,
    _mix(base, _black, .5),
  ];

  // ------------------------------------------------------------------- icons

  static void _coin(Canvas c, Offset o, double r) {
    _body(c, _circle(o, r), gold, from: o - Offset(r, r), to: o + Offset(r, r));
    c.drawCircle(o, r * .74, _line(const Color(0xFF9A5E12), r * .08));
    c.drawCircle(
      o,
      r * .7,
      _line(const Color(0xFFFFF0A0).withValues(alpha: .6), r * .04),
    );
    // Embossed star.
    _star(c, o, r * .42, const [
      Color(0xFFFFF6C0),
      Color(0xFFE8A82A),
      Color(0xFFA0650F),
    ], line: r * .05);
    _shine(
      c,
      Path()..addOval(
        Rect.fromCenter(
          center: o - Offset(r * .35, r * .45),
          width: r * .45,
          height: r * .22,
        ),
      ),
      .45,
    );
  }

  static void _coins(Canvas c) {
    for (var i = 0; i < 4; i++) {
      final y = 82.0 - i * 10;
      final p = Path()
        ..addOval(
          Rect.fromCenter(center: Offset(38, y), width: 56, height: 22),
        );
      _body(
        c,
        p,
        gold,
        line: 3.5,
        from: Offset(10, y - 10),
        to: Offset(66, y + 10),
      );
      c.drawOval(
        Rect.fromCenter(center: Offset(38, y - 1), width: 40, height: 13),
        _line(const Color(0xFF9A5E12), 2),
      );
    }
    _coin(c, const Offset(70, 50), 26);
  }

  static void _crystal(Canvas c, Offset o, double k) {
    final top = o + Offset(0, -42 * k), bottom = o + Offset(0, 40 * k);
    final l = o + Offset(-26 * k, -12 * k), r = o + Offset(26 * k, -12 * k);
    final ll = o + Offset(-22 * k, 16 * k), rr = o + Offset(22 * k, 16 * k);
    final outline = _poly([top, r, rr, bottom, ll, l]);
    // Glow.
    c.drawCircle(
      o,
      46 * k,
      Paint()
        ..shader = uiRadial(o, 46 * k, [
          const Color(0xFF8FE3FF).withValues(alpha: .55),
          const Color(0xFF8FE3FF).withValues(alpha: 0),
        ]),
    );
    _body(c, outline, crystal, line: 4 * k + 1, from: top, to: bottom);
    // Facets.
    final mid = o + Offset(0, -4 * k);
    c.drawPath(
      _poly([top, l, mid]),
      Paint()..color = _white.withValues(alpha: .5),
    );
    c.drawPath(
      _poly([top, r, mid]),
      Paint()..color = const Color(0xFFB8F0FF).withValues(alpha: .35),
    );
    c.drawPath(
      _poly([mid, rr, bottom]),
      Paint()..color = const Color(0xFF3A1E8A).withValues(alpha: .45),
    );
    c.drawPath(
      _poly([mid, ll, bottom]),
      Paint()..color = const Color(0xFF5A8AF0).withValues(alpha: .3),
    );
    for (final p in [l, r, ll, rr, top, bottom]) {
      c.drawLine(
        mid,
        p,
        _line(const Color(0xFF2A1A6A).withValues(alpha: .45), 1.4 * k + .4),
      );
    }
    // Sparkle.
    final s = o + Offset(-12 * k, -22 * k);
    c.drawLine(
      s - Offset(0, 7 * k),
      s + Offset(0, 7 * k),
      _line(_white, 2 * k),
    );
    c.drawLine(
      s - Offset(7 * k, 0),
      s + Offset(7 * k, 0),
      _line(_white, 2 * k),
    );
  }

  static void _pouch(Canvas c) {
    final bag = Path()
      ..moveTo(36, 30)
      ..quadraticBezierTo(10, 52, 16, 76)
      ..quadraticBezierTo(22, 94, 50, 94)
      ..quadraticBezierTo(78, 94, 84, 76)
      ..quadraticBezierTo(90, 52, 64, 30)
      ..close();
    _body(c, bag, leather);
    final neck = Path()
      ..moveTo(34, 30)
      ..lineTo(28, 12)
      ..quadraticBezierTo(50, 20, 72, 12)
      ..lineTo(66, 30)
      ..close();
    _body(c, neck, leather, shadow: false);
    c.drawLine(
      const Offset(32, 30),
      const Offset(68, 30),
      _line(const Color(0xFFE8B040), 6),
    );
    c.drawLine(const Offset(32, 30), const Offset(68, 30), _line(_ink, 1.2));
    _coin(c, const Offset(66, 74), 15);
    _coin(c, const Offset(80, 82), 12);
    _shine(c, Path()..addOval(const Rect.fromLTWH(26, 48, 10, 22)), .25);
  }

  static void _chest(Canvas c) {
    final lid = Path()
      ..moveTo(10, 46)
      ..lineTo(10, 34)
      ..quadraticBezierTo(50, 4, 90, 34)
      ..lineTo(90, 46)
      ..close();
    final box = _rrect(const Rect.fromLTWH(10, 44, 80, 44), 4);
    _body(c, box, wood);
    _body(c, lid, wood);
    for (final x in [22.0, 78.0]) {
      c.drawRect(
        Rect.fromLTWH(x - 5, 22, 10, 66),
        Paint()
          ..shader = uiLinear(
            const Offset(0, 20),
            const Offset(0, 90),
            gold,
            const [0, .45, 1],
          ),
      );
      c.drawRect(Rect.fromLTWH(x - 5, 22, 10, 66), _line(_ink, 2));
    }
    _body(
      c,
      _rrect(const Rect.fromLTWH(42, 40, 16, 20), 3),
      gold,
      line: 2.5,
      shadow: false,
    );
    c.drawCircle(const Offset(50, 48), 3, Paint()..color = _ink);
  }

  static void _trophy(Canvas c) {
    final cup = Path()
      ..moveTo(24, 12)
      ..lineTo(76, 12)
      ..quadraticBezierTo(76, 56, 50, 62)
      ..quadraticBezierTo(24, 56, 24, 12)
      ..close();
    for (final side in [-1.0, 1.0]) {
      c.drawArc(
        Rect.fromCenter(
          center: Offset(50 + side * 28, 30),
          width: 26,
          height: 30,
        ),
        side < 0 ? math.pi / 2 : -math.pi / 2,
        math.pi,
        false,
        _line(_ink, 9),
      );
      c.drawArc(
        Rect.fromCenter(
          center: Offset(50 + side * 28, 30),
          width: 26,
          height: 30,
        ),
        side < 0 ? math.pi / 2 : -math.pi / 2,
        math.pi,
        false,
        _line(const Color(0xFFE0A030), 5),
      );
    }
    _body(c, cup, gold);
    _body(c, _rrect(const Rect.fromLTWH(44, 60, 12, 14), 2), gold, line: 3);
    _body(c, _rrect(const Rect.fromLTWH(28, 74, 44, 14), 3), gold);
    _star(c, const Offset(50, 32), 12, const [
      Color(0xFFFFFFFF),
      Color(0xFFFFE070),
      Color(0xFFB07010),
    ], line: 2);
    _shine(c, Path()..addRect(const Rect.fromLTWH(32, 16, 6, 26)), .35);
  }

  static void _torch(Canvas c, Offset base, double angle) {
    c.save();
    c.translate(base.dx, base.dy);
    c.rotate(angle);
    _body(c, _rrect(const Rect.fromLTWH(-5, -60, 10, 60), 3), wood, line: 3);
    _body(c, _rrect(const Rect.fromLTWH(-9, -66, 18, 10), 2), silver, line: 3);
    c.restore();
    final tip = base + Offset(math.sin(angle) * 66, -math.cos(angle) * 66);
    _fire(c, tip + const Offset(0, 4), .42);
  }

  static void _torches(Canvas c) {
    _torch(c, const Offset(24, 94), .55);
    _torch(c, const Offset(76, 94), -.55);
  }

  static void _shield(Canvas c, Offset o, double size, List<Color> field) {
    final w = size * .44, h = size * .5;
    Path shape(double i) => Path()
      ..moveTo(o.dx - w + i, o.dy - h * .8 + i)
      ..quadraticBezierTo(
        o.dx,
        o.dy - h * 1.1 + i,
        o.dx + w - i,
        o.dy - h * .8 + i,
      )
      ..lineTo(o.dx + w - i, o.dy - h * .05)
      ..quadraticBezierTo(
        o.dx + w * .85 - i,
        o.dy + h * .7 - i,
        o.dx,
        o.dy + h - i * 1.3,
      )
      ..quadraticBezierTo(
        o.dx - w * .85 + i,
        o.dy + h * .7 - i,
        o.dx - w + i,
        o.dy - h * .05,
      )
      ..close();
    _body(c, shape(0), gold, from: o - Offset(w, h), to: o + Offset(w, h));
    _body(
      c,
      shape(size * .1),
      field,
      line: 2,
      shadow: false,
      from: o - Offset(w, h),
      to: o + Offset(w, h),
    );
    c.drawLine(
      o - Offset(0, h * .75),
      o + Offset(0, h * .75),
      _line(const Color(0xFFFFE08A), size * .07),
    );
    c.drawLine(
      o - Offset(w * .7, h * .2),
      o + Offset(w * .7, -h * .2),
      _line(const Color(0xFFFFE08A), size * .07),
    );
  }

  static void _sword(Canvas c, Offset hilt, double angle, double len) {
    c.save();
    c.translate(hilt.dx, hilt.dy);
    c.rotate(angle);
    final w = len * .075;
    final blade = _poly([
      Offset(len * .2, -w),
      Offset(len * .88, -w),
      Offset(len, 0),
      Offset(len * .88, w),
      Offset(len * .2, w),
    ]);
    _body(c, blade, silver, line: 3, from: Offset(0, -w), to: Offset(0, w));
    c.drawLine(
      Offset(len * .22, 0),
      Offset(len * .9, 0),
      _line(const Color(0xFF6C737C), 1.5),
    );
    _body(
      c,
      _rrect(
        Rect.fromCenter(
          center: Offset(len * .18, 0),
          width: len * .07,
          height: w * 5.5,
        ),
        3,
      ),
      gold,
      line: 2.5,
      shadow: false,
    );
    _body(
      c,
      _rrect(Rect.fromLTWH(-len * .02, -w * .8, len * .17, w * 1.6), 2),
      leather,
      line: 2.5,
      shadow: false,
    );
    _body(
      c,
      _circle(Offset(-len * .04, 0), w * 1.3),
      gold,
      line: 2.5,
      shadow: false,
    );
    c.restore();
  }

  static void _door(Canvas c) {
    final arch = Path()
      ..moveTo(18, 92)
      ..lineTo(18, 40)
      ..arcToPoint(const Offset(82, 40), radius: const Radius.circular(32))
      ..lineTo(82, 92)
      ..close();
    _body(c, arch, stone);
    // Stones of the arch.
    for (var i = 0; i <= 6; i++) {
      final a = math.pi + i * math.pi / 6;
      c.drawLine(
        Offset(50 + math.cos(a) * 22, 40 + math.sin(a) * 22),
        Offset(50 + math.cos(a) * 32, 40 + math.sin(a) * 32),
        _line(_ink, 2),
      );
    }
    for (final y in [52.0, 66.0, 80.0]) {
      c.drawLine(Offset(18, y), Offset(28, y), _line(_ink, 2));
      c.drawLine(Offset(72, y), Offset(82, y), _line(_ink, 2));
    }
    final door = Path()
      ..moveTo(28, 92)
      ..lineTo(28, 42)
      ..arcToPoint(const Offset(72, 42), radius: const Radius.circular(22))
      ..lineTo(72, 92)
      ..close();
    _body(c, door, wood, shadow: false);
    for (final x in [39.0, 50.0, 61.0]) {
      c.drawLine(
        Offset(x, 24),
        Offset(x, 92),
        _line(const Color(0xFF2A160A), 2),
      );
    }
    for (final y in [50.0, 76.0]) {
      c.drawRect(
        Rect.fromLTWH(28, y, 44, 5),
        Paint()..color = const Color(0xFF3A3A40),
      );
      c.drawRect(Rect.fromLTWH(28, y, 44, 5), _line(_ink, 1.5));
    }
    c.drawCircle(
      const Offset(64, 66),
      3.5,
      Paint()..color = const Color(0xFFE8B040),
    );
    c.drawCircle(const Offset(64, 66), 3.5, _line(_ink, 1.5));
  }

  static void _envelope(Canvas c) {
    final body = _rrect(const Rect.fromLTWH(10, 24, 80, 54), 5);
    _body(c, body, parchment);
    c.drawPath(
      Path()
        ..moveTo(12, 28)
        ..lineTo(50, 56)
        ..lineTo(88, 28),
      _line(const Color(0xFF8A6A3A), 3.5),
    );
    c.drawPath(
      Path()
        ..moveTo(12, 76)
        ..lineTo(40, 50)
        ..moveTo(88, 76)
        ..lineTo(60, 50),
      _line(const Color(0xFFB09060), 2.5),
    );
    _body(c, _circle(const Offset(50, 56), 9), red, line: 2.5, shadow: false);
  }

  static void _padlock(Canvas c) {
    c.drawArc(
      const Rect.fromLTWH(28, 12, 44, 50),
      math.pi,
      math.pi,
      false,
      _line(_ink, 14),
    );
    c.drawArc(
      const Rect.fromLTWH(28, 12, 44, 50),
      math.pi,
      math.pi,
      false,
      _line(const Color(0xFFB8BEC6), 8),
    );
    c.drawLine(
      const Offset(28, 37),
      const Offset(28, 46),
      _line(const Color(0xFFB8BEC6), 8),
    );
    c.drawLine(
      const Offset(72, 37),
      const Offset(72, 46),
      _line(const Color(0xFFB8BEC6), 8),
    );
    _body(c, _rrect(const Rect.fromLTWH(18, 44, 64, 46), 7), gold);
    _body(
      c,
      _circle(const Offset(50, 62), 7),
      const [Color(0xFF5A4020), Color(0xFF2A1A08), Color(0xFF000000)],
      line: 0,
      shadow: false,
    );
    c.drawRect(
      const Rect.fromLTWH(47, 64, 6, 14),
      Paint()..color = const Color(0xFF2A1A08),
    );
  }

  static void _key(Canvas c) {
    c.save();
    c.translate(50, 50);
    c.rotate(-math.pi / 4);
    final shaft = _rrect(const Rect.fromLTWH(-8, -5, 52, 10), 3);
    _body(c, shaft, gold, line: 3);
    _body(
      c,
      _rrect(const Rect.fromLTWH(30, 4, 8, 14), 1),
      gold,
      line: 3,
      shadow: false,
    );
    _body(
      c,
      _rrect(const Rect.fromLTWH(18, 4, 7, 10), 1),
      gold,
      line: 3,
      shadow: false,
    );
    final bow = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(Rect.fromCircle(center: const Offset(-22, 0), radius: 18))
      ..addOval(Rect.fromCircle(center: const Offset(-22, 0), radius: 8));
    _body(c, bow, gold, line: 3);
    c.restore();
  }

  static void _heart(Canvas c) {
    final p = Path()
      ..moveTo(50, 88)
      ..cubicTo(10, 62, 6, 36, 20, 22)
      ..cubicTo(32, 10, 46, 16, 50, 30)
      ..cubicTo(54, 16, 68, 10, 80, 22)
      ..cubicTo(94, 36, 90, 62, 50, 88)
      ..close();
    _body(c, p, red);
    _shine(c, Path()..addOval(const Rect.fromLTWH(22, 26, 16, 12)), .55);
  }

  static void _drop(Canvas c, List<Color> g) {
    final p = Path()
      ..moveTo(50, 8)
      ..quadraticBezierTo(82, 50, 80, 64)
      ..arcToPoint(const Offset(20, 64), radius: const Radius.circular(30))
      ..quadraticBezierTo(18, 50, 50, 8)
      ..close();
    _body(c, p, g);
    _shine(c, Path()..addOval(const Rect.fromLTWH(32, 52, 10, 18)), .5);
  }

  static void _towerShield(Canvas c) {
    final p = Path()
      ..moveTo(20, 10)
      ..lineTo(80, 10)
      ..lineTo(80, 70)
      ..quadraticBezierTo(80, 84, 50, 94)
      ..quadraticBezierTo(20, 84, 20, 70)
      ..close();
    _body(c, p, silver);
    final inner = Path()
      ..moveTo(28, 18)
      ..lineTo(72, 18)
      ..lineTo(72, 68)
      ..quadraticBezierTo(72, 79, 50, 86)
      ..quadraticBezierTo(28, 79, 28, 68)
      ..close();
    _body(c, inner, blue, line: 2, shadow: false);
    _body(c, _circle(const Offset(50, 48), 10), gold, line: 2.5, shadow: false);
    for (final o in const [
      Offset(24, 14),
      Offset(76, 14),
      Offset(24, 66),
      Offset(76, 66),
    ]) {
      c.drawCircle(o, 3, Paint()..color = const Color(0xFFE8ECF0));
    }
  }

  static void _bow(Canvas c) {
    final limb = Path()
      ..moveTo(28, 8)
      ..quadraticBezierTo(92, 50, 28, 92);
    c.drawPath(limb, _line(_ink, 12));
    c.drawPath(limb, _line(const Color(0xFF8A5528), 7));
    c.drawPath(limb, _line(const Color(0xFFC08A50), 2.5));
    c.drawLine(
      const Offset(28, 8),
      const Offset(28, 92),
      _line(const Color(0xFFEDE6D0), 2),
    );
    _body(
      c,
      _rrect(const Rect.fromLTWH(54, 42, 10, 16), 2),
      leather,
      line: 2.5,
      shadow: false,
    );
    // Arrow.
    c.drawLine(const Offset(14, 50), const Offset(84, 50), _line(_ink, 6));
    c.drawLine(
      const Offset(14, 50),
      const Offset(84, 50),
      _line(const Color(0xFFB07A44), 3),
    );
    _body(
      c,
      _poly(const [Offset(80, 42), Offset(96, 50), Offset(80, 58)]),
      silver,
      line: 2.5,
      shadow: false,
    );
    _body(
      c,
      _poly(const [
        Offset(10, 42),
        Offset(22, 50),
        Offset(10, 58),
        Offset(16, 50),
      ]),
      red,
      line: 2,
      shadow: false,
    );
  }

  static void _staff(Canvas c) {
    c.drawLine(const Offset(24, 94), const Offset(66, 30), _line(_ink, 11));
    c.drawLine(
      const Offset(24, 94),
      const Offset(66, 30),
      _line(const Color(0xFF7A4A24), 6),
    );
    c.drawLine(
      const Offset(24, 94),
      const Offset(66, 30),
      _line(const Color(0xFFB07A44), 2),
    );
    _body(
      c,
      Path()..addArc(
        Rect.fromCircle(center: const Offset(70, 24), radius: 18),
        0.6,
        5.0,
      ),
      gold,
      line: 3,
      shadow: false,
    );
    final orb = const Offset(70, 24);
    c.drawCircle(
      orb,
      22,
      Paint()
        ..shader = uiRadial(orb, 22, [
          const Color(0xFFFF9A3A).withValues(alpha: .7),
          const Color(0xFFFF9A3A).withValues(alpha: 0),
        ]),
    );
    _body(
      c,
      _circle(orb, 11),
      const [Color(0xFFFFF3B0), Color(0xFFFF8A2A), Color(0xFF9A2A0A)],
      line: 2.5,
      shadow: false,
      from: orb - const Offset(11, 11),
      to: orb + const Offset(11, 11),
    );
  }

  static void _cross(Canvas c) {
    final p = Path()
      ..moveTo(42, 8)
      ..lineTo(58, 8)
      ..lineTo(58, 32)
      ..lineTo(84, 32)
      ..lineTo(84, 48)
      ..lineTo(58, 48)
      ..lineTo(58, 92)
      ..lineTo(42, 92)
      ..lineTo(42, 48)
      ..lineTo(16, 48)
      ..lineTo(16, 32)
      ..lineTo(42, 32)
      ..close();
    c.drawCircle(
      const Offset(50, 40),
      40,
      Paint()
        ..shader = uiRadial(const Offset(50, 40), 40, [
          const Color(0xFFFFF0A0).withValues(alpha: .6),
          const Color(0xFFFFF0A0).withValues(alpha: 0),
        ]),
    );
    _body(c, p, gold);
    _body(c, _circle(const Offset(50, 40), 7), red, line: 2, shadow: false);
  }

  static void _skull(Canvas c) {
    final head = Path()
      ..addOval(const Rect.fromLTWH(16, 8, 68, 64))
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(30, 56, 40, 30),
          const Radius.circular(6),
        ),
      );
    _body(c, head, bone);
    for (final x in [36.0, 64.0]) {
      c.drawOval(
        Rect.fromCenter(center: Offset(x, 44), width: 18, height: 20),
        Paint()..color = const Color(0xFF2A1A10),
      );
    }
    c.drawPath(
      _poly(const [Offset(50, 54), Offset(45, 64), Offset(55, 64)]),
      Paint()..color = const Color(0xFF2A1A10),
    );
    for (final x in [40.0, 50.0, 60.0]) {
      c.drawLine(
        Offset(x, 72),
        Offset(x, 86),
        _line(const Color(0xFF6A5E48), 2),
      );
    }
  }

  static void _scroll(Canvas c) {
    _body(c, _rrect(const Rect.fromLTWH(20, 16, 60, 70), 2), parchment);
    for (final y in [16.0, 86.0]) {
      _body(
        c,
        _rrect(
          Rect.fromCenter(center: Offset(50, y), width: 76, height: 12),
          6,
        ),
        wood,
        line: 3,
        shadow: false,
      );
    }
    for (var y = 30.0; y < 76; y += 10) {
      c.drawLine(
        Offset(30, y),
        Offset(y > 60 ? 56 : 70, y),
        _line(const Color(0xFF8A6A3A), 2.5),
      );
    }
  }

  static void _hourglass(Canvas c) {
    final glass = Path()
      ..moveTo(26, 16)
      ..lineTo(74, 16)
      ..quadraticBezierTo(72, 40, 54, 50)
      ..quadraticBezierTo(72, 60, 74, 84)
      ..lineTo(26, 84)
      ..quadraticBezierTo(28, 60, 46, 50)
      ..quadraticBezierTo(28, 40, 26, 16)
      ..close();
    _body(c, glass, const [
      Color(0xFFFFFFFF),
      Color(0xFFCCE8F0),
      Color(0xFF7AA0B0),
    ]);
    c.drawPath(
      _poly(const [Offset(32, 78), Offset(68, 78), Offset(50, 62)]),
      Paint()..color = const Color(0xFFE8B040),
    );
    c.drawPath(
      _poly(const [Offset(38, 28), Offset(62, 28), Offset(50, 42)]),
      Paint()..color = const Color(0xFFE8B040),
    );
    for (final y in [12.0, 88.0]) {
      _body(
        c,
        _rrect(
          Rect.fromCenter(center: Offset(50, y), width: 64, height: 10),
          3,
        ),
        wood,
        line: 3,
        shadow: false,
      );
    }
  }

  static void _backpack(Canvas c) {
    c.drawArc(
      const Rect.fromLTWH(34, 6, 32, 26),
      math.pi,
      math.pi,
      false,
      _line(_ink, 9),
    );
    c.drawArc(
      const Rect.fromLTWH(34, 6, 32, 26),
      math.pi,
      math.pi,
      false,
      _line(const Color(0xFF8A5528), 5),
    );
    _body(c, _rrect(const Rect.fromLTWH(18, 18, 64, 74), 16), leather);
    _body(c, _rrect(const Rect.fromLTWH(18, 18, 64, 34), 16), const [
      Color(0xFFD09A60),
      Color(0xFF9A6534),
      Color(0xFF5A3418),
    ], shadow: false);
    _body(
      c,
      _rrect(const Rect.fromLTWH(28, 60, 44, 24), 5),
      leather,
      line: 3,
      shadow: false,
    );
    _body(
      c,
      _rrect(const Rect.fromLTWH(44, 44, 12, 14), 2),
      gold,
      line: 2.5,
      shadow: false,
    );
  }

  static void _banner(Canvas c, Color tone) {
    c.drawLine(const Offset(18, 8), const Offset(82, 8), _line(_ink, 9));
    c.drawLine(
      const Offset(18, 8),
      const Offset(82, 8),
      _line(const Color(0xFFB07A44), 5),
    );
    final cloth = _poly(const [
      Offset(24, 10),
      Offset(76, 10),
      Offset(76, 90),
      Offset(50, 74),
      Offset(24, 90),
    ]);
    _body(c, cloth, _tones(tone));
    _shield(c, const Offset(50, 40), 34, gold);
    c.drawLine(
      const Offset(28, 14),
      const Offset(28, 82),
      _line(const Color(0xFFE8B040), 2.5),
    );
    c.drawLine(
      const Offset(72, 14),
      const Offset(72, 82),
      _line(const Color(0xFFE8B040), 2.5),
    );
  }

  static void _crown(Canvas c) {
    final p = _poly(const [
      Offset(12, 78),
      Offset(10, 28),
      Offset(30, 50),
      Offset(50, 18),
      Offset(70, 50),
      Offset(90, 28),
      Offset(88, 78),
    ]);
    _body(c, p, gold);
    _body(
      c,
      _rrect(const Rect.fromLTWH(10, 72, 80, 14), 3),
      gold,
      shadow: false,
    );
    for (final (o, g) in [
      (const Offset(50, 60), red),
      (const Offset(28, 64), blue),
      (const Offset(72, 64), green),
    ]) {
      _body(
        c,
        _circle(o, 6),
        g,
        line: 2,
        shadow: false,
        from: o - const Offset(6, 6),
        to: o + const Offset(6, 6),
      );
    }
    for (final o in const [Offset(10, 26), Offset(50, 16), Offset(90, 26)]) {
      _body(c, _circle(o, 5), gold, line: 2, shadow: false);
    }
  }

  static void _helmet(Canvas c) {
    final p = Path()
      ..moveTo(18, 88)
      ..lineTo(18, 48)
      ..quadraticBezierTo(18, 12, 50, 10)
      ..quadraticBezierTo(82, 12, 82, 48)
      ..lineTo(82, 88)
      ..close();
    _body(c, p, silver);
    c.drawRect(
      const Rect.fromLTWH(22, 46, 56, 8),
      Paint()..color = const Color(0xFF1A1A1E),
    );
    c.drawRect(
      const Rect.fromLTWH(46, 54, 8, 24),
      Paint()..color = const Color(0xFF1A1A1E),
    );
    c.drawLine(
      const Offset(50, 12),
      const Offset(50, 44),
      _line(const Color(0xFFE8B040), 5),
    );
    final plume = Path()
      ..moveTo(50, 12)
      ..quadraticBezierTo(70, -4, 92, 10)
      ..quadraticBezierTo(72, 6, 56, 18)
      ..close();
    _body(c, plume, red, line: 2.5, shadow: false);
  }

  static void _anvil(Canvas c) {
    final p = Path()
      ..moveTo(8, 32)
      ..lineTo(80, 32)
      ..quadraticBezierTo(96, 32, 96, 26)
      ..lineTo(96, 44)
      ..quadraticBezierTo(80, 48, 70, 52)
      ..lineTo(66, 70)
      ..lineTo(80, 86)
      ..lineTo(20, 86)
      ..lineTo(34, 70)
      ..lineTo(30, 52)
      ..quadraticBezierTo(14, 48, 8, 32)
      ..close();
    _body(c, p, const [
      Color(0xFFB8BEC6),
      Color(0xFF5E6670),
      Color(0xFF22262C),
    ]);
    _shine(c, _rrect(const Rect.fromLTWH(14, 33, 70, 4), 2), .5);
    // Hammer resting on it.
    c.save();
    c.translate(56, 22);
    c.rotate(-.5);
    _body(
      c,
      _rrect(const Rect.fromLTWH(-2, -4, 34, 7), 2),
      wood,
      line: 2.5,
      shadow: false,
    );
    _body(
      c,
      _rrect(const Rect.fromLTWH(-12, -12, 14, 22), 2),
      silver,
      line: 2.5,
      shadow: false,
    );
    c.restore();
  }

  static void _dye(Canvas c, Color tone) {
    final bottle = Path()
      ..moveTo(40, 30)
      ..lineTo(40, 40)
      ..quadraticBezierTo(16, 50, 18, 72)
      ..quadraticBezierTo(22, 94, 50, 94)
      ..quadraticBezierTo(78, 94, 82, 72)
      ..quadraticBezierTo(84, 50, 60, 40)
      ..lineTo(60, 30)
      ..close();
    _body(c, bottle, const [
      Color(0xFFFFFFFF),
      Color(0xFFD8E8F0),
      Color(0xFF8AA0B0),
    ]);
    final liquid = Path()
      ..moveTo(21, 64)
      ..quadraticBezierTo(50, 56, 79, 64)
      ..quadraticBezierTo(80, 92, 50, 91)
      ..quadraticBezierTo(20, 92, 21, 64)
      ..close();
    c.drawPath(
      liquid,
      Paint()
        ..shader = uiLinear(
          const Offset(0, 56),
          const Offset(0, 92),
          _tones(tone),
          const [0, .45, 1],
        ),
    );
    _shine(c, Path()..addOval(const Rect.fromLTWH(28, 50, 9, 22)), .55);
    _body(
      c,
      _rrect(const Rect.fromLTWH(36, 16, 28, 16), 4),
      wood,
      line: 3,
      shadow: false,
    );
  }

  static void _palette(Canvas c) {
    final p = Path()
      ..fillType = PathFillType.evenOdd
      ..addOval(const Rect.fromLTWH(8, 16, 84, 70))
      ..addOval(const Rect.fromLTWH(58, 56, 16, 14));
    _body(c, p, wood);
    for (final (o, col) in [
      (const Offset(30, 36), const Color(0xFFD8302A)),
      (const Offset(50, 28), const Color(0xFFF2B93B)),
      (const Offset(70, 36), const Color(0xFF3A7FE0)),
      (const Offset(26, 58), const Color(0xFF5FA236)),
      (const Offset(42, 70), const Color(0xFFF2F0E8)),
    ]) {
      _body(
        c,
        _circle(o, 7.5),
        _tones(col),
        line: 2,
        shadow: false,
        from: o - const Offset(7, 7),
        to: o + const Offset(7, 7),
      );
    }
  }

  static void _card(Canvas c) {
    _body(c, _rrect(const Rect.fromLTWH(8, 22, 84, 58), 7), const [
      Color(0xFF6A8AD0),
      Color(0xFF2A4A9A),
      Color(0xFF10204A),
    ]);
    c.drawRect(
      const Rect.fromLTWH(10, 34, 80, 10),
      Paint()..color = const Color(0xFF10141E),
    );
    _body(
      c,
      _rrect(const Rect.fromLTWH(18, 50, 16, 12), 2),
      gold,
      line: 1.5,
      shadow: false,
    );
    c.drawLine(
      const Offset(42, 66),
      const Offset(80, 66),
      _line(const Color(0xFFDDE6F5), 3),
    );
  }

  static void _ledger(Canvas c) {
    _body(c, _rrect(const Rect.fromLTWH(18, 10, 64, 82), 4), const [
      Color(0xFFB04A3A),
      Color(0xFF7A2418),
      Color(0xFF3A0E08),
    ]);
    _body(
      c,
      _rrect(const Rect.fromLTWH(26, 18, 52, 66), 2),
      parchment,
      line: 2,
      shadow: false,
    );
    c.drawLine(
      const Offset(18, 10),
      const Offset(18, 92),
      _line(const Color(0xFFE8B040), 4),
    );
    for (var y = 30.0; y < 80; y += 10) {
      c.drawLine(
        Offset(32, y),
        Offset(72, y),
        _line(const Color(0xFF8A6A3A), 2),
      );
    }
    _coin(c, const Offset(72, 76), 12);
  }

  static void _plus(Canvas c) {
    final p = _poly(const [
      Offset(40, 10),
      Offset(60, 10),
      Offset(60, 40),
      Offset(90, 40),
      Offset(90, 60),
      Offset(60, 60),
      Offset(60, 90),
      Offset(40, 90),
      Offset(40, 60),
      Offset(10, 60),
      Offset(10, 40),
      Offset(40, 40),
    ]);
    _body(c, p, gold);
  }

  static void _trash(Canvas c) {
    _body(
      c,
      _poly(const [
        Offset(22, 28),
        Offset(78, 28),
        Offset(72, 92),
        Offset(28, 92),
      ]),
      stone,
    );
    _body(
      c,
      _rrect(const Rect.fromLTWH(14, 18, 72, 12), 3),
      stone,
      shadow: false,
    );
    _body(
      c,
      _rrect(const Rect.fromLTWH(40, 8, 20, 12), 3),
      stone,
      shadow: false,
    );
    for (final x in [38.0, 50.0, 62.0]) {
      c.drawLine(
        Offset(x, 40),
        Offset(x, 82),
        _line(const Color(0xFF3E3830), 3.5),
      );
    }
  }

  static void _check(Canvas c) {
    final p = Path()
      ..moveTo(12, 52)
      ..lineTo(38, 78)
      ..lineTo(88, 22);
    c.drawPath(
      p.shift(const Offset(2, 4)),
      _line(_black.withValues(alpha: .35), 16),
    );
    c.drawPath(p, _line(_ink, 18));
    c.drawPath(p, _line(const Color(0xFFF2C24A), 10));
    c.drawPath(p, _line(const Color(0xFFFFF0A0), 3));
  }

  static void _close(Canvas c) {
    for (final p in [
      Path()
        ..moveTo(22, 22)
        ..lineTo(78, 78),
      Path()
        ..moveTo(78, 22)
        ..lineTo(22, 78),
    ]) {
      c.drawPath(p, _line(_ink, 17));
      c.drawPath(p, _line(const Color(0xFFF2D7A0), 9));
    }
  }

  static void _back(Canvas c) {
    final p = Path()
      ..moveTo(62, 16)
      ..lineTo(30, 50)
      ..lineTo(62, 84);
    c.drawPath(p, _line(_ink, 18));
    c.drawPath(p, _line(const Color(0xFFF2D7A0), 10));
  }

  static void _logout(Canvas c) {
    _body(c, _rrect(const Rect.fromLTWH(14, 10, 44, 80), 3), wood);
    c.drawCircle(
      const Offset(48, 52),
      3.5,
      Paint()..color = const Color(0xFFE8B040),
    );
    final arrow = _poly(const [
      Offset(54, 42),
      Offset(72, 42),
      Offset(72, 30),
      Offset(94, 50),
      Offset(72, 70),
      Offset(72, 58),
      Offset(54, 58),
    ]);
    _body(c, arrow, gold, line: 3.5);
  }

  static void _info(Canvas c) {
    _body(c, _circle(const Offset(50, 50), 40), blue);
    c.drawCircle(const Offset(50, 30), 6, Paint()..color = _white);
    c.drawLine(const Offset(50, 44), const Offset(50, 74), _line(_white, 10));
  }

  static void _boot(Canvas c) {
    final p = Path()
      ..moveTo(30, 10)
      ..lineTo(60, 10)
      ..lineTo(60, 58)
      ..quadraticBezierTo(90, 62, 92, 82)
      ..lineTo(92, 90)
      ..lineTo(22, 90)
      ..lineTo(26, 60)
      ..close();
    _body(c, p, leather);
    c.drawRect(
      const Rect.fromLTWH(28, 16, 34, 9),
      Paint()..color = const Color(0xFFE8B040),
    );
    // Wings for speed.
    final wing = Path()
      ..moveTo(28, 40)
      ..quadraticBezierTo(2, 24, 4, 12)
      ..quadraticBezierTo(16, 26, 30, 28)
      ..close();
    _body(
      c,
      wing,
      const [Color(0xFFFFFFFF), Color(0xFFE0E6F0), Color(0xFF8A96AA)],
      line: 2.5,
      shadow: false,
    );
  }

  static void _star(
    Canvas c,
    Offset o,
    double r,
    List<Color> g, {
    double line = 4,
  }) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final d = i.isEven ? r : r * .45;
      final q = o + Offset(math.cos(a) * d, math.sin(a) * d);
      i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    p.close();
    _body(c, p, g, line: line, from: o - Offset(r, r), to: o + Offset(r, r));
  }

  static void _person(Canvas c, Offset o, double k, List<Color> g) {
    _body(
      c,
      _circle(o + Offset(0, -18 * k), 16 * k),
      g,
      line: 3,
      from: o - Offset(16 * k, 34 * k),
      to: o,
    );
    final body = Path()
      ..moveTo(o.dx - 30 * k, o.dy + 38 * k)
      ..quadraticBezierTo(o.dx - 30 * k, o.dy + 2 * k, o.dx, o.dy + 2 * k)
      ..quadraticBezierTo(
        o.dx + 30 * k,
        o.dy + 2 * k,
        o.dx + 30 * k,
        o.dy + 38 * k,
      )
      ..close();
    _body(c, body, g, line: 3, from: o, to: o + Offset(0, 38 * k));
  }

  static void _party(Canvas c) {
    _person(c, const Offset(26, 50), .62, bronze);
    _person(c, const Offset(74, 50), .62, bronze);
    _person(c, const Offset(50, 46), .8, gold);
  }

  static void _globe(Canvas c) {
    _body(c, _circle(const Offset(50, 50), 40), blue);
    final land = Paint()..color = const Color(0xFF5FA236);
    c.drawPath(
      Path()
        ..moveTo(30, 26)
        ..quadraticBezierTo(46, 18, 52, 30)
        ..quadraticBezierTo(44, 44, 34, 46)
        ..quadraticBezierTo(22, 40, 30, 26),
      land,
    );
    c.drawPath(
      Path()
        ..moveTo(56, 50)
        ..quadraticBezierTo(76, 44, 80, 58)
        ..quadraticBezierTo(70, 78, 58, 76)
        ..quadraticBezierTo(50, 64, 56, 50),
      land,
    );
    c.drawOval(
      const Rect.fromLTWH(30, 10, 40, 80),
      _line(_white.withValues(alpha: .35), 2),
    );
    c.drawLine(
      const Offset(10, 50),
      const Offset(90, 50),
      _line(_white.withValues(alpha: .35), 2),
    );
    c.drawCircle(const Offset(50, 50), 40, _line(_ink, 4));
  }

  static void _flag(Canvas c, Color tone) {
    c.drawLine(const Offset(20, 8), const Offset(20, 94), _line(_ink, 9));
    c.drawLine(
      const Offset(20, 8),
      const Offset(20, 94),
      _line(const Color(0xFFB07A44), 5),
    );
    final cloth = Path()
      ..moveTo(22, 12)
      ..quadraticBezierTo(50, 2, 86, 14)
      ..lineTo(86, 56)
      ..quadraticBezierTo(50, 44, 22, 56)
      ..close();
    _body(c, cloth, _tones(tone));
  }

  static void _bolt(Canvas c) {
    final p = _poly(const [
      Offset(58, 6),
      Offset(20, 56),
      Offset(46, 56),
      Offset(36, 94),
      Offset(80, 40),
      Offset(54, 40),
      Offset(66, 6),
    ]);
    c.drawCircle(
      const Offset(50, 50),
      44,
      Paint()
        ..shader = uiRadial(const Offset(50, 50), 44, [
          const Color(0xFFFFE070).withValues(alpha: .5),
          const Color(0xFFFFE070).withValues(alpha: 0),
        ]),
    );
    _body(c, p, gold);
  }

  static void _wind(Canvas c) {
    for (final (y, len) in [(30.0, 60.0), (50.0, 74.0), (70.0, 50.0)]) {
      final p = Path()
        ..moveTo(10, y)
        ..lineTo(10 + len, y)
        ..arcToPoint(
          Offset(10 + len, y - 14),
          radius: const Radius.circular(7),
          largeArc: true,
        );
      c.drawPath(p, _line(_ink, 10));
      c.drawPath(p, _line(const Color(0xFFDDF0FF), 5));
    }
  }

  static void _fire(Canvas c, Offset base, double k) {
    Path tongue(double w, double h) => Path()
      ..moveTo(base.dx - w, base.dy)
      ..quadraticBezierTo(
        base.dx - w * 1.3,
        base.dy - h * .55,
        base.dx,
        base.dy - h,
      )
      ..quadraticBezierTo(
        base.dx + w * .2,
        base.dy - h * .6,
        base.dx + w * .6,
        base.dy - h * .7,
      )
      ..quadraticBezierTo(
        base.dx + w * 1.4,
        base.dy - h * .4,
        base.dx + w,
        base.dy,
      )
      ..quadraticBezierTo(base.dx, base.dy + w * .4, base.dx - w, base.dy)
      ..close();
    c.drawCircle(
      base - Offset(0, 36 * k),
      46 * k,
      Paint()
        ..shader = uiRadial(base - Offset(0, 36 * k), 46 * k, [
          const Color(0xFFFFA03A).withValues(alpha: .5),
          const Color(0xFFFFA03A).withValues(alpha: 0),
        ]),
    );
    _body(
      c,
      tongue(30 * k, 80 * k),
      const [Color(0xFFFFB04A), Color(0xFFE2531C), Color(0xFF8A1A08)],
      line: 3 * k + .5,
      from: base - Offset(0, 80 * k),
      to: base,
    );
    c.drawPath(
      tongue(19 * k, 54 * k),
      Paint()..color = const Color(0xFFFFB43A),
    );
    c.drawPath(
      tongue(10 * k, 30 * k),
      Paint()..color = const Color(0xFFFFF2B0),
    );
  }

  /// An iron cog.
  static void _gear(Canvas c) {
    final p = Path();
    const teeth = 8;
    for (var i = 0; i < teeth * 2; i++) {
      final a = i * math.pi / teeth;
      final r = i.isEven ? 44.0 : 33.0;
      for (final da in [-.17, .17]) {
        final pt = Offset(50 + r * math.cos(a + da), 50 + r * math.sin(a + da));
        if (i == 0 && da < 0) {
          p.moveTo(pt.dx, pt.dy);
        } else {
          p.lineTo(pt.dx, pt.dy);
        }
      }
    }
    p
      ..close()
      ..addOval(Rect.fromCircle(center: const Offset(50, 50), radius: 14))
      ..fillType = PathFillType.evenOdd;
    _body(c, p, silver);
    c.drawCircle(const Offset(50, 50), 14, _line(_ink, 3));
  }

  /// A lute, for music.
  static void _lute(Canvas c) {
    c.save();
    c.translate(50, 50);
    c.rotate(-math.pi / 5);
    final neck = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-6, -48, 12, 48),
          const Radius.circular(3),
        ),
      );
    _body(c, neck, const [
      Color(0xFF9A6A3A),
      Color(0xFF6A4220),
      Color(0xFF2E1A0A),
    ]);
    final head = _poly(const [
      Offset(-7, -48),
      Offset(7, -48),
      Offset(12, -60),
      Offset(-4, -62),
    ]);
    _body(c, head, const [
      Color(0xFF8A5A2A),
      Color(0xFF5A3418),
      Color(0xFF2A160A),
    ]);
    final bowl = Path()
      ..addOval(
        Rect.fromCenter(center: const Offset(0, 18), width: 56, height: 62),
      );
    _body(c, bowl, const [
      Color(0xFFE8B070),
      Color(0xFFB07034),
      Color(0xFF5A3010),
    ]);
    c.drawCircle(
      const Offset(0, 12),
      9,
      Paint()..color = const Color(0xFF2A160A),
    );
    c.drawCircle(const Offset(0, 12), 9, _line(const Color(0xFFE8C070), 2));
    for (final x in [-3.0, 0.0, 3.0]) {
      c.drawLine(
        Offset(x, -46),
        Offset(x * 1.4, 38),
        _line(const Color(0xFFFFF0C8), 1),
      );
    }
    c.drawRect(
      const Rect.fromLTWH(-12, 34, 24, 5),
      Paint()..color = const Color(0xFF2A160A),
    );
    c.restore();
  }

  /// A war horn, for sound effects.
  static void _horn(Canvas c) {
    final body = Path()
      ..moveTo(12, 70)
      ..quadraticBezierTo(30, 30, 82, 14)
      ..lineTo(92, 38)
      ..quadraticBezierTo(46, 46, 22, 78)
      ..close();
    _body(c, body, bone);
    for (final t in [.35, .62]) {
      final a = Offset(12 + (82 - 12) * t, 70 + (14 - 70) * t + 4);
      final b = Offset(22 + (92 - 22) * t, 78 + (38 - 78) * t - 2);
      c.drawLine(a, b, _line(_ink, 7));
      c.drawLine(a, b, _line(const Color(0xFFD8A040), 4));
    }
    final bell = Path()
      ..addOval(
        Rect.fromCenter(center: const Offset(87, 26), width: 18, height: 30),
      );
    _body(c, bell, gold, line: 3);
    c.drawOval(
      Rect.fromCenter(center: const Offset(87, 26), width: 8, height: 18),
      Paint()..color = const Color(0xFF3A2410),
    );
    c.drawCircle(
      const Offset(15, 74),
      6,
      Paint()..color = const Color(0xFFD8A040),
    );
    c.drawCircle(const Offset(15, 74), 6, _line(_ink, 2.5));
  }

  static void _play(Canvas c) {
    _body(
      c,
      _poly(const [Offset(26, 14), Offset(84, 50), Offset(26, 86)]),
      gold,
    );
  }

  static void _medal(Canvas c) {
    _body(
      c,
      _poly(const [
        Offset(30, 6),
        Offset(46, 6),
        Offset(56, 40),
        Offset(40, 40),
      ]),
      red,
      line: 3,
    );
    _body(
      c,
      _poly(const [
        Offset(70, 6),
        Offset(54, 6),
        Offset(44, 40),
        Offset(60, 40),
      ]),
      blue,
      line: 3,
    );
    _coin(c, const Offset(50, 64), 28);
  }
}
