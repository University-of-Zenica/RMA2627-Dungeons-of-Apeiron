import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

import '../../ui/fonts.dart';
import '../../ui/icons.dart';
import '../../ui/paint.dart';
import '../../ui/skin.dart';
import '../../ui/grad.dart';
import '../../ui/pixel.dart';

/// Ornate HUD pieces are drawn once into images and then only copied each
/// frame: blurs and gradients are too slow to repeat 60 times a second.
class HudArt {
  HudArt(this.skin, {this.bake = true});

  final UiSkin skin;

  /// Unit tests draw directly (no images).
  final bool bake;

  static double get _dpr {
    final views = PlatformDispatcher.instance.views;
    return views.isEmpty ? 2 : views.first.devicePixelRatio.clamp(1, 4);
  }

  final _images = <String, Image>{};
  final _paint = Paint()..filterQuality = FilterQuality.none;
  final _smooth = Paint()..filterQuality = FilterQuality.medium;

  /// Which part of a piece is being baked: the frame goes on the
  /// interface's pixel grid like the dungeon art, lettering stays sharp.
  static _Layer _layer = _Layer.all;
  static bool get _shapes => _layer != _Layer.text;
  static bool get _letters => _layer != _Layer.shapes;

  Image _bake(
    Size size,
    double pad,
    double scale,
    _Layer layer,
    void Function(Canvas c, Size size) draw,
  ) {
    final rec = PictureRecorder();
    final c = Canvas(rec)
      ..scale(scale)
      ..translate(pad, pad);
    _layer = layer;
    try {
      draw(c, size);
    } finally {
      _layer = _Layer.all;
    }
    final pic = rec.endRecording();
    final img = pic.toImageSync(
      math.max(1, ((size.width + pad * 2) * scale).ceil()),
      math.max(1, ((size.height + pad * 2) * scale).ceil()),
    );
    pic.dispose();
    return img;
  }

  /// Draws the piece called [key] of [size] at [at] (top-left), baking it
  /// with [draw] the first time.
  void draw(
    Canvas canvas,
    String key,
    Size size,
    Offset at,
    void Function(Canvas c, Size size) draw, {
    double opacity = 1,
    double scale = 1,
    bool pixel = true,
    bool text = false,
  }) {
    if (!bake) {
      canvas.save();
      canvas.translate(at.dx, at.dy);
      draw(canvas, size);
      canvas.restore();
      return;
    }
    // Room for shadows and glows that spill over the edges.
    const pad = 12.0;
    final image = _images[key] ??= pixel
        ? _bake(
            size,
            pad,
            1 / kUiPixel,
            text ? _Layer.shapes : _Layer.all,
            draw,
          )
        : _bake(size, pad, _dpr, _Layer.all, draw);
    final letters = pixel && text
        ? _images['$key#text'] ??= _bake(size, pad, _dpr, _Layer.text, draw)
        : null;
    if (_images.length > 80) {
      // Room names and the like pile up; start over now and then.
      for (final i in _images.values) {
        if (!identical(i, image) && !identical(i, letters)) i.dispose();
      }
      _images
        ..clear()
        ..[key] = image;
      if (letters != null) _images['$key#text'] = letters;
    }
    final w = (size.width + pad * 2) * scale,
        h = (size.height + pad * 2) * scale;
    final centre = at + Offset(size.width / 2, size.height / 2);
    final dst = Rect.fromCenter(center: centre, width: w, height: h);
    final alpha = Color.fromRGBO(255, 255, 255, opacity.clamp(0, 1));
    for (final (img, paint) in [
      (image, pixel ? _paint : _smooth),
      if (letters != null) (letters, _smooth),
    ]) {
      paint.color = alpha;
      canvas.drawImageRect(
        img,
        Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        dst,
        paint,
      );
    }
  }

  /// A painted icon of [size] centred on [at].
  void icon(
    Canvas canvas,
    UiIcon icon,
    Offset at,
    double size, {
    double opacity = 1,
  }) => draw(
    canvas,
    'icon:${icon.name}:$size',
    Size.square(size),
    at - Offset(size / 2, size / 2),
    (c, s) => UiIcons.paint(c, icon, Offset.zero & s),
    opacity: opacity,
    pixel: false,
  );

  /// Round button face: metal ring, frame and a coloured glass centre.
  static void drawOrb(Canvas c, Size size, UiSkin skin, Color glass) {
    final r = size.width / 2;
    final o = Offset(r, r);
    UiPaint.roundButton(c, o, r - 1, skin);
    final inner = r * .7;
    c.drawCircle(
      o,
      inner,
      Paint()
        ..shader = uiRadial(
          o - Offset(inner * .3, inner * .4),
          inner * 1.3,
          [
            Color.lerp(glass, const Color(0xFFFFFFFF), .35)!,
            glass,
            Color.lerp(glass, const Color(0xFF000000), .6)!,
          ],
          const [0, .45, 1],
        ),
    );
    c.drawCircle(
      o,
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = const Color(0xCC000000),
    );
    // Glass highlight.
    c.drawOval(
      Rect.fromCenter(
        center: o - Offset(0, inner * .5),
        width: inner * 1.1,
        height: inner * .55,
      ),
      Paint()..color = const Color(0x40FFFFFF),
    );
  }

  /// Gold title lettering on a ribbon banner.
  static void drawBanner(
    Canvas c,
    Size size,
    UiSkin skin,
    String title,
    String? subtitle,
  ) {
    final ribbon = Size(size.width, size.height * (subtitle == null ? 1 : .72));
    if (_shapes) UiPaint.banner(c, Offset.zero & ribbon, skin);
    final fs = ribbon.height * .36;
    TextPainter title0(Paint? fg, Color? color) => TextPainter(
      text: TextSpan(
        text: title.toUpperCase(),
        style: TextStyle(
          fontFamily: UiFont.title,
          fontSize: fs,
          fontWeight: FontWeight.w900,
          fontVariations: UiFont.w900,
          letterSpacing: 1.5,
          foreground: fg,
          color: fg == null ? color : null,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final dark = title0(null, const Color(0xFF1E1008));
    final at = Offset(
      size.width / 2 - dark.width / 2,
      ribbon.height * .42 - dark.height / 2,
    );
    if (_shapes) {
      // Carved title: drawn with the shapes, on the pixel grid, with a solid
      // outline one interface pixel wide.
      const k = kUiPixel;
      dark.paint(c, at + const Offset(0, k * 2));
      for (var dx = -1; dx <= 1; dx++) {
        for (var dy = -1; dy <= 1; dy++) {
          if (dx != 0 || dy != 0) dark.paint(c, at + Offset(dx * k, dy * k));
        }
      }
      final h = dark.height;
      title0(
        Paint()
          ..shader = uiLinear(
            Offset(0, at.dy),
            Offset(0, at.dy + h),
            const [
              Color(0xFFFFF0A8),
              Color(0xFFFFF0A8),
              Color(0xFFFFD36B),
              Color(0xFFFFD36B),
              Color(0xFFB06A18),
              Color(0xFFB06A18),
            ],
            const [0, .34, .34, .66, .66, 1],
          ),
        null,
      ).paint(c, at);
    }
    if (subtitle != null) {
      final sub = TextPainter(
        text: TextSpan(
          text: subtitle,
          style: TextStyle(
            fontFamily: UiFont.pixel,
            fontSize: size.height * .15,
            fontWeight: FontWeight.w700,
            fontVariations: UiFont.pixelWeight(FontWeight.w700),
            color: const Color(0xFF4A2E14),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final w = sub.width + size.height * .5;
      final r = Rect.fromCenter(
        center: Offset(size.width / 2, size.height * .84),
        width: w,
        height: size.height * .26,
      );
      if (_shapes) UiPaint.plaque(c, r, skin);
      if (_letters) {
        sub.paint(c, r.center - Offset(sub.width / 2, sub.height / 2));
      }
    }
  }

  /// Parchment plaque with a line of text.
  static void drawPlaque(
    Canvas c,
    Size size,
    UiSkin skin,
    String text,
    Color color,
  ) {
    if (_shapes) UiPaint.plaque(c, Offset.zero & size, skin);
    if (!_letters) return;
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontFamily: UiFont.pixel,
          fontSize: size.height * .52,
          fontWeight: FontWeight.w700,
          fontVariations: UiFont.pixelWeight(FontWeight.w700),
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout(maxWidth: size.width);
    tp.paint(
      c,
      Offset(size.width / 2 - tp.width / 2, size.height / 2 - tp.height / 2),
    );
  }

  /// Width that [text] needs at [fontSize] in the HUD's serif font.
  static double textWidth(String text, double fontSize) => (TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: UiFont.title,
        fontSize: fontSize,
        fontWeight: FontWeight.w900,
        fontVariations: UiFont.w900,
        letterSpacing: 1.5,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout()).width;

  static double clampWidth(double w, double max) => math.min(w, max);
}

/// A joystick part drawn from a baked image (ring or knob).
class HudDisc extends PositionComponent {
  HudDisc(this.art, this.bakeKey, double radius, this.painter)
    : super(size: Vector2.all(radius * 2));

  final HudArt art;
  final String bakeKey;
  final void Function(Canvas c, Size size) painter;

  @override
  void render(Canvas canvas) =>
      art.draw(canvas, bakeKey, Size(size.x, size.y), Offset.zero, painter);
}

enum _Layer { all, shapes, text }
