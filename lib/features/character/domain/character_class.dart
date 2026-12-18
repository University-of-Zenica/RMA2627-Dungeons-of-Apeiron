import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../game/combat/gear.dart';
import '../../../game/combat/run_save.dart';
import '../../../game/combat/upgrades.dart';
import '../../auth/data/auth_repository.dart';
import '../../social/data/social_repository.dart';

/// Base stats per class; gear and levels add to them.
enum CharacterClass {
  warrior(
    'Warrior',
    'Shoulder Charge',
    hp: 120,
    mp: 40,
    attack: 14,
    defense: 8,
    speed: 150,
  ),
  healer(
    'Healer',
    'Wisp Form',
    hp: 90,
    mp: 100,
    attack: 8,
    defense: 6,
    speed: 150,
  ),
  mage('Mage', 'Blink', hp: 95, mp: 120, attack: 18, defense: 6, speed: 150),
  archer(
    'Archer',
    'Tumble',
    hp: 85,
    mp: 60,
    attack: 13,
    defense: 5,
    speed: 170,
  ),
  tank('Tank', 'Bulwark', hp: 160, mp: 40, attack: 9, defense: 14, speed: 125);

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

  /// The class's own move (second button); the skill comes from the weapon.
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
    this.uiSkin = 'stone',
    this.ownedSkins = const ['stone'],
    this.gear = const [],
    this.worn = const [],
    this.run,
    this.coopRuns = const [],
    this.guildId,
    this.upgrades = const HeroUpgrades(),
  });

  final String id;

  /// Bought skill tree nodes and root levels.
  final HeroUpgrades upgrades;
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

  /// Interface skin (menus and HUD) and the skins bought with Aperon.
  final String uiSkin;
  final List<String> ownedSkins;

  /// Ids of bought gear, and of the pieces currently worn.
  final List<String> gear;
  final List<String> worn;

  /// Paused run, if any.
  final RunSave? run;

  /// This hero's part of paused co-op sessions, newest first.
  final List<CoopRunSave> coopRuns;
  final String? guildId;

  /// Most co-op sessions a hero keeps.
  static const maxCoopRuns = 6;

  CoopRunSave? coopRun(String sessionId) {
    for (final c in coopRuns) {
      if (c.id == sessionId) return c;
    }
    return null;
  }

  /// Stores [save], replacing an older one of the same session.
  PlayerCharacter withCoopRun(CoopRunSave save) => copyWith(
    coopRuns: [
      save,
      for (final c in coopRuns)
        if (c.id != save.id) c,
    ].take(maxCoopRuns).toList(),
  );

  PlayerCharacter withoutCoopRun(String sessionId) => copyWith(
    coopRuns: [
      for (final c in coopRuns)
        if (c.id != sessionId) c,
    ],
  );

  Loadout get loadout => Loadout.of(characterClass, worn);

  bool owns(GearItem item) => item.price == 0 || gear.contains(item.id);

  PlayerCharacter copyWith({
    int? level,
    int? aperon,
    int? bestRoom,
    int? bossesSlain,
    String? tint,
    List<String>? ownedTints,
    String? uiSkin,
    List<String>? ownedSkins,
    List<String>? gear,
    List<String>? worn,
    RunSave? run,
    bool clearRun = false,
    List<CoopRunSave>? coopRuns,
    String? guildId,
    bool clearGuild = false,
    HeroUpgrades? upgrades,
  }) => PlayerCharacter(
    upgrades: upgrades ?? this.upgrades,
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
    uiSkin: uiSkin ?? this.uiSkin,
    ownedSkins: ownedSkins ?? this.ownedSkins,
    gear: gear ?? this.gear,
    worn: worn ?? this.worn,
    run: clearRun ? null : (run ?? this.run),
    coopRuns: coopRuns ?? this.coopRuns,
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
    'uiSkin': uiSkin,
    'ownedSkins': ownedSkins,
    'gear': gear,
    'worn': worn,
    'run': run?.toMap(),
    'coopRuns': [for (final c in coopRuns) c.toMap()],
    'guildId': guildId,
    'trees': upgrades.toMap(),
  };

  /// Stone became the free skin after wood: heroes from before that keep
  /// the wood they had and get stone on top.
  static (String, List<String>) _skins(String? worn, List<String>? owned) {
    if (owned != null && owned.contains('stone')) {
      return (worn ?? 'stone', owned);
    }
    final had = owned ?? const ['wood'];
    final onlyWood = had.length == 1 && had.first == 'wood';
    return (onlyWood || worn == null ? 'stone' : worn, ['stone', ...had]);
  }

  static PlayerCharacter fromMap(Map<String, dynamic> m) {
    int n(String k, int or) => (m[k] as num?)?.toInt() ?? or;
    List<String>? list(String k) => switch (m[k]) {
      final List l => [
        for (final e in l)
          if (e is String) e,
      ],
      _ => null,
    };
    final skins = _skins(m['uiSkin'] as String?, list('ownedSkins'));
    final coop = m['coopRuns'];
    // Heroes saved before the skill tree start over: weapons and class moves
    // work differently now (decided 2026-12-18). Name, class, looks, guild
    // and skins stay; level, Aperon, records, gear and paused runs go.
    if (m['trees'] == null) {
      return PlayerCharacter(
        id: m['id'] as String? ?? 'hero',
        name: m['name'] as String? ?? 'Hero',
        characterClass: CharacterClass.values.firstWhere(
          (c) => c.name == m['class'],
          orElse: () => CharacterClass.warrior,
        ),
        country: m['country'] as String? ?? 'Other',
        tint: m['tint'] as String? ?? 'crimson',
        ownedTints: list('ownedTints') ?? const ['crimson'],
        uiSkin: skins.$1,
        ownedSkins: skins.$2,
        guildId: m['guildId'] as String?,
      );
    }
    return PlayerCharacter(
      upgrades: HeroUpgrades.fromMap(m['trees']),
      id: m['id'] as String? ?? 'hero',
      name: m['name'] as String? ?? 'Hero',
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
      uiSkin: skins.$1,
      ownedSkins: skins.$2,
      gear: list('gear') ?? const [],
      worn: list('worn') ?? const [],
      run: RunSave.fromMap(m['run']),
      coopRuns: [
        if (coop is List)
          for (final c in coop) ?CoopRunSave.fromMap(c),
      ],
      guildId: m['guildId'] as String?,
    );
  }
}

/// All heroes of one player and which of them is selected.
class HeroRoster {
  const HeroRoster([this.heroes = const [], this.activeId, this.savedAt = 0]);

  static const maxHeroes = 8;

  final List<PlayerCharacter> heroes;
  final String? activeId;

  /// When it was stored (ms since epoch); picks the newer of two copies.
  final int savedAt;

  PlayerCharacter? get active {
    for (final h in heroes) {
      if (h.id == activeId) return h;
    }
    return heroes.firstOrNull;
  }

  bool get isFull => heroes.length >= maxHeroes;

  /// Menu skins belong to the account: any hero's purchase counts for all.
  List<String> get ownedSkins =>
      {'stone', for (final h in heroes) ...h.ownedSkins}.toList();

  /// The account's menu skin (the selected hero's, kept the same on all).
  String get uiSkin => active?.uiSkin ?? 'stone';

  /// Every hero with [skin] worn and every owned skin listed, so the
  /// account-wide skins survive in the per-hero save format.
  HeroRoster withSkins({String? skin, List<String>? owned}) {
    final all = owned ?? ownedSkins;
    final worn = skin ?? uiSkin;
    return HeroRoster(
      [for (final h in heroes) h.copyWith(uiSkin: worn, ownedSkins: all)],
      activeId,
      savedAt,
    );
  }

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
    final savedAt = (data?['savedAt'] as num?)?.toInt() ?? 0;
    if (list is List) {
      return HeroRoster(
        [
          for (final m in list)
            if (m is Map) PlayerCharacter.fromMap(Map<String, dynamic>.from(m)),
        ],
        data?['activeHero'] as String?,
        savedAt,
      );
    }
    final old = data?['hero'];
    return old is Map
        ? HeroRoster([PlayerCharacter.fromMap(Map<String, dynamic>.from(old))])
        : const HeroRoster();
  }

  Map<String, dynamic> toUser() => {
    'heroes': [for (final h in heroes) h.toMap()],
    'activeHero': active?.id,
    'savedAt': savedAt,
  };

  HeroRoster stamped() =>
      HeroRoster(heroes, activeId, DateTime.now().millisecondsSinceEpoch);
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
  Future<void> save(String uid, HeroRoster roster) => _db
      .collection('users')
      .doc(uid)
      .set(roster.toUser(), SetOptions(merge: true));
}

/// What the last loads and saves did, for the Save status panel.
class SaveStatus {
  SaveStatus._();

  static final changed = ValueNotifier<int>(0);
  static String loadedFrom = 'nothing yet';
  static DateTime? deviceSaved;
  static DateTime? cloudSaved;
  static String? cloudError;
  static int heroesOnDevice = 0;

  static void _note(void Function() update) {
    update();
    changed.value++;
  }
}

/// Keeps a copy of every player's heroes on the device as well. Loading
/// takes the newer copy, so heroes survive a cloud save that failed or never
/// finished (app closed, no connection, database rules).
class CachedCharacterRepository implements CharacterRepository {
  CachedCharacterRepository(this._remote, this._prefs);

  final CharacterRepository _remote;
  final SharedPreferences _prefs;

  String _key(String uid) => 'roster_$uid';

  HeroRoster? _local(String uid) {
    final raw = _prefs.getString(_key(uid));
    if (raw == null) return null;
    try {
      return HeroRoster.fromUser(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<HeroRoster> load(String uid) async {
    final local = _local(uid);
    HeroRoster remote;
    try {
      remote = await _remote.load(uid).timeout(const Duration(seconds: 12));
    } catch (e) {
      debugPrint('Cloud heroes not loaded, using the device copy: $e');
      SaveStatus._note(() {
        SaveStatus.cloudError = 'Load: $e';
        SaveStatus.loadedFrom = local == null
            ? 'nothing (cloud failed, no device copy yet)'
            : 'device (cloud failed)';
      });
      // With no device copy either, start empty: from here on everything
      // is kept on the device even if the cloud never works.
      return local ?? const HeroRoster();
    }
    if (local != null &&
        local.heroes.isNotEmpty &&
        local.savedAt > remote.savedAt) {
      // The cloud missed the last save: send it again.
      unawaited(_sendToCloud(uid, local));
      SaveStatus._note(() => SaveStatus.loadedFrom = 'device (newer)');
      return local;
    }
    SaveStatus._note(() => SaveStatus.loadedFrom = 'cloud');
    return remote;
  }

  /// Writes the device copy only (fast, works offline).
  Future<void> saveLocal(String uid, HeroRoster roster) async {
    await _prefs.setString(_key(uid), jsonEncode(roster.toUser()));
    SaveStatus._note(() {
      SaveStatus.deviceSaved = DateTime.now();
      SaveStatus.heroesOnDevice = roster.heroes.length;
    });
  }

  @override
  Future<void> save(String uid, HeroRoster roster) async {
    await saveLocal(uid, roster);
    await _sendToCloud(uid, roster);
  }

  Future<void> _sendToCloud(String uid, HeroRoster roster) async {
    try {
      // Firestore only completes a write once the server confirms it, which
      // never happens offline: without a limit every later save would wait
      // behind this one forever.
      await _remote.save(uid, roster).timeout(const Duration(seconds: 10));
      SaveStatus._note(() {
        SaveStatus.cloudSaved = DateTime.now();
        SaveStatus.cloudError = null;
      });
    } catch (e) {
      // Kept on the device; the next load sends it again.
      debugPrint('Cloud save failed: $e');
      SaveStatus._note(() => SaveStatus.cloudError = 'Save: $e');
    }
  }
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
      final loaded = await ref.read(characterRepositoryProvider).load(uid);
      // Older saves kept skins per hero: share them across the account.
      state = _boost(loaded.withSkins());
      _loaded = true;
    } catch (_) {
      // Offline: play on, the next save tries again.
    }
  }

  /// The admin test account never runs out of Aperon and counts as having
  /// reached room [kAdminBestRoom], so every locked item can be tested.
  HeroRoster _boost(HeroRoster roster) {
    if (ref.read(authControllerProvider)?.isAdmin != true) return roster;
    return HeroRoster(
      [
        for (final h in roster.heroes)
          h.aperon == kAdminAperon && h.bestRoom >= kAdminBestRoom
              ? h
              : h.copyWith(
                  aperon: kAdminAperon,
                  bestRoom: math.max(h.bestRoom, kAdminBestRoom),
                ),
      ],
      roster.activeId,
      roster.savedAt,
    );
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
      uiSkin: state.heroes.isEmpty ? 'stone' : state.uiSkin,
      ownedSkins: state.ownedSkins,
    );
    _set(state.put(hero, select: true));
  }

  void update(PlayerCharacter hero) => _set(state.put(hero));

  void select(String id) => _set(HeroRoster(state.heroes, id));

  /// Puts on (and, with [owned], records) an account-wide menu skin.
  void setSkins({required String skin, List<String>? owned}) =>
      _set(state.withSkins(skin: skin, owned: owned));

  void delete(String id) => _set(state.without(id));

  void _set(HeroRoster roster) {
    state = _boost(roster).stamped();
    // The device copy is written at once, outside the queue below, so a
    // slow cloud save can never hold it back (only once the stored heroes
    // were read, or a partial roster would replace them).
    final user = ref.read(authControllerProvider);
    final repo = ref.read(characterRepositoryProvider);
    if (_loaded && user != null && repo is CachedCharacterRepository) {
      repo.saveLocal(user.uid, state).ignore();
    }
    // One save at a time, in order, so an older one never lands last.
    _saving = _saving.then((_) => _persist());
  }

  Future<void> _saving = Future.value();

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
        state = HeroRoster(
          merged.heroes,
          state.activeId ?? merged.activeId,
          state.savedAt,
        );
        _loaded = true;
      }
      await repo.save(user.uid, state);
    } catch (_) {}
    // The admin test account's room 200 is not real: keep it off the board.
    if (state.heroes.isEmpty || user.isAdmin) return;
    // The leaderboard shows each player's furthest hero.
    submitToLeaderboard(
      ref,
      state.heroes.reduce((a, b) => b.bestRoom > a.bestRoom ? b : a),
    );
  }
}

/// Aperon shown and kept on every hero of the admin test account.
const kAdminAperon = 999999999;

/// Furthest room every admin hero counts as having reached.
const kAdminBestRoom = 200;

final rosterProvider = NotifierProvider<RosterController, HeroRoster>(
  RosterController.new,
);

/// The selected hero.
final characterProvider = Provider<PlayerCharacter?>(
  (ref) => ref.watch(rosterProvider).active,
);
