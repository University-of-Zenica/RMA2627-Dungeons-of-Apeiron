import 'dart:math' as math;

import 'palette.dart';
import 'room_blueprint.dart';
import 'room_templates.dart';
import 'seeded_random.dart';

/// A main-path room plus what can be reached from it.
class DungeonRoom {
  const DungeonRoom(this.blueprint, {this.optional, this.shop});
  final RoomBlueprint blueprint;

  /// Side room behind a portal.
  final RoomBlueprint? optional;

  /// The merchant's room behind every boss. It has no room number.
  final RoomBlueprint? shop;
}

/// An endless dungeon: rooms are generated when first asked for.
class DungeonPlan {
  DungeonPlan(this.seed);
  final int seed;
  final _rooms = <int, DungeonRoom>{};

  DungeonRoom room(int index) =>
      _rooms[index] ??= const DungeonGenerator().roomAt(seed, index);
}

/// Seeded, endless dungeon generation. Same seed → identical dungeon.
///
/// Rooms come in bundles of ten that share a building style and a colour
/// palette. The last room of a bundle holds a boss, every fifth one a
/// superboss. All 50 combat layouts appear before any is repeated.
class DungeonGenerator {
  const DungeonGenerator();

  static const bundleSize = 10;
  static const superEvery = 50;
  static const optionalChance = 0.3;

  DungeonPlan generate(int seed) => DungeonPlan(seed);

  static int bundleOf(int index) => index ~/ bundleSize;

  static RoomPurpose purposeFor(int index) => (index + 1) % superEvery == 0
      ? RoomPurpose.superboss
      : (index + 1) % bundleSize == 0
      ? RoomPurpose.boss
      : RoomPurpose.combat;

  /// Every style is used once before any comes back.
  static RoomTheme themeFor(int seed, int index) {
    final bundle = bundleOf(index);
    final n = RoomTheme.values.length;
    return SeededRandom.derived(seed, [
      606,
      bundle ~/ n,
    ]).shuffled(RoomTheme.values)[bundle % n];
  }

  static const _nouns = {
    RoomTheme.crypt: 'Catacombs',
    RoomTheme.drowned: 'Cisterns',
    RoomTheme.library: 'Archives',
    RoomTheme.forge: 'Foundry',
    RoomTheme.prison: 'Dungeons',
    RoomTheme.grotto: 'Hollows',
  };

  /// Title of a bundle, e.g. "The Ashen Catacombs".
  static String bundleName(RoomBlueprint bp) =>
      'The ${bp.palette.name} ${_nouns[bp.theme]}';

  DungeonRoom roomAt(int seed, int index) {
    final purpose = purposeFor(index);
    final main = generateRoom(seed, index, purpose);
    if (purpose.isBoss) {
      return DungeonRoom(
        main,
        shop: generateRoom(seed, index, RoomPurpose.shop),
      );
    }
    // Separate stream so side rooms never shift main-room generation.
    final r = SeededRandom.derived(seed, [index, 777]);
    if (index == 0 || !r.chance(optionalChance)) return DungeonRoom(main);
    return DungeonRoom(
      main,
      optional: generateRoom(
        seed,
        index,
        r.pick(const [
          RoomPurpose.treasure,
          RoomPurpose.shrine,
          RoomPurpose.challenge,
        ]),
      ),
    );
  }

  static final _combat = kRoomTemplates
      .where((t) => t.kind == TemplateKind.combat)
      .toList();

  /// Layout of the [n]-th combat room. The layouts are split into two halves
  /// that are shuffled separately each time around, so a layout never comes
  /// back within 25 combat rooms.
  static RoomTemplate _combatLayout(int seed, int n) {
    final all = SeededRandom.derived(seed, [31337]).shuffled(_combat);
    final half = all.length ~/ 2;
    final round = n ~/ all.length, at = n % all.length;
    final second = at >= half;
    return SeededRandom.derived(seed, [31338, round, second ? 1 : 0]).shuffled(
      second ? all.skip(half) : all.take(half),
    )[second ? at - half : at];
  }

  static double difficultyFor(int index) =>
      1 + 0.16 * index + 0.0028 * index * index;

  /// Builds one room from `(seed, index, purpose)` alone.
  RoomBlueprint generateRoom(int seed, int index, RoomPurpose purpose) {
    final r = SeededRandom.derived(seed, [index, purpose.index]);
    final RoomTemplate template;
    if (purpose == RoomPurpose.combat) {
      template = _combatLayout(seed, index - index ~/ bundleSize);
    } else {
      // Boss arenas also rotate without repeating back to back.
      final fitting = SeededRandom.derived(seed, [
        515,
        purpose.index,
      ]).shuffled(kRoomTemplates.where((t) => t.kind.name == purpose.name));
      template = fitting[bundleOf(index) % fitting.length];
    }

    final cells = _expand(template, mirrored: r.chance(0.5));
    final rows = cells.length, cols = cells.first.length;

    final spots = <TilePos>[];
    TilePos? boss;
    var spawn = const TilePos(1, 1);
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final p = TilePos(x, y);
        switch (cells[y][x]) {
          case 'e':
            spots.add(p);
            cells[y][x] = '.';
          case 'B':
            boss = p;
            cells[y][x] = '.';
          case 'I':
            spawn = p;
            cells[y][x] = '.';
          case 'X':
            cells[y][x] = 'D';
        }
      }
    }

    final waves = <List<TilePos>>[];
    if (purpose == RoomPurpose.combat || purpose == RoomPurpose.challenge) {
      final int count;
      if (purpose == RoomPurpose.challenge) {
        count = 3;
      } else if (index == 0) {
        count = 1;
      } else {
        count = index < 10 || r.chance(0.6) ? 2 : 3;
      }
      for (var w = 0; w < count; w++) {
        final size = math.min<int>(
          spots.length,
          4 + math.min<int>(4, index ~/ 8) + w,
        );
        waves.add(r.shuffled(spots).take(size).toList());
      }
    }

    final taken = {...spots, spawn, ?boss};
    final free = <TilePos>[
      for (var y = 1; y < rows - 1; y++)
        for (var x = 1; x < cols - 1; x++)
          if (cells[y][x] == '.' && !taken.contains(TilePos(x, y)))
            TilePos(x, y),
    ];
    // Clutter gathers along the walls, like swept debris.
    final byWall = free.where(
      (p) =>
          cells[p.y][p.x - 1] == '#' ||
          cells[p.y][p.x + 1] == '#' ||
          cells[p.y - 1][p.x] == '#' ||
          cells[p.y + 1][p.x] == '#',
    );
    final decorations = {
      ...r.shuffled(byWall).take(7 + r.nextInt(5)),
      ...r.shuffled(free).take(3),
    }.toList();

    return RoomBlueprint(
      index: index,
      purpose: purpose,
      templateId: template.id,
      name: template.name,
      theme: themeFor(seed, index),
      palette: DungeonPalette.forBundle(seed, bundleOf(index)),
      grid: [for (final row in cells) row.join()],
      playerSpawn: spawn,
      waves: waves,
      bossSpawn: purpose.isBoss ? boss : null,
      decorations: decorations,
      difficulty: difficultyFor(index),
    );
  }

  /// Pads ragged rows, optionally mirrors, and adds the outer wall.
  static List<List<String>> _expand(RoomTemplate t, {required bool mirrored}) {
    final width = t.rows.map((r) => r.length).reduce(math.max);
    List<String> line(String row) {
      final cells = row.padRight(width, '#').split('');
      return ['#', ...(mirrored ? cells.reversed : cells), '#'];
    }

    return [
      List.filled(width + 2, '#'),
      for (final row in t.rows) line(row),
      List.filled(width + 2, '#'),
    ];
  }
}
