// Draws the launcher icon as pixel art, the same grain as the game:
//   dart run tool/gen_icon.dart            (installs concept "door")
//   dart run tool/gen_icon.dart helm       (installs another concept)
// Always writes every concept to art_src/icon/ for comparison.
//
// The art is a 36 x 36 grid. Android crops adaptive icons to the middle
// two thirds, so everything that matters sits inside 6..30.
import 'dart:io';
import 'dart:typed_data';

const n = 36;

// Palette: dungeon stone, torchlight, one accent.
const ink = 0xFF050406;
const night = 0xFF0C0A10;
const stone0 = 0xFF1C1A22;
const stone1 = 0xFF2B2731;
const stone2 = 0xFF3F3944;
const stone3 = 0xFF5B5260;
const stone4 = 0xFF7E7383;
const ember = 0xFF6A2410;
const fire0 = 0xFFA8441A;
const fire1 = 0xFFE07A28;
const fire2 = 0xFFFFC25A;
const fire3 = 0xFFFFF1B0;
const eye = 0xFFFF3B2E;
const steel0 = 0xFF3A3E48;
const steel1 = 0xFF6C7380;
const steel2 = 0xFFA9B0BC;
const steel3 = 0xFFE4E8EE;

class Grid {
  final px = List<int>.filled(n * n, night);
  int at(int x, int y) => px[y * n + x];
  void set(int x, int y, int c) {
    if (x >= 0 && y >= 0 && x < n && y < n) px[y * n + x] = c;
  }

  void rect(int x, int y, int w, int h, int c) {
    for (var j = y; j < y + h; j++) {
      for (var i = x; i < x + w; i++) {
        set(i, j, c);
      }
    }
  }
}

/// A cheap deterministic hash for brick tones.
int hash(int a, int b) => ((a * 73856093) ^ (b * 19349663)) & 0x7fffffff;

/// Brick wall, darker towards the edges.
void wall(Grid g) {
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      final row = y ~/ 4;
      final bx = (x + (row.isOdd ? 4 : 0)) ~/ 8;
      final mortar = y % 4 == 3 || (x + (row.isOdd ? 4 : 0)) % 8 == 7;
      final dx = (x - 17.5).abs(), dy = (y - 17.5).abs();
      final edge = (dx > dy ? dx : dy) / 18;
      var tone = mortar ? 0 : 1 + hash(bx, row) % 2;
      if (!mortar && y % 4 == 0) tone++;
      if (edge > .62) tone--;
      if (edge > .82) tone--;
      g.set(x, y, [night, stone0, stone1, stone2][tone.clamp(0, 3)]);
    }
  }
}

/// A wall torch with its flame, at the top of the bracket [x], [y].
void torch(Grid g, int x, int y) {
  // Warm light on the stones around it (every other pixel, like dithering).
  for (var j = -5; j <= 5; j++) {
    for (var i = -4; i <= 4; i++) {
      final d = i * i + j * j;
      if (d > 22 || (i + j).isOdd) continue;
      final c = g.at(x + i, y + j);
      if (c == stone1 || c == stone2) g.set(x + i, y + j, ember);
    }
  }
  g.rect(x, y + 1, 1, 4, stone4);
  g.rect(x - 1, y, 3, 1, stone3);
  g.set(x, y + 5, stone2);
  g.set(x, y - 1, fire1);
  g.set(x - 1, y - 1, fire0);
  g.set(x + 1, y - 1, fire0);
  g.set(x, y - 2, fire2);
  g.set(x, y - 3, fire1);
  g.set(x, y - 1, fire3);
}

/// Concept 1: an arched door standing open, torchlight pouring out, and
/// two red eyes watching from the dark beside it.
Grid door() {
  final g = Grid();
  wall(g);
  // A little right of centre: the dark on the left belongs to the watcher.
  const cx = 19.5, top = 13.0, r = 5.5;
  bool opening(int x, int y) =>
      ((x - cx).abs() <= r && y >= top && y <= 28) ||
      ((x - cx) * (x - cx) + (y - top) * (y - top) <= r * r);
  bool arch(int x, int y) {
    final d2 = (x - cx) * (x - cx) + (y - top) * (y - top);
    final side = (x - cx).abs();
    return (y < top && d2 <= 8.7 * 8.7) || (y >= top && side <= 8.7 && y <= 28);
  }

  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      if (!arch(x, y)) continue;
      if (opening(x, y)) {
        // Inside: light rising from below, brightest at the threshold.
        final h = (y - 4) / 24;
        final mid = (x - cx).abs() / r;
        final v = h - mid * .45;
        final c = v > .82
            ? fire3
            : v > .64
            ? fire2
            : v > .42
            ? fire1
            : v > .22
            ? fire0
            : ember;
        // Dither the bands so they blend like old pixel art.
        final next = v > .82
            ? fire3
            : v > .64
            ? fire3
            : v > .42
            ? fire2
            : v > .22
            ? fire1
            : fire0;
        final band = (v * 50) % 10;
        g.set(x, y, band > 7 && (x + y).isEven ? next : c);
      } else {
        // Arch stones, lit from the left.
        final ring = ((x - cx) * (x - cx) + (y - top) * (y - top));
        final stoneLine = y >= top
            ? (y - top).round() % 3 == 2
            : ring % 11 < 1.6;
        g.set(x, y, stoneLine ? stone1 : (x < cx ? stone4 : stone3));
      }
    }
  }
  // Outline around the arch and the opening.
  final copy = List<int>.of(g.px);
  for (var y = 1; y < n - 1; y++) {
    for (var x = 1; x < n - 1; x++) {
      if (arch(x, y)) continue;
      if (arch(x + 1, y) ||
          arch(x - 1, y) ||
          arch(x, y + 1) ||
          arch(x, y - 1)) {
        copy[y * n + x] = ink;
      }
    }
  }
  g.px.setAll(0, copy);
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      if (!opening(x, y) &&
          arch(x, y) &&
          (opening(x + 1, y) ||
              opening(x - 1, y) ||
              opening(x, y + 1) ||
              opening(x, y - 1))) {
        g.set(x, y, stone1);
      }
    }
  }
  // Keystone.
  g.rect(18, 4, 4, 3, stone4);
  g.rect(18, 6, 4, 1, stone2);
  g.set(17, 4, ink);
  g.set(22, 4, ink);
  // Floor with the light spilling out of the door.
  for (var y = 29; y < n; y++) {
    for (var x = 0; x < n; x++) {
      final spread = r + (y - 28) * 1.6;
      final inLight = (x - cx).abs() <= spread;
      final c = inLight
          ? ((y - 28) < 3
                ? ((x + y).isEven ? fire1 : fire0)
                : ((x + y).isEven ? fire0 : ember))
          : (y == 29 ? ink : stone0);
      g.set(x, y, c);
    }
  }
  torch(g, 31, 13);
  // The watcher in the dark, left of the door (inside the round mask).
  g.rect(6, 19, 4, 4, night);
  g.set(7, 20, eye);
  g.set(9, 20, eye);
  return g;
}

/// Concept 2: a great helm, its eye slit burning.
Grid helm() {
  final g = Grid();
  wall(g);
  const cx = 17.5;
  bool shell(int x, int y) {
    final dx = (x - cx).abs();
    if (y < 7 || y > 29) return false;
    if (y < 13) return (x - cx) * (x - cx) + (y - 13) * (y - 13) <= 81;
    return dx <= 9 - (y > 25 ? (y - 25) : 0);
  }

  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      if (!shell(x, y)) continue;
      final dx = x - cx;
      final c = dx < -5
          ? steel2
          : dx < -1
          ? steel3
          : dx < 4
          ? steel2
          : dx < 7
          ? steel1
          : steel0;
      g.set(x, y, c);
    }
  }
  // Outline.
  final copy = List<int>.of(g.px);
  for (var y = 1; y < n - 1; y++) {
    for (var x = 1; x < n - 1; x++) {
      if (shell(x, y)) continue;
      if (shell(x + 1, y) ||
          shell(x - 1, y) ||
          shell(x, y + 1) ||
          shell(x, y - 1)) {
        copy[y * n + x] = ink;
      }
    }
  }
  g.px.setAll(0, copy);
  // Ridge down the middle, rivets, breathing holes.
  g.rect(17, 7, 2, 22, steel1);
  g.rect(17, 7, 1, 22, steel3);
  for (final y in [12, 21, 26]) {
    g.set(10, y, steel0);
    g.set(25, y, steel0);
  }
  for (var y = 22; y < 27; y += 2) {
    for (final x in [12, 14, 21, 23]) {
      g.set(x, y, ink);
    }
  }
  // The eye slit with fire inside.
  g.rect(9, 16, 18, 3, ink);
  g.rect(10, 17, 7, 1, fire1);
  g.rect(19, 17, 7, 1, fire1);
  g.set(12, 17, fire3);
  g.set(13, 17, fire2);
  g.set(22, 17, fire3);
  g.set(23, 17, fire2);
  // Glow spilling from the slit.
  for (var x = 9; x < 27; x++) {
    if (x.isEven) g.set(x, 15, fire0);
    if (x.isOdd) g.set(x, 19, ember);
  }
  // A crack across the brow.
  for (final (x, y) in [(22, 9), (23, 10), (23, 11), (24, 12), (25, 13)]) {
    g.set(x, y, ink);
  }
  torch(g, 3, 20);
  torch(g, 32, 20);
  return g;
}

/// Concept 3: stairs spiralling down into fire.
Grid stairs() {
  final g = Grid();
  wall(g);
  // A square pit with steps going down, seen from above.
  for (var i = 0; i < 6; i++) {
    final o = 6 + i * 2;
    final size = n - o * 2;
    final c = [stone4, stone3, stone2, stone1, stone0, night][i];
    g.rect(o, o, size, size, ink);
    g.rect(o + 1, o + 1, size - 2, size - 2, c);
    // The front edge of each step catches the light.
    g.rect(o + 1, o + size - 2, size - 2, 1, i < 3 ? fire0 : ember);
  }
  // The fire at the bottom.
  g.rect(16, 16, 4, 4, fire1);
  g.rect(17, 17, 2, 2, fire3);
  g.set(16, 16, fire0);
  g.set(19, 19, fire0);
  g.set(17, 15, fire2);
  g.set(18, 14, fire1);
  // Eyes on the deepest step.
  g.set(15, 22, eye);
  g.set(17, 22, eye);
  return g;
}

// ------------------------------------------------------------------ output

final concepts = {'door': door, 'helm': helm, 'stairs': stairs};

/// Scales [g] to [size] px with hard edges, optionally cropping [crop]
/// art pixels off every side.
Uint8List rgba(Grid g, int size, {int crop = 0}) {
  final out = Uint8List(size * size * 4);
  final span = n - crop * 2;
  for (var y = 0; y < size; y++) {
    for (var x = 0; x < size; x++) {
      final c = g.at(crop + x * span ~/ size, crop + y * span ~/ size);
      final o = (y * size + x) * 4;
      out[o] = (c >> 16) & 255;
      out[o + 1] = (c >> 8) & 255;
      out[o + 2] = c & 255;
      out[o + 3] = (c >> 24) & 255;
    }
  }
  return out;
}

List<int> png(Uint8List rgba, int size) {
  final raw = BytesBuilder();
  for (var y = 0; y < size; y++) {
    raw.addByte(0);
    raw.add(rgba.sublist(y * size * 4, (y + 1) * size * 4));
  }
  List<int> chunk(String type, List<int> data) {
    final body = [...type.codeUnits, ...data];
    return [..._u32(data.length), ...body, ..._u32(_crc(body))];
  }

  return [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
    ...chunk('IHDR', [..._u32(size), ..._u32(size), 8, 6, 0, 0, 0]),
    ...chunk('IDAT', ZLibCodec(level: 9).encode(raw.toBytes())),
    ...chunk('IEND', []),
  ];
}

List<int> _u32(int v) => [
  (v >> 24) & 255,
  (v >> 16) & 255,
  (v >> 8) & 255,
  v & 255,
];

final _table = List<int>.generate(256, (n) {
  var c = n;
  for (var k = 0; k < 8; k++) {
    c = c & 1 != 0 ? 0xEDB88320 ^ (c >> 1) : c >> 1;
  }
  return c;
});

int _crc(List<int> bytes) {
  var c = 0xFFFFFFFF;
  for (final b in bytes) {
    c = _table[(c ^ b) & 255] ^ (c >> 8);
  }
  return c ^ 0xFFFFFFFF;
}

void write(String path, Grid g, int size, {int crop = 0}) {
  File(path)
    ..parent.createSync(recursive: true)
    ..writeAsBytesSync(png(rgba(g, size, crop: crop), size));
}

void main(List<String> args) {
  final pick = args.isEmpty ? 'door' : args.first;
  for (final MapEntry(key: name, value: make) in concepts.entries) {
    write('art_src/icon/$name.png', make(), 432);
  }
  final g = concepts[pick]!();
  const res = 'android/app/src/main/res';
  // Legacy square icons: the middle 32 x 32, so the scene fills them.
  for (final (dir, size) in [
    ('mdpi', 48),
    ('hdpi', 72),
    ('xhdpi', 96),
    ('xxhdpi', 144),
    ('xxxhdpi', 192),
  ]) {
    write('$res/mipmap-$dir/ic_launcher.png', g, size, crop: 2);
    // Adaptive icon layer: 108 dp, the whole 36 x 36.
    write('$res/mipmap-$dir/ic_launcher_foreground.png', g, size * 9 ~/ 4);
  }
  File('$res/mipmap-anydpi-v26/ic_launcher.xml')
    ..parent.createSync(recursive: true)
    ..writeAsStringSync('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
</adaptive-icon>
''');
  File('$res/values/ic_launcher_background.xml')
      .writeAsStringSync('''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#0C0A10</color>
</resources>
''');
  stdout.writeln('icon "$pick" installed; concepts in art_src/icon/');
}
