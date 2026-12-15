import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../game/combat/gear.dart';
import '../../../game/combat/run_save.dart';
import '../../auth/data/auth_repository.dart';
import '../../social/data/social_repository.dart';

/// Base stats per class; gear and levels add to them.
enum CharacterClass {
  warrior(
    'Warrior',
    'Whirlwind',
    hp: 120,
    mp: 40,
    attack: 14,
    defense: 8,
    speed: 150,
  ),
  healer(
    'Healer',
    'Healing Aura',
    hp: 90,
    mp: 100,
    attack: 8,
    defense: 6,
    speed: 150,
  ),
  mage('Mage', 'Fireball', hp: 95, mp: 120, attack: 18, defense: 6, speed: 150),
  archer(
    'Archer',
    'Multishot',
    hp: 85,
    mp: 60,
    attack: 13,
    defense: 5,
    speed: 170,
  ),
  tank(
    'Tank',
    'Shield Wall',
    hp: 160,
    mp: 40,
    attack: 9,
    defense: 14,
    speed: 125,
  );

  const CharacterClass(
    this.displayName,
    this.abilityName, {
    required this.hp,
    required this.mp,
    required this.attack,
    required this.defense,
    required this.speed,
  });

  final String displayName;
  final String abilityName;
  final int hp;
  final int mp;
  final int attack;
  final int defense;
  final double speed;
}

/// One of the player's heroes. Aperon, gear and records belong to this hero
/// alone and are never shared with the others.
class PlayerCharacter {
  const PlayerCharacter({
    this.id = 'hero',
    required this.name,
    required this.characterClass,
    required this.country,
    this.level = 1,
    this.aperon = 0,
    this.bestRoom = 0,
    this.bossesSlain = 0,
    this.tint = 'crimson',
    this.ownedTints = const ['crimson'],
    this.gear = const [],
    this.worn = const [],
    this.run,
    this.guildId,
  });

  final String id;
  final String name;
  final CharacterClass characterClass;
  final String country;

  /// Highest level reached in a run.
  final int level;

  /// Currency for gear and colours.
  final int aperon;

  /// Highest room number reached.
  final int bestRoom;
  final int bossesSlain;
  final String tint;
  final List<String> ownedTints;

  /// Ids of bought gear, and of the pieces currently worn.
  final List<String> gear;
  final List<String> worn;

  /// Paused run, if any.
  final RunSave? run;
  final String? guildId;

  Loadout get loadout => Loadout.of(characterClass, worn);

  bool owns(GearItem item) => item.price == 0 || gear.contains(item.id);

  PlayerCharacter copyWith({
    int? level,
    int? aperon,
    int? bestRoom,
    int? bossesSlain,
    String? tint,
    List<String>? ownedTints,
    List<String>? gear,
    List<String>? worn,
    RunSave? run,
    bool clearRun = false,
    String? guildId,
    bool clearGuild = false,
  }) => PlayerCharacter(
    id: id,
    name: name,
    characterClass: characterClass,
    country: country,
    level: level ?? this.level,
    aperon: aperon ?? this.aperon,
    bestRoom: bestRoom ?? this.bestRoom,
    bossesSlain: bossesSlain ?? this.bossesSlain,
    tint: tint ?? this.tint,
    ownedTints: ownedTints ?? this.ownedTints,
    gear: gear ?? this.gear,
    worn: worn ?? this.worn,
    run: clearRun ? null : (run ?? this.run),
    guildId: clearGuild ? null : (guildId ?? this.guildId),
  );

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'class': characterClass.name,
    'country': country,
    'level': level,
    'aperon': aperon,
    'bestRoom': bestRoom,
    'bossesSlain': bossesSlain,
    'tint': tint,
    'ownedTints': ownedTints,
    'gear': gear,
    'worn': worn,
    'run': run?.toMap(),
    'guildId': guildId,
  };

  static PlayerCharacter fromMap(Map<String, dynamic> m) {
    int n(String k, int or) => (m[k] as num?)?.toInt() ?? or;
    List<String>? list(String k) =>
        (m[k] as List?)?.map((e) => e as String).toList();
    return PlayerCharacter(
      id: m['id'] as String? ?? 'hero',
      name: m['name'] as String,
      characterClass: CharacterClass.values.firstWhere(
        (c) => c.name == m['class'],
        orElse: () => CharacterClass.warrior,
      ),
      country: m['country'] as String? ?? 'Other',
      level: n('level', 1),
      aperon: n('aperon', 0),
      bestRoom: n('bestRoom', 0),
      bossesSlain: n('bossesSlain', 0),
      tint: m['tint'] as String? ?? 'crimson',
      ownedTints: list('ownedTints') ?? const ['crimson'],
      gear: list('gear') ?? const [],
      worn: list('worn') ?? const [],
      run: RunSave.fromMap(m['run']),
      guildId: m['guildId'] as String?,
    );
  }
}

/// All heroes of one player and which of them is selected.
class HeroRoster {
  const HeroRoster([this.heroes = const [], this.activeId]);

  static const maxHeroes = 8;

  final List<PlayerCharacter> heroes;
  final String? activeId;

  PlayerCharacter? get active {
    for (final h in heroes) {
      if (h.id == activeId) return h;
    }
    return heroes.firstOrNull;
  }

  bool get isFull => heroes.length >= maxHeroes;

  /// Replaces the hero with the same id, or adds it.
  HeroRoster put(PlayerCharacter hero, {bool select = false}) {
    final known = heroes.any((h) => h.id == hero.id);
    return HeroRoster([
      for (final h in heroes) h.id == hero.id ? hero : h,
      if (!known) hero,
    ], select ? hero.id : activeId);
  }

  HeroRoster without(String id) => HeroRoster([
    for (final h in heroes)
      if (h.id != id) h,
  ], activeId);

  /// Reads the stored roster. Accounts from before there were several heroes
  /// have a single `hero` entry.
  static HeroRoster fromUser(Map<String, dynamic>? data) {
    final list = data?['heroes'];
    if (list is List) {
      return HeroRoster([
        for (final m in list)
          PlayerCharacter.fromMap(Map<String, dynamic>.from(m as Map)),
      ], data?['activeHero'] as String?);
    }
    final old = data?['hero'];
    return old is Map
        ? HeroRoster([PlayerCharacter.fromMap(Map<String, dynamic>.from(old))])
        : const HeroRoster();
  }
}

/// Persists the heroes per user. Firestore implementation below.
abstract class CharacterRepository {
  Future<HeroRoster> load(String uid);
  Future<void> save(String uid, HeroRoster roster);
}

/// LOCAL DEVELOPMENT ONLY: in-memory storage.
class LocalCharacterRepository implements CharacterRepository {
  final Map<String, HeroRoster> _rosters = {};
  @override
  Future<HeroRoster> load(String uid) async =>
      _rosters[uid] ?? const HeroRoster();
  @override
  Future<void> save(String uid, HeroRoster roster) async =>
      _rosters[uid] = roster;
}

class FirestoreCharacterRepository implements CharacterRepository {
  FirestoreCharacterRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  @override
  Future<HeroRoster> load(String uid) async => HeroRoster.fromUser(
    (await _db.collection('users').doc(uid).get()).data(),
  );

  @override
  Future<void> save(String uid, HeroRoster roster) =>
      _db.collection('users').doc(uid).set({
        'heroes': [for (final h in roster.heroes) h.toMap()],
        'activeHero': roster.active?.id,
      }, SetOptions(merge: true));
}

final characterRepositoryProvider = Provider<CharacterRepository>(
  (_) => LocalCharacterRepository(),
);

class RosterController extends Notifier<HeroRoster> {
  /// Whether the stored heroes were read. Until then nothing may be written,
  /// or a failed load would wipe them.
  bool _loaded = false;

  @override
  HeroRoster build() => const HeroRoster();

  HeroRoster get roster => state;

  Future<void> load(String uid) async {
    _loaded = false;
    state = const HeroRoster();
    try {
      state = await ref.read(characterRepositoryProvider).load(uid);
      _loaded = true;
    } catch (_) {
      // Offline: play on, the next save tries again.
    }
  }

  void clear() {
    _loaded = false;
    state = const HeroRoster();
  }

  /// Adds a new hero and selects it.
  void create(PlayerCharacter character) {
    if (state.isFull) return;
    final hero = PlayerCharacter(
      id: 'h${DateTime.now().microsecondsSinceEpoch}',
      name: character.name,
      characterClass: character.characterClass,
      country: character.country,
      guildId: character.guildId,
    );
    _set(state.put(hero, select: true));
  }

  void update(PlayerCharacter hero) => _set(state.put(hero));

  void select(String id) => _set(HeroRoster(state.heroes, id));

  void delete(String id) => _set(state.without(id));

  void _set(HeroRoster roster) {
    state = roster;
    _persist();
  }

  Future<void> _persist() async {
    final user = ref.read(authControllerProvider);
    if (user == null) return;
    final repo = ref.read(characterRepositoryProvider);
    try {
      if (!_loaded) {
        var merged = await repo.load(user.uid);
        for (final h in state.heroes) {
          merged = merged.put(h);
        }
        state = HeroRoster(merged.heroes, state.activeId ?? merged.activeId);
        _loaded = true;
      }
      await repo.save(user.uid, state);
    } catch (_) {}
    if (state.heroes.isEmpty) return;
    // The leaderboard shows each player's furthest hero.
    submitToLeaderboard(
      ref,
      state.heroes.reduce((a, b) => b.bestRoom > a.bestRoom ? b : a),
    );
  }
}

final rosterProvider = NotifierProvider<RosterController, HeroRoster>(
  RosterController.new,
);

/// The selected hero.
final characterProvider = Provider<PlayerCharacter?>(
  (ref) => ref.watch(rosterProvider).active,
);
