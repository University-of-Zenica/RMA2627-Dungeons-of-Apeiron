import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/flame.dart';
import 'package:flutter/services.dart';

import 'prop_art.dart';

/// Pixel-art sprites (0x72 "Dungeon Tileset II" and Clint Bellanger's "Tiny
/// Creatures", both CC0) plus our own code-drawn props, loaded once and kept for the whole app session. Everything degrades
/// to plain shapes while [ready] is false (unit tests never load the art).
class GameArt {
  GameArt._();

  static const _dirs = ['assets/images/dt2/frames/', 'assets/images/tc/'];
  static final _sprites = <String, List<Sprite>>{};
  static final _props = <String, Image>{};
  static bool ready = false;

  /// On-screen size of heroes relative to the 16 px artwork.
  static const heroScale = 1.55;

  static Future<void> load() async {
    if (ready) return;
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final names =
        manifest
            .listAssets()
            .where((a) => a.endsWith('.png') && _dirs.any(a.startsWith))
            .toList()
          ..sort();
    final frameRe = RegExp(r'^(.*?)(?:_f(\d+))?\.png$');
    final images = await Future.wait([
      for (final path in names)
        Flame.images.load(path.substring('assets/images/'.length)),
    ]);
    for (final (i, path) in names.indexed) {
      final m = frameRe.firstMatch(path.substring(path.lastIndexOf('/') + 1));
      if (m == null) continue;
      _sprites.putIfAbsent(m.group(1)!, () => []).add(Sprite(images[i]));
    }
    _props.addAll(PropArt.build());
    ready = true;
  }

  /// Frames of [name] (e.g. `knight_m_idle_anim`, `floor_1`), or null.
  static List<Sprite>? frames(String name) => _sprites[name];

  /// Idle/run animation of a character [base] such as `knight_m`.
  static List<Sprite>? character(String base, {required bool moving}) =>
      (moving ? _sprites['${base}_run_anim'] : null) ??
      _sprites['${base}_idle_anim'] ??
      _sprites['${base}_anim'] ??
      _sprites[base];

  static Sprite? still(String name) => _sprites[name]?.first;

  /// Code-drawn prop (see [PropArt]).
  static Image prop(String name) => _props[name]!;

  // One shared paint and cached filters: allocating these per sprite per
  // frame caused constant garbage collection.
  static final _paint = Paint()..filterQuality = FilterQuality.none;
  static final _shadow = Paint()..color = const Color(0x66000000);
  static final _filters = <(int, int), ColorFilter>{};

  static Paint get pixelPaint => _paint
    ..colorFilter = null
    ..color = const Color(0xFFFFFFFF);

  /// Draws frame `t * fps` of [frames] with its feet at [feet], [scale]x
  /// enlarged, optionally mirrored, squashed and tinted (hit flash, poison).
  static void drawAnim(
    Canvas canvas,
    List<Sprite> frames,
    double t,
    Offset feet,
    double scale, {
    bool flip = false,
    double fps = 8,
    double squash = 1,
    Color? tint,
    int? recolor,
    double lean = 0,
    int alpha = 255,
  }) {
    final s = frames[(t * fps).floor() % frames.length];
    final w = s.srcSize.x * scale * (2 - squash);
    final h = s.srcSize.y * scale * squash;
    _paint
      ..color = Color.fromARGB(alpha, 255, 255, 255)
      ..colorFilter = tint == null && recolor == null
          ? null
          : _filter(tint?.toARGB32() ?? 0, recolor ?? 0);
    canvas.save();
    canvas.translate(feet.dx, feet.dy);
    if (lean != 0) canvas.rotate(lean);
    if (flip) canvas.scale(-1, 1);
    canvas.translate(0, -h);
    canvas.drawImageRect(
      s.image,
      s.src,
      Rect.fromLTWH(-w / 2, 0, w, h),
      _paint,
    );
    canvas.restore();
  }

  /// The same colouring for Flutter widgets.
  static ColorFilter colorFilter({int tint = 0, int recolor = 0}) =>
      _filter(tint, recolor);

  /// Blends the artwork's colours towards [recolor] by its alpha, keeping the
  /// shading, then lays [tint] over it. One matrix, so it costs one draw.
  static ColorFilter _filter(int tint, int recolor) {
    if (_filters.length > 400) _filters.clear();
    return _filters[(tint, recolor)] ??= () {
      double ch(int c, int shift) => ((c >> shift) & 0xFF).toDouble();
      final k = ch(recolor, 24) / 255, a = ch(tint, 24) / 255;
      const lum = [0.30, 0.59, 0.11];
      final m = List<double>.filled(20, 0);
      for (var row = 0; row < 3; row++) {
        final shift = 16 - row * 8;
        final gain = ch(recolor, shift) / 255 * 1.55 * k;
        for (var col = 0; col < 3; col++) {
          m[row * 5 + col] =
              (1 - a) * (gain * lum[col] + (row == col ? 1 - k : 0));
        }
        m[row * 5 + 4] = a * ch(tint, shift);
      }
      m[18] = 1;
      return ColorFilter.matrix(m);
    }();
  }

  /// Draws a weapon (sprites point up) rotated by [angle]; held at its grip,
  /// or [centred] for arrows and bows.
  static void drawWeapon(
    Canvas canvas,
    Sprite sprite,
    Offset at,
    double angle, {
    bool centred = false,
    double scale = 1.4,
    int? recolor,
    bool flip = false,
  }) {
    final w = sprite.srcSize.x * scale, h = sprite.srcSize.y * scale;
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(angle);
    if (flip) canvas.scale(-1, 1);
    canvas.drawImageRect(
      sprite.image,
      sprite.src,
      Rect.fromLTWH(-w / 2, centred ? -h / 2 : -h + 3 * scale, w, h),
      pixelPaint..colorFilter = recolor == null ? null : _filter(0, recolor),
    );
    canvas.restore();
  }

  /// Soft ground shadow under a character.
  static void shadow(Canvas canvas, Offset feet, double radius) {
    canvas.drawOval(
      Rect.fromCenter(
        center: feet,
        width: radius * 2,
        height: math.max(6, radius * 0.8),
      ),
      _shadow,
    );
  }

  /// Sprite base name per hero class id (CharacterClass.name).
  static const heroSprites = {
    'warrior': 'knight_m',
    'healer': 'elf_f',
    'mage': 'wizzard_m',
    'archer': 'elf_m',
    'tank': 'dwarf_m',
  };
}
