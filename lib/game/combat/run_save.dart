/// A run paused after a boss fight. Continuing starts in the merchant's room
/// behind the boss of [room]. Pure data.
class RunSave {
  const RunSave({
    required this.seed,
    required this.room,
    required this.xp,
    required this.gold,
    required this.hp,
    required this.mp,
    required this.kills,
    this.blessings = 0,
    this.secondChances = 0,
    this.items = const {},
  });

  final int seed;

  /// Index of the last cleared boss room.
  final int room;
  final int xp;
  final int gold;
  final int hp;
  final int mp;
  final int kills;

  /// Attack gained at shrines.
  final int blessings;

  /// Lethal hits the trinket can still prevent.
  final int secondChances;
  final Map<String, int> items;

  Map<String, dynamic> toMap() => {
    'seed': seed,
    'room': room,
    'xp': xp,
    'gold': gold,
    'hp': hp,
    'mp': mp,
    'kills': kills,
    'blessings': blessings,
    'secondChances': secondChances,
    'items': items,
  };

  static RunSave? fromMap(Object? map) {
    if (map is! Map) return null;
    int n(String k) => (map[k] as num?)?.toInt() ?? 0;
    final items = map['items'];
    return RunSave(
      seed: n('seed'),
      room: n('room'),
      xp: n('xp'),
      gold: n('gold'),
      hp: n('hp'),
      mp: n('mp'),
      kills: n('kills'),
      blessings: n('blessings'),
      secondChances: n('secondChances'),
      items: {
        if (items is Map)
          for (final e in items.entries) '${e.key}': (e.value as num).toInt(),
      },
    );
  }
}

/// Aperon earned in the dungeon.
class AperonRules {
  const AperonRules._();
  static const freeRooms = 10;
  static const perBoss = 5;
  static const perSuperBoss = 25;

  /// For passing room number [room] (1-based).
  static int forRoom(int room) => room > freeRooms ? 1 : 0;
}
