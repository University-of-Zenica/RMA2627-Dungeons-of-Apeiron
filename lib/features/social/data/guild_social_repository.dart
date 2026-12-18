import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A player in a guild, with the hero they last played.
class GuildMember {
  const GuildMember({
    required this.uid,
    required this.name,
    required this.heroClass,
    this.level = 1,
    this.bestRoom = 0,
    required this.lastSeen,
  });

  final String uid;
  final String name;
  final String heroClass;
  final int level;
  final int bestRoom;
  final DateTime lastSeen;

  /// Seen within the last two heartbeats.
  bool online(DateTime now) =>
      now.difference(lastSeen) < const Duration(minutes: 2, seconds: 30);

  Map<String, Object> toMap() => {
    'name': name,
    'class': heroClass,
    'level': level,
    'bestRoom': bestRoom,
    'lastSeen': lastSeen.millisecondsSinceEpoch,
  };

  static GuildMember fromMap(String uid, Map<String, dynamic> m) => GuildMember(
    uid: uid,
    name: m['name'] as String? ?? 'Hero',
    heroClass: m['class'] as String? ?? 'warrior',
    level: (m['level'] as num?)?.toInt() ?? 1,
    bestRoom: (m['bestRoom'] as num?)?.toInt() ?? 0,
    lastSeen: DateTime.fromMillisecondsSinceEpoch(
      (m['lastSeen'] as num?)?.toInt() ?? 0,
    ),
  );
}

/// A guild chat line. A call to arms carries a co-op room code.
class ChatMessage {
  const ChatMessage({
    this.id = '',
    required this.uid,
    required this.name,
    required this.text,
    required this.time,
    this.roomCode,
  });

  final String id;
  final String uid;
  final String name;
  final String text;
  final DateTime time;
  final String? roomCode;

  bool get isCall => roomCode != null;

  Map<String, Object> toMap() => {
    'uid': uid,
    'name': name,
    'text': text,
    'time': time.millisecondsSinceEpoch,
    'room': ?roomCode,
  };

  static ChatMessage fromMap(String id, Map<String, dynamic> m) => ChatMessage(
    id: id,
    uid: m['uid'] as String? ?? '',
    name: m['name'] as String? ?? 'Hero',
    text: m['text'] as String? ?? '',
    time: DateTime.fromMillisecondsSinceEpoch(
      (m['time'] as num?)?.toInt() ?? 0,
    ),
    roomCode: m['room'] as String?,
  );
}

enum InviteStatus { pending, accepted, declined, cancelled }

/// "Come play with me": one per sender and receiver, so sending again
/// replaces the old one instead of piling up.
class CoopInvite {
  const CoopInvite({
    required this.fromUid,
    required this.fromName,
    required this.toUid,
    required this.code,
    required this.createdAt,
    this.status = InviteStatus.pending,
  });

  final String fromUid;
  final String fromName;
  final String toUid;
  final String code;
  final DateTime createdAt;
  final InviteStatus status;

  String get id => idFor(fromUid, toUid);
  static String idFor(String from, String to) => '${from}_$to';

  /// Invites older than this are stale (the room is long gone).
  static const lifetime = Duration(minutes: 10);
  bool fresh(DateTime now) =>
      status == InviteStatus.pending && now.difference(createdAt) < lifetime;

  CoopInvite withStatus(InviteStatus s) => CoopInvite(
    fromUid: fromUid,
    fromName: fromName,
    toUid: toUid,
    code: code,
    createdAt: createdAt,
    status: s,
  );

  Map<String, Object> toMap() => {
    'from': fromUid,
    'fromName': fromName,
    'to': toUid,
    'code': code,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'status': status.name,
  };

  static CoopInvite fromMap(Map<String, dynamic> m) => CoopInvite(
    fromUid: m['from'] as String? ?? '',
    fromName: m['fromName'] as String? ?? 'Hero',
    toUid: m['to'] as String? ?? '',
    code: m['code'] as String? ?? '',
    createdAt: DateTime.fromMillisecondsSinceEpoch(
      (m['createdAt'] as num?)?.toInt() ?? 0,
    ),
    status: InviteStatus.values.firstWhere(
      (s) => s.name == m['status'],
      orElse: () => InviteStatus.cancelled,
    ),
  );
}

/// Guild members, chat and co-op invites.
abstract class GuildSocialRepository {
  Stream<List<GuildMember>> members(String guildId);

  /// Adds or refreshes the player (also the presence heartbeat).
  Future<void> upsertMember(String guildId, GuildMember member);
  Future<void> removeMember(String guildId, String uid);

  /// The newest [chatLimit] messages, oldest first.
  Stream<List<ChatMessage>> chat(String guildId);
  Future<void> send(String guildId, ChatMessage message);

  /// Pending invites to [uid].
  Stream<List<CoopInvite>> invitesFor(String uid);
  Future<void> putInvite(CoopInvite invite);
  Future<void> setInviteStatus(String id, InviteStatus status);

  static const chatLimit = 50;
}

/// LOCAL DEVELOPMENT MODE: guild social data kept in memory on this device.
class LocalGuildSocialRepository implements GuildSocialRepository {
  final _members = <String, Map<String, GuildMember>>{};
  final _chat = <String, List<ChatMessage>>{};
  final _invites = <String, CoopInvite>{};
  final _changes = StreamController<void>.broadcast();
  var _ids = 0;

  Stream<T> _view<T>(T Function() read) async* {
    yield read();
    yield* _changes.stream.map((_) => read());
  }

  @override
  Stream<List<GuildMember>> members(String guildId) =>
      _view(() => (_members[guildId] ?? const {}).values.toList());

  @override
  Future<void> upsertMember(String guildId, GuildMember member) async {
    (_members[guildId] ??= {})[member.uid] = member;
    _changes.add(null);
  }

  @override
  Future<void> removeMember(String guildId, String uid) async {
    _members[guildId]?.remove(uid);
    _changes.add(null);
  }

  @override
  Stream<List<ChatMessage>> chat(String guildId) => _view(() {
    final all = _chat[guildId] ?? const [];
    return all
        .skip(
          (all.length - GuildSocialRepository.chatLimit).clamp(0, all.length),
        )
        .toList();
  });

  @override
  Future<void> send(String guildId, ChatMessage m) async {
    (_chat[guildId] ??= []).add(
      ChatMessage(
        id: 'm${_ids++}',
        uid: m.uid,
        name: m.name,
        text: m.text,
        time: m.time,
        roomCode: m.roomCode,
      ),
    );
    _changes.add(null);
  }

  @override
  Stream<List<CoopInvite>> invitesFor(String uid) => _view(
    () => [
      for (final i in _invites.values)
        if (i.toUid == uid && i.status == InviteStatus.pending) i,
    ],
  );

  @override
  Future<void> putInvite(CoopInvite invite) async {
    _invites[invite.id] = invite;
    _changes.add(null);
  }

  @override
  Future<void> setInviteStatus(String id, InviteStatus status) async {
    final i = _invites[id];
    if (i == null) return;
    _invites[id] = i.withStatus(status);
    _changes.add(null);
  }
}

/// Firestore: `guilds/{id}/members/{uid}`, `guilds/{id}/chat/{auto}` and
/// `invites/{from}_{to}`.
class FirestoreGuildSocialRepository implements GuildSocialRepository {
  FirestoreGuildSocialRepository([FirebaseFirestore? db])
    : _db = db ?? FirebaseFirestore.instance;
  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> _guild(String id, String sub) =>
      _db.collection('guilds').doc(id).collection(sub);

  @override
  Stream<List<GuildMember>> members(String guildId) =>
      _guild(guildId, 'members')
          .limit(100)
          .snapshots()
          .map(
            (s) => [
              for (final d in s.docs) GuildMember.fromMap(d.id, d.data()),
            ],
          );

  @override
  Future<void> upsertMember(String guildId, GuildMember member) =>
      _guild(guildId, 'members').doc(member.uid).set(member.toMap());

  @override
  Future<void> removeMember(String guildId, String uid) =>
      _guild(guildId, 'members').doc(uid).delete();

  @override
  Stream<List<ChatMessage>> chat(String guildId) => _guild(guildId, 'chat')
      .orderBy('time', descending: true)
      .limit(GuildSocialRepository.chatLimit)
      .snapshots()
      .map(
        (s) => [
          for (final d in s.docs.reversed) ChatMessage.fromMap(d.id, d.data()),
        ],
      );

  @override
  Future<void> send(String guildId, ChatMessage message) =>
      _guild(guildId, 'chat').add(message.toMap());

  @override
  Stream<List<CoopInvite>> invitesFor(String uid) => _db
      .collection('invites')
      .where('to', isEqualTo: uid)
      .where('status', isEqualTo: InviteStatus.pending.name)
      .snapshots()
      .map((s) => [for (final d in s.docs) CoopInvite.fromMap(d.data())]);

  @override
  Future<void> putInvite(CoopInvite invite) =>
      _db.collection('invites').doc(invite.id).set(invite.toMap());

  @override
  Future<void> setInviteStatus(String id, InviteStatus status) =>
      _db.collection('invites').doc(id).update({'status': status.name});
}

final guildSocialProvider = Provider<GuildSocialRepository>(
  (_) => LocalGuildSocialRepository(),
);
