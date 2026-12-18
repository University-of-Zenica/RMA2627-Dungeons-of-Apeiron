import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_repository.dart';
import '../../character/domain/character_class.dart';
import 'guild_social_controller.dart';

class LeaderboardEntry {
  const LeaderboardEntry({
    required this.name,
    required this.country,
    required this.level,
    required this.bestRoom,
    this.guildId,
  });
  final String name;
  final String country;
  final int level;
  final int bestRoom;
  final String? guildId;

  Map<String, dynamic> toMap() => {
    'name': name,
    'country': country,
    'level': level,
    'bestRoom': bestRoom,
    'guildId': guildId,
  };

  static LeaderboardEntry fromMap(Map<String, dynamic> m) => LeaderboardEntry(
    name: m['name'] as String? ?? '?',
    country: m['country'] as String? ?? 'Other',
    level: (m['level'] as num?)?.toInt() ?? 1,
    bestRoom: (m['bestRoom'] as num?)?.toInt() ?? 0,
    guildId: m['guildId'] as String?,
  );

  static int compare(LeaderboardEntry a, LeaderboardEntry b) {
    final r = b.bestRoom.compareTo(a.bestRoom);
    return r != 0 ? r : b.level.compareTo(a.level);
  }
}

abstract class LeaderboardRepository {
  Future<void> submit(String uid, PlayerCharacter hero);

  /// Top entries, optionally filtered by country or guild.
  Future<List<LeaderboardEntry>> top({String? country, String? guildId});
}

/// LOCAL DEVELOPMENT MODE: in-memory board pre-filled with sample players.
class LocalLeaderboardRepository implements LeaderboardRepository {
  final Map<String, LeaderboardEntry> _entries = {
    'sample1': const LeaderboardEntry(
      name: 'Sample Knight',
      country: 'Bosnia and Herzegovina',
      level: 9,
      bestRoom: 15,
      guildId: 'sample_guild',
    ),
    'sample2': const LeaderboardEntry(
      name: 'Sample Mage',
      country: 'Croatia',
      level: 7,
      bestRoom: 10,
    ),
    'sample3': const LeaderboardEntry(
      name: 'Sample Rogue',
      country: 'Germany',
      level: 4,
      bestRoom: 5,
    ),
  };

  @override
  Future<void> submit(String uid, PlayerCharacter h) async =>
      _entries[uid] = LeaderboardEntry(
        name: h.name,
        country: h.country,
        level: h.level,
        bestRoom: h.bestRoom,
        guildId: h.guildId,
      );

  @override
  Future<List<LeaderboardEntry>> top({String? country, String? guildId}) async {
    final list = _entries.values.where(
      (e) =>
          (country == null || e.country == country) &&
          (guildId == null || e.guildId == guildId),
    );
    return (list.toList()..sort(LeaderboardEntry.compare)).take(50).toList();
  }
}

class FirestoreLeaderboardRepository implements LeaderboardRepository {
  FirestoreLeaderboardRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  @override
  Future<void> submit(String uid, PlayerCharacter h) => _db
      .collection('leaderboard')
      .doc(uid)
      .set(
        LeaderboardEntry(
          name: h.name,
          country: h.country,
          level: h.level,
          bestRoom: h.bestRoom,
          guildId: h.guildId,
        ).toMap(),
      );

  @override
  Future<List<LeaderboardEntry>> top({String? country, String? guildId}) async {
    // Filter client-side to avoid needing composite indexes.
    final snap = await _db
        .collection('leaderboard')
        .orderBy('bestRoom', descending: true)
        .limit(200)
        .get();
    final list = [for (final d in snap.docs) LeaderboardEntry.fromMap(d.data())]
        .where(
          (e) =>
              (country == null || e.country == country) &&
              (guildId == null || e.guildId == guildId),
        );
    return (list.toList()..sort(LeaderboardEntry.compare)).take(50).toList();
  }
}

class Guild {
  const Guild(this.id, this.name, this.members);
  final String id;
  final String name;
  final int members;
}

abstract class GuildRepository {
  Future<List<Guild>> list();
  Future<Guild> create(String name);
  Future<void> join(String guildId);
  Future<void> leave(String guildId);
}

/// LOCAL DEVELOPMENT MODE: in-memory guilds with one sample guild.
class LocalGuildRepository implements GuildRepository {
  final Map<String, Guild> _guilds = {
    'sample_guild': const Guild('sample_guild', 'Sample Order', 1),
  };

  @override
  Future<List<Guild>> list() async => _guilds.values.toList();

  @override
  Future<Guild> create(String name) async {
    final id = 'g${_guilds.length + 1}_${name.toLowerCase().hashCode.abs()}';
    return _guilds[id] = Guild(id, name, 1);
  }

  @override
  Future<void> join(String id) async {
    final g = _guilds[id];
    if (g != null) _guilds[id] = Guild(g.id, g.name, g.members + 1);
  }

  @override
  Future<void> leave(String id) async {
    final g = _guilds[id];
    if (g != null) {
      _guilds[id] = Guild(g.id, g.name, (g.members - 1).clamp(0, 1 << 30));
    }
  }
}

class FirestoreGuildRepository implements GuildRepository {
  FirestoreGuildRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  @override
  Future<List<Guild>> list() async {
    final snap = await _db.collection('guilds').limit(100).get();
    return [
      for (final d in snap.docs)
        Guild(
          d.id,
          d.data()['name'] as String? ?? '?',
          (d.data()['members'] as num?)?.toInt() ?? 0,
        ),
    ];
  }

  @override
  Future<Guild> create(String name) async {
    final ref = await _db.collection('guilds').add({
      'name': name,
      'members': 1,
    });
    return Guild(ref.id, name, 1);
  }

  @override
  Future<void> join(String id) => _db.collection('guilds').doc(id).update({
    'members': FieldValue.increment(1),
  });

  @override
  Future<void> leave(String id) => _db.collection('guilds').doc(id).update({
    'members': FieldValue.increment(-1),
  });
}

final leaderboardRepositoryProvider = Provider<LeaderboardRepository>(
  (_) => LocalLeaderboardRepository(),
);
final guildRepositoryProvider = Provider<GuildRepository>(
  (_) => LocalGuildRepository(),
);

/// Guild membership changes, kept on the hero.
class GuildActions {
  GuildActions(this.ref);
  final Ref ref;

  Future<void> create(String name) async {
    final g = await ref.read(guildRepositoryProvider).create(name);
    _set(g.id);
    await _social.joined(g.id).catchError((_) {});
  }

  Future<void> join(String id) async {
    await ref.read(guildRepositoryProvider).join(id);
    _set(id);
    await _social.joined(id).catchError((_) {});
  }

  GuildSocial get _social => ref.read(guildSocialActionsProvider);

  Future<void> leave() async {
    final id = ref.read(characterProvider)?.guildId;
    if (id == null) return;
    await ref.read(guildRepositoryProvider).leave(id);
    await _social.left(id).catchError((_) {});
    final h = ref.read(characterProvider)!;
    ref.read(rosterProvider.notifier).update(h.copyWith(clearGuild: true));
  }

  void _set(String id) {
    final h = ref.read(characterProvider)!;
    ref.read(rosterProvider.notifier).update(h.copyWith(guildId: id));
  }
}

final guildActionsProvider = Provider<GuildActions>(GuildActions.new);

/// Submit the hero to the leaderboard whenever it is saved.
void submitToLeaderboard(Ref ref, PlayerCharacter hero) {
  final user = ref.read(authControllerProvider);
  if (user == null) return;
  ref
      .read(leaderboardRepositoryProvider)
      .submit(user.uid, hero)
      .catchError((_) {});
}
