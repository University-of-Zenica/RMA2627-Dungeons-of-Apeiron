import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

/// Size of one interface pixel in logical pixels. On a phone every pixel of
/// the dungeon's artwork covers about four logical pixels; the menus use a
/// grain close to that (a little finer, so small details stay readable) and
/// read as the same hand-made pixel art instead of thin vector lines.
const double kUiPixel = 3;

/// Draws [inner] at 1/[pixel] resolution, then scales it up with hard
/// edges. [bleed] leaves room for shadows drawn outside the bounds.
class Pixelated extends CustomPainter {
  Pixelated(
    this.inner, {
    this.pixel = kUiPixel,
    this.bleed = 24,
    super.repaint,
  });

  final CustomPainter inner;
  final double pixel;
  final double bleed;

  /// Off in widget tests (headless images are slow there).
  static bool enabled = true;

  static final _blit = Paint()..filterQuality = FilterQuality.none;

  @override
  void paint(Canvas canvas, Size size) {
    if (!enabled || size.isEmpty) return inner.paint(canvas, size);
    final w = ((size.width + bleed * 2) / pixel).ceil();
    final h = ((size.height + bleed * 2) / pixel).ceil();
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)
      ..scale(1 / pixel)
      ..translate(bleed, bleed);
    inner.paint(c, size);
    final picture = rec.endRecording();
    final image = picture.toImageSync(w, h);
    picture.dispose();
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Rect.fromLTWH(-bleed, -bleed, w * pixel, h * pixel),
      _blit,
    );
    image.dispose();
  }

  @override
  bool shouldRepaint(Pixelated old) =>
      old.pixel != pixel ||
      old.inner.runtimeType != inner.runtimeType ||
      inner.shouldRepaint(old.inner);

  @override
  bool? hitTest(Offset position) => inner.hitTest(position);
}
