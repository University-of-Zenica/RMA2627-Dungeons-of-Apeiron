import 'dart:ui';

/// Our own pixel-art props, drawn with code at the tileset's 16 px scale.
/// (The tileset has no barrels, shelves, statues, torches and so on.)
class PropArt {
  PropArt._();

  static const _ink = 0xFF17110F;

  static Map<String, Image> build() => {
    'barrel': _make(14, 18, _barrel),
    'urn': _make(11, 13, _urn),
    'shelf': _make(16, 27, _shelf),
    'statue': _make(24, 38, _statue),
    'tomb': _make(16, 25, _tomb),
    'pillar': _make(18, 34, _pillar),
    'torch': _make(7, 13, _torch),
    'candles': _make(12, 12, _candles),
    'rubble': _make(16, 10, _rubble),
    'bones': _make(14, 8, _bones),
    'web': _make(14, 14, _web),
    'mushrooms': _make(12, 9, _mushrooms),
    'books': _make(13, 8, _books),
    'ingots': _make(13, 8, _ingots),
    'planks': _make(16, 9, _planks),
    'glow': _glow(),
  };

  static Image _make(int w, int h, void Function(_Px) draw) {
    final rec = PictureRecorder();
    draw(_Px(Canvas(rec)));
    final picture = rec.endRecording();
    final image = picture.toImageSync(w, h);
    picture.dispose();
    return image;
  }

  /// Soft white disc, tinted and added for every light source.
  static Image _glow() {
    final rec = PictureRecorder();
    Canvas(rec).drawCircle(
      const Offset(32, 32),
      32,
      Paint()
        ..shader = Gradient.radial(
          const Offset(32, 32),
          32,
          const [Color(0xFFFFFFFF), Color(0x66FFFFFF), Color(0x00FFFFFF)],
          const [0, 0.4, 1],
        ),
    );
    final picture = rec.endRecording();
    final image = picture.toImageSync(64, 64);
    picture.dispose();
    return image;
  }

  static void _barrel(_Px p) {
    p
      ..r(2, 1, 10, 17, _ink)
      ..r(1, 3, 12, 13, _ink)
      ..r(3, 2, 8, 15, 0xFF7A4A28)
      ..r(2, 4, 10, 11, 0xFF7A4A28)
      ..r(3, 4, 2, 11, 0xFF9C6436)
      ..r(9, 4, 2, 11, 0xFF59331B)
      ..r(6, 4, 1, 11, 0xFF5F381E)
      ..r(2, 6, 10, 1, 0xFF8C8F98)
      ..r(2, 12, 10, 1, 0xFF8C8F98)
      ..r(9, 6, 3, 1, 0xFF565A66)
      ..r(9, 12, 3, 1, 0xFF565A66)
      ..r(3, 2, 8, 2, 0xFFA8713E)
      ..r(4, 2, 6, 1, 0xFF6A4022);
  }

  static void _urn(_Px p) {
    p
      ..r(3, 0, 5, 13, _ink)
      ..r(1, 4, 9, 7, _ink)
      ..r(4, 1, 3, 1, 0xFFD0A878)
      ..r(4, 2, 3, 1, 0xFF7A5232)
      ..r(3, 4, 5, 8, 0xFFB07A4C)
      ..r(2, 5, 7, 5, 0xFFB07A4C)
      ..r(3, 5, 1, 5, 0xFFD8A878)
      ..r(7, 5, 2, 5, 0xFF7E5232)
      ..r(2, 7, 7, 1, 0xFF3F6E78);
  }

  static void _shelf(_Px p) {
    p
      ..r(0, 0, 16, 27, _ink)
      ..r(1, 1, 14, 25, 0xFF5C3A22)
      ..r(1, 1, 14, 3, 0xFF85582F)
      ..r(1, 1, 14, 1, 0xFFA6733F);
    const books = [0xFFA33A34, 0xFF3E6A8A, 0xFF4B7A46, 0xFFB08A3C, 0xFF6A4486];
    for (var row = 0; row < 3; row++) {
      final y = 5 + row * 7;
      p.r(2, y, 12, 6, 0xFF1E1410);
      for (var i = 0; i < 6; i++) {
        final k = (i * 7 + row * 3) % 5;
        if ((i + row * 2) % 6 == 5) continue; // a gap
        final h = 4 + (i + row) % 2;
        p
          ..r(2 + i * 2, y + 6 - h, 2, h, books[k])
          ..r(2 + i * 2, y + 6 - h, 1, 1, 0xFFE8DCB8);
      }
      p.r(1, y + 6, 14, 1, 0xFF85582F);
    }
  }

  static void _statue(_Px p) {
    const s = 0xFF8D8C93, l = 0xFFB5B3B8, d = 0xFF5D5B66;
    p
      // plinth
      ..r(2, 28, 20, 10, _ink)
      ..r(3, 29, 18, 8, 0xFF54525E)
      ..r(3, 29, 18, 2, 0xFF85838F)
      ..r(5, 33, 14, 2, 0xFF3C3A46)
      // robe
      ..r(6, 9, 12, 20, _ink)
      ..r(4, 13, 16, 13, _ink)
      ..r(7, 10, 10, 18, s)
      ..r(5, 14, 14, 11, s)
      ..r(7, 11, 2, 16, l)
      ..r(5, 14, 2, 9, l)
      ..r(15, 11, 3, 16, d)
      ..r(11, 18, 2, 10, d)
      // hood and bowed face
      ..r(7, 0, 10, 11, _ink)
      ..r(8, 1, 8, 9, s)
      ..r(8, 1, 2, 8, l)
      ..r(10, 4, 5, 5, 0xFF2A2730)
      ..r(11, 6, 1, 1, 0xFFB8D8E8)
      ..r(13, 6, 1, 1, 0xFFB8D8E8)
      ..r(13, 7, 1, 3, 0xFF7AA8C0)
      // hands on a sword
      ..r(11, 13, 2, 15, 0xFFC8CCD4)
      ..r(8, 15, 8, 1, 0xFF9A7A3C)
      ..r(10, 12, 4, 3, l);
  }

  static void _tomb(_Px p) {
    p
      ..r(0, 1, 16, 24, _ink)
      ..r(1, 2, 14, 17, 0xFF7F7D88)
      ..r(1, 2, 14, 1, 0xFFAEACB6)
      ..r(1, 2, 1, 17, 0xFFAEACB6)
      ..r(14, 3, 1, 16, 0xFF5A5864)
      ..r(1, 19, 14, 5, 0xFF4C4A56)
      ..r(1, 19, 14, 1, 0xFF33313C)
      // carved cross
      ..r(7, 5, 2, 11, 0xFF55535F)
      ..r(4, 8, 8, 2, 0xFF55535F)
      ..r(7, 5, 1, 11, 0xFF43414C)
      // crack
      ..r(11, 13, 1, 2, 0xFF3A3843)
      ..r(12, 15, 1, 3, 0xFF3A3843);
  }

  static void _pillar(_Px p) {
    p
      ..r(1, 0, 16, 34, _ink)
      ..r(0, 28, 18, 6, _ink)
      ..r(0, 0, 18, 6, _ink)
      ..r(1, 1, 16, 4, 0xFFB09A86)
      ..r(1, 1, 16, 1, 0xFFD8C4AC)
      ..r(1, 4, 16, 1, 0xFF77655A)
      ..r(3, 6, 12, 22, 0xFF6C5F62)
      ..r(4, 6, 2, 22, 0xFF8F8082)
      ..r(8, 6, 1, 22, 0xFF564B50)
      ..r(12, 6, 3, 22, 0xFF463C42)
      ..r(3, 13, 12, 1, 0xFF40363C)
      ..r(3, 21, 12, 1, 0xFF40363C)
      ..r(1, 29, 16, 4, 0xFF94806F)
      ..r(1, 29, 16, 1, 0xFFC0AA94)
      ..r(1, 32, 16, 1, 0xFF5F5049);
  }

  static void _torch(_Px p) {
    p
      ..r(2, 5, 3, 8, _ink)
      ..r(1, 4, 5, 3, _ink)
      ..r(3, 6, 1, 6, 0xFF8A5A30)
      ..r(2, 5, 3, 1, 0xFF9A9CA6)
      ..r(1, 9, 5, 1, 0xFF6A6C78);
  }

  static void _candles(_Px p) {
    for (final (x, y, h) in const [(1, 5, 6), (5, 3, 8), (9, 6, 5)]) {
      p
        ..r(x, y, 3, h, _ink)
        ..r(x, y + 1, 2, h - 1, 0xFFE8DDBE)
        ..r(x + 1, y + 1, 1, h - 1, 0xFFB8A884);
    }
    p.r(0, 11, 12, 1, 0xFFB8A884);
  }

  static void _rubble(_Px p) {
    for (final (x, y, w, h) in const [
      (1, 5, 5, 4),
      (5, 2, 6, 5),
      (10, 5, 5, 4),
      (6, 7, 4, 3),
    ]) {
      p
        ..r(x, y, w, h, _ink)
        ..r(x + 1, y + 1, w - 2, h - 2, 0xFF7C7880)
        ..r(x + 1, y + 1, w - 2, 1, 0xFFA5A0A8);
    }
  }

  static void _bones(_Px p) {
    p
      ..r(0, 5, 9, 2, _ink)
      ..r(1, 5, 7, 1, 0xFFDCD2B8)
      ..r(0, 4, 2, 1, 0xFFDCD2B8)
      ..r(7, 4, 2, 1, 0xFFDCD2B8)
      ..r(8, 1, 6, 6, _ink)
      ..r(9, 1, 4, 4, 0xFFEDE4CC)
      ..r(9, 5, 3, 1, 0xFFC9BE9F)
      ..r(9, 3, 1, 1, _ink)
      ..r(11, 3, 1, 1, _ink);
  }

  static void _web(_Px p) {
    const w = 0x88D8DCE4;
    for (var i = 0; i < 13; i++) {
      p
        ..r(i, i, 1, 1, w)
        ..r(i, 0, 1, 1, w)
        ..r(0, i, 1, 1, w);
      if (i.isEven) {
        p
          ..r(i, i ~/ 2, 1, 1, w)
          ..r(i ~/ 2, i, 1, 1, w);
      }
    }
    for (final k in const [5, 9, 12]) {
      for (var i = 0; i <= k; i++) {
        p.r(k - (i > k ~/ 2 ? 1 : 0) - i ~/ 2, i, 1, 1, w);
      }
    }
  }

  static void _mushrooms(_Px p) {
    for (final (x, y, c) in const [
      (0, 2, 0xFF4FA38C),
      (6, 0, 0xFF6BC4A8),
      (8, 4, 0xFF4FA38C),
    ]) {
      p
        ..r(x, y, 5, 3, _ink)
        ..r(x + 1, y, 3, 1, 0xFFA8F0DC)
        ..r(x, y + 1, 5, 1, c)
        ..r(x + 2, y + 2, 1, 3, 0xFFD8E8D8);
    }
  }

  static void _books(_Px p) {
    for (final (x, y, w, c) in const [
      (1, 5, 8, 0xFFA33A34),
      (2, 2, 8, 0xFF3E6A8A),
      (8, 4, 5, 0xFF6A4486),
    ]) {
      p
        ..r(x, y, w, 3, _ink)
        ..r(x, y, w - 1, 1, c)
        ..r(x + 1, y + 1, w - 2, 1, 0xFFE8DCB8);
    }
  }

  static void _ingots(_Px p) {
    for (final (x, y) in const [(0, 4), (6, 4), (3, 1)]) {
      p
        ..r(x, y, 7, 4, _ink)
        ..r(x + 1, y, 5, 1, 0xFFFFC070)
        ..r(x + 1, y + 1, 5, 2, 0xFFC86A28);
    }
  }

  static void _planks(_Px p) {
    p
      ..r(0, 5, 13, 3, _ink)
      ..r(1, 5, 11, 2, 0xFF8A5A30)
      ..r(1, 5, 11, 1, 0xFFB07A44)
      ..r(5, 1, 11, 3, _ink)
      ..r(6, 1, 9, 2, 0xFF6E4524)
      ..r(6, 1, 9, 1, 0xFF94622F);
  }
}

class _Px {
  _Px(this.canvas);
  final Canvas canvas;
  final _paint = Paint()..isAntiAlias = false;

  void r(num x, num y, num w, num h, int color) => canvas.drawRect(
    Rect.fromLTWH(x.toDouble(), y.toDouble(), w.toDouble(), h.toDouble()),
    _paint..color = Color(color),
  );
}
