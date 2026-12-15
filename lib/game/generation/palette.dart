import 'seeded_random.dart';

/// All colours (ARGB) of one bundle of ten rooms, generated from the seed.
///
/// Floors stay dark and muted so monsters and red danger marks always stand
/// out; monsters get hues far away from the floor's.
class DungeonPalette {
  const DungeonPalette._({
    required this.name,
    required this.floorHue,
    required this.floor,
    required this.floorLight,
    required this.floorDark,
    required this.grout,
    required this.edgeFloor,
    required this.inlay,
    required this.wallTop,
    required this.wallTopDark,
    required this.trim,
    required this.trimDark,
    required this.brick,
    required this.brickLight,
    required this.brickDark,
    required this.pit,
    required this.pitLight,
    required this.light,
    required this.ambient,
    required this.banner,
    required this.mote,
    required this.mobColors,
  });

  /// Adjective used in the bundle's title, e.g. "Ashen".
  final String name;
  final double floorHue;
  final int floor, floorLight, floorDark, grout, edgeFloor, inlay;
  final int wallTop, wallTopDark, trim, trimDark;
  final int brick, brickLight, brickDark;
  final int pit, pitLight, banner, mote;

  /// Torch light and the darkness between the lights (with alpha).
  final int light, ambient;

  /// Tint candidates for monsters.
  final List<int> mobColors;

  /// Hand-picked moods: name, floor hue, wall hue, accent hue, saturation.
  static const _moods = <(String, double, double, double, double)>[
    ('Ashen', 30, 20, 8, 0.07),
    ('Mossy', 105, 130, 45, 0.17),
    ('Blood-Stained', 358, 12, 45, 0.19),
    ('Frozen', 208, 215, 190, 0.20),
    ('Violet', 272, 262, 320, 0.17),
    ('Drowned', 180, 192, 35, 0.20),
    ('Rusted', 20, 28, 175, 0.21),
    ('Moonlit', 226, 235, 48, 0.18),
    ('Sandstone', 38, 33, 205, 0.19),
    ('Sable', 250, 300, 355, 0.06),
    ('Verdigris', 160, 25, 28, 0.18),
    ('Plum', 320, 280, 42, 0.16),
    ('Slate', 212, 25, 12, 0.10),
    ('Umber', 25, 215, 200, 0.18),
  ];

  static const moodCount = 14;

  factory DungeonPalette.forBundle(int seed, int bundle) {
    // Every mood appears once before any repeats.
    final order = SeededRandom.derived(seed, [
      4242,
      bundle ~/ moodCount,
    ]).shuffled(_moods);
    final (name, fh, wh, ah, sat) = order[bundle % moodCount];
    final r = SeededRandom.derived(seed, [4243, bundle]);
    double jitter(double by) => (r.nextDouble() * 2 - 1) * by;

    final floorHue = fh + jitter(9);
    final wallHue = wh + jitter(12);
    final accent = ah + jitter(12);
    final s = sat * (0.85 + r.nextDouble() * 0.35);
    final l = 0.325 + jitter(0.022);
    final wl = 0.355 + jitter(0.03);
    final coldFlames = r.chance(0.3);

    return DungeonPalette._(
      name: name,
      floorHue: floorHue % 360,
      floor: hsl(floorHue, s, l),
      floorLight: hsl(floorHue, s, l + 0.08),
      floorDark: hsl(floorHue, s, l - 0.075),
      grout: hsl(floorHue, s, l - 0.16),
      edgeFloor: hsl(floorHue, s * 0.9, l - 0.055),
      inlay: hsl(accent, 0.30, l + 0.045),
      wallTop: hsl(wallHue, s * 1.1, wl - 0.16),
      wallTopDark: hsl(wallHue, s * 1.1, wl - 0.22),
      trim: hsl(wallHue, s * 0.8, wl + 0.2),
      trimDark: hsl(wallHue, s * 0.8, wl + 0.06),
      brick: hsl(wallHue, s * 1.35, wl),
      brickLight: hsl(wallHue, s * 1.2, wl + 0.1),
      brickDark: hsl(wallHue, s * 1.2, wl - 0.15),
      pit: hsl(floorHue, s, 0.05),
      pitLight: hsl(floorHue, s, 0.16),
      light: coldFlames
          ? hsl(accent < 60 ? 190 : accent, 0.75, 0.72)
          : hsl(34 + jitter(8), 1, 0.66),
      ambient: 0x7C000000 | (hsl(floorHue, 0.5, 0.05) & 0xFFFFFF),
      banner: hsl(accent, 0.45, 0.34),
      mote: hsl(accent, 0.35, 0.7),
      mobColors: [
        // Opposite the floor, then both neighbours of the opposite.
        for (final offset in const [180.0, 130.0, 230.0, 95.0, 265.0])
          hsl(floorHue + offset + jitter(12), 0.42, 0.62),
      ],
    );
  }

  static int hsl(double h, double s, double l) {
    h = h % 360;
    s = s.clamp(0, 1);
    l = l.clamp(0, 1);
    final a = s * (l < 0.5 ? l : 1 - l);
    int f(double n) {
      final k = (n + h / 30) % 12;
      var m = k - 3 < 9 - k ? k - 3 : 9 - k;
      m = m.clamp(-1, 1);
      return ((l - a * m) * 255).round().clamp(0, 255);
    }

    return 0xFF000000 | f(0) << 16 | f(8) << 8 | f(4);
  }
}
