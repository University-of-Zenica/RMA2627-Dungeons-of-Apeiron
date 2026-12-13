import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_repository.dart';
import '../../social/data/social_repository.dart';

/// Base stats per class. Derived/effective stats (equipment, level) come in Phase 6.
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
  mage('Mage', 'Fireball', hp: 75, mp: 120, attack: 18, defense: 4, speed: 145),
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

/// Placeholder avatar set until pixel-art portraits are added.
const avatarIcons = ['⚔️', '🛡️', '🏹', '🔮', '🕯️', '💀'];

class PlayerCharacter {
  const PlayerCharacter({
    required this.name,
    required this.characterClass,
    required this.avatarIndex,
    required this.country,
    this.level = 1,
    this.xp = 0,
    this.gold = 0,
    this.bestRoom = 0,
    this.tint = 'crimson',
    this.ownedTints = const ['crimson'],
    this.guildId,
  });

  final String name;
  final CharacterClass characterClass;
  final int avatarIndex;
  final String country;
  final int level;
  final int xp;
  final int gold;
  final int bestRoom;
  final String tint;
  final List<String> ownedTints;
  final String? guildId;

  int get xpToNextLevel => 100 + (level - 1) * 50;

  PlayerCharacter copyWith({
    int? level,
    int? xp,
    int? gold,
    int? bestRoom,
    String? tint,
    List<String>? ownedTints,
    String? guildId,
    bool clearGuild = false,
  }) => PlayerCharacter(
    name: name,
    characterClass: characterClass,
    avatarIndex: avatarIndex,
    country: country,
    level: level ?? this.level,
    xp: xp ?? this.xp,
    gold: gold ?? this.gold,
    bestRoom: bestRoom ?? this.bestRoom,
    tint: tint ?? this.tint,
    ownedTints: ownedTints ?? this.ownedTints,
    guildId: clearGuild ? null : (guildId ?? this.guildId),
  );

  Map<String, dynamic> toMap() => {
    'name': name,
    'class': characterClass.name,
    'avatar': avatarIndex,
    'country': country,
    'level': level,
    'xp': xp,
    'gold': gold,
    'bestRoom': bestRoom,
    'tint': tint,
    'ownedTints': ownedTints,
    'guildId': guildId,
  };

  static PlayerCharacter fromMap(Map<String, dynamic> m) => PlayerCharacter(
    name: m['name'] as String,
    characterClass: CharacterClass.values.firstWhere(
      (c) => c.name == m['class'],
      orElse: () => CharacterClass.warrior,
    ),
    avatarIndex: (m['avatar'] as num?)?.toInt() ?? 0,
    country: m['country'] as String? ?? 'Other',
    level: (m['level'] as num?)?.toInt() ?? 1,
    xp: (m['xp'] as num?)?.toInt() ?? 0,
    gold: (m['gold'] as num?)?.toInt() ?? 0,
    bestRoom: (m['bestRoom'] as num?)?.toInt() ?? 0,
    tint: m['tint'] as String? ?? 'crimson',
    ownedTints:
        (m['ownedTints'] as List?)?.map((e) => e as String).toList() ??
        const ['crimson'],
    guildId: m['guildId'] as String?,
  );
}

/// Persists the hero per user. Firestore implementation below.
abstract class CharacterRepository {
  Future<PlayerCharacter?> load(String uid);
  Future<void> save(String uid, PlayerCharacter hero);
}

/// LOCAL DEVELOPMENT ONLY: in-memory storage.
class LocalCharacterRepository implements CharacterRepository {
  final Map<String, PlayerCharacter> _heroes = {};
  @override
  Future<PlayerCharacter?> load(String uid) async => _heroes[uid];
  @override
  Future<void> save(String uid, PlayerCharacter hero) async =>
      _heroes[uid] = hero;
}

class FirestoreCharacterRepository implements CharacterRepository {
  FirestoreCharacterRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  @override
  Future<PlayerCharacter?> load(String uid) async {
    final snap = await _db.collection('users').doc(uid).get();
    final data = snap.data()?['hero'];
    return data is Map<String, dynamic> ? PlayerCharacter.fromMap(data) : null;
  }

  @override
  Future<void> save(String uid, PlayerCharacter hero) => _db
      .collection('users')
      .doc(uid)
      .set({'hero': hero.toMap()}, SetOptions(merge: true));
}

final characterRepositoryProvider = Provider<CharacterRepository>(
  (_) => LocalCharacterRepository(),
);

class CharacterController extends Notifier<PlayerCharacter?> {
  @override
  PlayerCharacter? build() => null;

  /// Sets the hero and saves it for the signed-in user (failures are ignored
  /// so offline play still works).
  void create(PlayerCharacter character) {
    state = character;
    _persist(character);
  }

  Future<void> load(String uid) async {
    try {
      state = await ref.read(characterRepositoryProvider).load(uid);
    } catch (_) {}
  }

  PlayerCharacter? get hero => state;

  void clear() => state = null;

  void update(PlayerCharacter character) => create(character);

  void _persist(PlayerCharacter c) {
    final user = ref.read(authControllerProvider);
    if (user == null) return;
    ref.read(characterRepositoryProvider).save(user.uid, c).catchError((_) {});
    submitToLeaderboard(ref, c);
  }
}

final characterProvider =
    NotifierProvider<CharacterController, PlayerCharacter?>(
      CharacterController.new,
    );
