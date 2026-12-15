import 'dart:math' as math;

import '../generation/dungeon_generator.dart';
import '../generation/seeded_random.dart';

/// Movement/attack behaviours shared by all enemy types.
enum EnemyBehavior {
  /// Walks up and swings, [EnemyType.swings] times in a row.
  chase,

  /// Jumps onto a marked spot.
  leap,

  /// Keeps its distance and shoots.
  kite,

  /// Charges in a straight line, [EnemyType.swings] times in a row.
  dash,

  /// Runs in and blows itself up.
  explode,

  /// Vanishes and strikes from behind.
  blink,

  /// Stays back and calls [EnemyType.minion]s.
  summon,

  /// Stays back and mends its allies.
  heal,

  /// Bombards the ground around the hero.
  lob,

  /// Drifts along and fires rings of shots.
  turret,

  /// Smashes the ground all around itself.
  slam,
}

/// Status effect applied to the player on hit.
enum HitEffect { none, poison, slow }

/// Look of an enemy projectile.
enum ShotKind { arrow, orb, venom, fire }

/// What an enemy leaves behind.
enum DeathEffect { none, blast, pool, split }

/// Stronger enemy variants with one twist each.
enum EliteKind {
  none('', 0xFFFFFFFF),

  /// Moves and attacks faster.
  frenzied('Frenzied', 0xFFE0453A),

  /// Takes less damage and cannot be staggered.
  stalwart('Stalwart', 0xFF6FA8DC),

  /// Explodes shortly after death.
  volatile('Volatile', 0xFFF0A030);

  const EliteKind(this.label, this.color);
  final String label;
  final int color;
}

/// Data-driven enemy definition. Pure Dart, no Flame imports.
class EnemyType {
  const EnemyType(
    this.id,
    this.name, {
    required this.sprite,
    required this.behavior,
    required this.hp,
    required this.damage,
    required this.speed,
    required this.color,
    this.radius = 10,
    this.effect = HitEffect.none,
    this.xp = 10,
    this.depth = 0,
    this.title = '',
    this.windup = 0.45,
    this.reach = 36,
    this.swings = 1,
    this.shot = ShotKind.orb,
    this.shots = 1,
    this.spread = 0.3,
    this.shotSpeed = 150,
    this.dashSpeed = 380,
    this.dashTime = 0.32,
    this.wallStun = false,
    this.guard = 0,
    this.drain = 0,
    this.steady = false,
    this.pack = false,
    this.minion = '',
    this.onDeath = DeathEffect.none,
  });

  final String id;
  final String name;

  /// Sprite base name (see `GameArt`).
  final String sprite;
  final EnemyBehavior behavior;
  final int hp;
  final int damage;
  final double speed;
  final int color; // ARGB, used without art and for effects
  final double radius;
  final HitEffect effect;
  final int xp;

  /// First room index this type can appear in.
  final int depth;

  /// Bosses only: line below the name in the intro.
  final String title;

  final double windup;
  final double reach;
  final int swings;
  final ShotKind shot;
  final int shots;
  final double spread;
  final double shotSpeed;
  final double dashSpeed;
  final double dashTime;

  /// Knocks itself out when it charges into a wall.
  final bool wallStun;

  /// Share of damage blocked from the front while not attacking.
  final double guard;

  /// Share of its health regained by a hit.
  final double drain;

  /// Cannot be staggered or pushed.
  final bool steady;

  /// Spawns in pairs.
  final bool pack;
  final String minion;
  final DeathEffect onDeath;

  /// Fights hand to hand (as opposed to shooting or supporting).
  bool get isMelee => const {
    EnemyBehavior.chase,
    EnemyBehavior.leap,
    EnemyBehavior.dash,
    EnemyBehavior.blink,
    EnemyBehavior.slam,
    EnemyBehavior.explode,
  }.contains(behavior);
}

/// The 30 ordinary monsters, grouped by the depth where they first appear.
const kEnemyTypes = <EnemyType>[
  // ---- rooms 1+ ----
  EnemyType(
    'shambler',
    'Shambler',
    sprite: 'tc_zombie',
    behavior: EnemyBehavior.chase,
    hp: 58,
    damage: 14,
    speed: 52,
    color: 0xFF5E8A6A,
    windup: 0.6,
    reach: 38,
    xp: 12,
  ),
  EnemyType(
    'ghoul',
    'Crypt Ghoul',
    sprite: 'tiny_zombie',
    behavior: EnemyBehavior.chase,
    hp: 24,
    damage: 8,
    speed: 105,
    color: 0xFF7A8A6A,
    radius: 8,
    windup: 0.28,
    reach: 26,
    pack: true,
    xp: 8,
  ),
  EnemyType(
    'skeleton',
    'Skeleton',
    sprite: 'skelet',
    behavior: EnemyBehavior.chase,
    hp: 48,
    damage: 13,
    speed: 72,
    color: 0xFFD8D0BC,
    xp: 12,
  ),
  EnemyType(
    'archer',
    'Goblin Archer',
    sprite: 'goblin',
    behavior: EnemyBehavior.kite,
    hp: 32,
    damage: 12,
    speed: 62,
    color: 0xFF8AA858,
    windup: 0.55,
    shot: ShotKind.arrow,
    shotSpeed: 290,
    xp: 14,
  ),
  EnemyType(
    'imp',
    'Cinder Imp',
    sprite: 'imp',
    behavior: EnemyBehavior.explode,
    hp: 26,
    damage: 24,
    speed: 112,
    color: 0xFFD2601F,
    radius: 9,
    windup: 0.6,
    onDeath: DeathEffect.blast,
    xp: 15,
  ),
  EnemyType(
    'slime',
    'Grave Slime',
    sprite: 'tc_slime',
    behavior: EnemyBehavior.chase,
    hp: 44,
    damage: 11,
    speed: 56,
    color: 0xFF5A5F78,
    radius: 11,
    windup: 0.5,
    reach: 30,
    minion: 'slimelet',
    onDeath: DeathEffect.split,
    xp: 12,
  ),
  EnemyType(
    'cultist',
    'Cultist',
    sprite: 'necromancer',
    behavior: EnemyBehavior.kite,
    hp: 40,
    damage: 10,
    speed: 55,
    color: 0xFF6A3A7A,
    effect: HitEffect.slow,
    windup: 0.7,
    shots: 3,
    spread: 0.32,
    shotSpeed: 125,
    xp: 16,
  ),
  EnemyType(
    'fiend',
    'Horned Fiend',
    sprite: 'chort',
    behavior: EnemyBehavior.dash,
    hp: 52,
    damage: 15,
    speed: 92,
    color: 0xFFA8483A,
    radius: 11,
    windup: 0.4,
    xp: 18,
  ),
  EnemyType(
    'brute',
    'Orc Brute',
    sprite: 'orc_warrior',
    behavior: EnemyBehavior.dash,
    hp: 80,
    damage: 20,
    speed: 62,
    color: 0xFF6A8A4A,
    radius: 12,
    windup: 0.7,
    dashSpeed: 330,
    dashTime: 1,
    wallStun: true,
    xp: 20,
  ),
  EnemyType(
    'lurker',
    'Bog Lurker',
    sprite: 'swampy',
    behavior: EnemyBehavior.leap,
    hp: 34,
    damage: 10,
    speed: 80,
    color: 0xFF4F6B3A,
    radius: 9,
    effect: HitEffect.poison,
    windup: 0.5,
    reach: 26,
    xp: 13,
  ),
  // ---- rooms 11+ ----
  EnemyType(
    'knight',
    'Fallen Knight',
    sprite: 'tc_knight',
    behavior: EnemyBehavior.chase,
    hp: 66,
    damage: 15,
    speed: 58,
    color: 0xFFA8B0C0,
    radius: 11,
    windup: 0.55,
    reach: 40,
    guard: 0.75,
    depth: 10,
    xp: 22,
  ),
  EnemyType(
    'watcher',
    'Watcher',
    sprite: 'tc_eye',
    behavior: EnemyBehavior.turret,
    hp: 46,
    damage: 10,
    speed: 38,
    color: 0xFFD06070,
    radius: 11,
    windup: 0.7,
    shots: 8,
    shotSpeed: 110,
    depth: 10,
    xp: 22,
  ),
  EnemyType(
    'wraith',
    'Wraith',
    sprite: 'tc_wraith',
    behavior: EnemyBehavior.blink,
    hp: 40,
    damage: 14,
    speed: 66,
    color: 0xFF5A5F78,
    windup: 0.5,
    reach: 36,
    depth: 10,
    xp: 20,
  ),
  EnemyType(
    'mummy',
    'Mummy',
    sprite: 'tc_mummy',
    behavior: EnemyBehavior.chase,
    hp: 84,
    damage: 13,
    speed: 48,
    color: 0xFFB8BCC8,
    effect: HitEffect.slow,
    windup: 0.55,
    swings: 2,
    depth: 10,
    xp: 20,
  ),
  EnemyType(
    'shaman',
    'Orc Shaman',
    sprite: 'orc_shaman',
    behavior: EnemyBehavior.heal,
    hp: 44,
    damage: 11,
    speed: 60,
    color: 0xFF5A9A6A,
    windup: 0.8,
    shot: ShotKind.venom,
    shotSpeed: 170,
    depth: 10,
    xp: 24,
  ),
  EnemyType(
    'sporecap',
    'Sporecap',
    sprite: 'tc_mushroom',
    behavior: EnemyBehavior.lob,
    hp: 42,
    damage: 10,
    speed: 44,
    color: 0xFFC05050,
    effect: HitEffect.poison,
    windup: 0.6,
    onDeath: DeathEffect.pool,
    depth: 10,
    xp: 18,
  ),
  EnemyType(
    'raider',
    'Masked Raider',
    sprite: 'masked_orc',
    behavior: EnemyBehavior.kite,
    hp: 54,
    damage: 16,
    speed: 74,
    color: 0xFF8A9A6A,
    windup: 0.45,
    shot: ShotKind.arrow,
    shots: 2,
    spread: 0.16,
    shotSpeed: 260,
    depth: 10,
    xp: 20,
  ),
  // ---- rooms 21+ ----
  EnemyType(
    'vampire',
    'Vampire Thrall',
    sprite: 'tc_vampire',
    behavior: EnemyBehavior.dash,
    hp: 62,
    damage: 14,
    speed: 96,
    color: 0xFFB84048,
    windup: 0.38,
    dashSpeed: 420,
    dashTime: 0.3,
    drain: 0.25,
    depth: 20,
    xp: 26,
  ),
  EnemyType(
    'bonecaller',
    'Bonecaller',
    sprite: 'wogol',
    behavior: EnemyBehavior.summon,
    hp: 52,
    damage: 11,
    speed: 50,
    color: 0xFFA89878,
    windup: 0.9,
    minion: 'skeleton',
    shotSpeed: 140,
    depth: 20,
    xp: 30,
  ),
  EnemyType(
    'gargoyle',
    'Gargoyle',
    sprite: 'tc_gargoyle',
    behavior: EnemyBehavior.leap,
    hp: 90,
    damage: 18,
    speed: 64,
    color: 0xFF8A90A0,
    radius: 12,
    windup: 0.65,
    reach: 44,
    steady: true,
    depth: 20,
    xp: 28,
  ),
  EnemyType(
    'banshee',
    'Banshee',
    sprite: 'tc_ghost',
    behavior: EnemyBehavior.turret,
    hp: 48,
    damage: 11,
    speed: 72,
    color: 0xFF60C890,
    effect: HitEffect.slow,
    windup: 0.8,
    shots: 12,
    shotSpeed: 135,
    depth: 20,
    xp: 26,
  ),
  EnemyType(
    'hag',
    'Bog Hag',
    sprite: 'tc_hag',
    behavior: EnemyBehavior.lob,
    hp: 50,
    damage: 13,
    speed: 48,
    color: 0xFF6A8A90,
    effect: HitEffect.poison,
    windup: 0.7,
    shots: 3,
    depth: 20,
    xp: 26,
  ),
  EnemyType(
    'werewolf',
    'Werewolf',
    sprite: 'tc_werewolf',
    behavior: EnemyBehavior.dash,
    hp: 72,
    damage: 14,
    speed: 104,
    color: 0xFF8A94A8,
    radius: 11,
    windup: 0.4,
    swings: 3,
    dashSpeed: 400,
    dashTime: 0.26,
    depth: 20,
    xp: 28,
  ),
  EnemyType(
    'flameskull',
    'Flameskull',
    sprite: 'tc_flameskull',
    behavior: EnemyBehavior.kite,
    hp: 44,
    damage: 12,
    speed: 80,
    color: 0xFFF09030,
    windup: 0.5,
    shot: ShotKind.fire,
    shots: 4,
    spread: 0.22,
    shotSpeed: 190,
    depth: 20,
    xp: 24,
  ),
  // ---- rooms 31+ ----
  EnemyType(
    'golem',
    'Stone Golem',
    sprite: 'tc_golem',
    behavior: EnemyBehavior.slam,
    hp: 150,
    damage: 20,
    speed: 40,
    color: 0xFF8A90A0,
    radius: 14,
    windup: 0.85,
    reach: 62,
    steady: true,
    depth: 30,
    xp: 38,
  ),
  EnemyType(
    'doomguard',
    'Doomguard',
    sprite: 'tc_doomguard',
    behavior: EnemyBehavior.chase,
    hp: 96,
    damage: 18,
    speed: 64,
    color: 0xFFB08040,
    radius: 12,
    windup: 0.5,
    reach: 46,
    swings: 2,
    guard: 0.6,
    depth: 30,
    xp: 34,
  ),
  EnemyType(
    'ember',
    'Ember Spirit',
    sprite: 'tc_fire',
    behavior: EnemyBehavior.lob,
    hp: 56,
    damage: 15,
    speed: 70,
    color: 0xFFF0A030,
    windup: 0.55,
    shots: 4,
    onDeath: DeathEffect.blast,
    depth: 30,
    xp: 30,
  ),
  EnemyType(
    'reaver',
    'Hobgoblin Reaver',
    sprite: 'tc_hobgoblin',
    behavior: EnemyBehavior.chase,
    hp: 78,
    damage: 13,
    speed: 98,
    color: 0xFF5A9A60,
    radius: 11,
    windup: 0.35,
    reach: 38,
    swings: 3,
    depth: 30,
    xp: 30,
  ),
  EnemyType(
    'wight',
    'Reaper Wight',
    sprite: 'tc_wight',
    behavior: EnemyBehavior.blink,
    hp: 70,
    damage: 19,
    speed: 60,
    color: 0xFF606880,
    windup: 0.6,
    reach: 50,
    drain: 0.15,
    depth: 30,
    xp: 32,
  ),
  EnemyType(
    'gorgon',
    'Gorgon',
    sprite: 'tc_gorgon',
    behavior: EnemyBehavior.kite,
    hp: 64,
    damage: 17,
    speed: 56,
    color: 0xFF50B080,
    effect: HitEffect.slow,
    windup: 0.7,
    shot: ShotKind.venom,
    shotSpeed: 340,
    depth: 30,
    xp: 30,
  ),
];

/// Spawned by other monsters only.
const kMinionTypes = <EnemyType>[
  EnemyType(
    'slimelet',
    'Slimelet',
    sprite: 'tc_slimelet',
    behavior: EnemyBehavior.chase,
    hp: 14,
    damage: 7,
    speed: 88,
    color: 0xFF5A5F78,
    radius: 8,
    windup: 0.35,
    reach: 24,
    xp: 3,
  ),
];

EnemyType enemyTypeById(String id) =>
    [...kEnemyTypes, ...kMinionTypes].firstWhere((t) => t.id == id);

/// Which monsters roam a bundle of ten rooms.
class EnemyRoster {
  const EnemyRoster._();

  static const size = 7;

  /// Seven types, the melee ones first. Newly unlocked types are favoured, and
  /// at most three of them fight from a distance.
  static List<EnemyType> forBundle(int seed, int bundle) {
    final first = bundle * DungeonGenerator.bundleSize;
    final r = SeededRandom.derived(seed, [808, bundle]);
    final fresh = r.shuffled(
      kEnemyTypes.where((t) => t.depth == first && bundle > 0),
    );
    final older = r.shuffled(kEnemyTypes.where((t) => t.depth < first));
    final pool = bundle == 0
        ? r.shuffled(kEnemyTypes.where((t) => t.depth == 0))
        : [...fresh.take(4), ...older, ...fresh.skip(4)];
    final melee = <EnemyType>[], ranged = <EnemyType>[];
    for (final t in pool) {
      if (melee.length + ranged.length == size) break;
      if (t.isMelee && melee.length < size - 2) melee.add(t);
      if (!t.isMelee && ranged.length < 3) ranged.add(t);
    }
    // Plain fighters lead, so the first rooms stay simple.
    melee.sort((a, b) => a.behavior.index - b.behavior.index);
    return [
      ...melee.take(2),
      ...ranged.take(1),
      ...melee.skip(2),
      ...ranged.skip(1),
    ];
  }

  /// Type for one spawn slot; a bundle opens up to all its types over the
  /// first rooms.
  static EnemyType pick(int seed, int index, int slot, int roll) {
    final bundle = DungeonGenerator.bundleOf(index);
    final roster = forBundle(seed, bundle);
    final open = math.min(
      roster.length,
      (bundle == 0 ? 2 : 5) + index % DungeonGenerator.bundleSize,
    );
    return roster[(roll + slot) % open];
  }
}

/// Combat formulas, kept pure so they can be unit-tested.
class CombatMath {
  const CombatMath._();

  /// Damage after defence; always at least 1.
  static int damageAfterDefense(int attack, int defense) =>
      math.max(1, attack - (defense ~/ 2));

  /// Enemy damage grows more slowly than enemy health.
  static double damageDifficulty(double difficulty) =>
      1 + (difficulty - 1) * 0.6;

  /// Enemy stat scaled by room difficulty.
  static int scale(int base, double difficulty) =>
      math.max(1, (base * difficulty).round());
}
