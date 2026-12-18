import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_repository.dart';
import '../../character/domain/character_class.dart';
import '../domain/invite_guard.dart';
import 'guild_social_repository.dart';

/// Guilds open once any of the player's heroes has reached this room.
const kGuildUnlockRoom = 10;

/// Furthest room any hero of the account has reached.
final accountBestRoomProvider = Provider<int>((ref) {
  var best = 0;
  for (final h in ref.watch(rosterProvider).heroes) {
    if (h.bestRoom > best) best = h.bestRoom;
  }
  return best;
});

final guildsUnlockedProvider = Provider<bool>(
  (ref) => ref.watch(accountBestRoomProvider) >= kGuildUnlockRoom,
);

/// Invites waiting for this player.
final myInvitesProvider = StreamProvider<List<CoopInvite>>((ref) {
  final uid = ref.watch(authControllerProvider.select((u) => u?.uid));
  if (uid == null) return Stream.value(const []);
  return ref.watch(guildSocialProvider).invitesFor(uid);
});

/// What the player does with guild mates: chat, invites, being seen online.
class GuildSocial {
  GuildSocial(this.ref);
  final Ref ref;

  final invites = InviteGuard();
  final chat = ChatGuard();

  /// Invites this player sent, by receiver, while hosting a room.
  final sentInvites = <String, CoopInvite>{};

  GuildSocialRepository get _repo => ref.read(guildSocialProvider);
  String get uid => ref.read(authControllerProvider)?.uid ?? 'local';
  PlayerCharacter? get _hero => ref.read(characterProvider);
  String? get guildId => _hero?.guildId;

  GuildMember? _me() {
    final h = _hero;
    if (h == null) return null;
    return GuildMember(
      uid: uid,
      name: h.name,
      heroClass: h.characterClass.name,
      level: h.level,
      bestRoom: h.bestRoom,
      lastSeen: DateTime.now(),
    );
  }

  /// Shows the player in their guild's member list, online.
  Future<void> heartbeat() async {
    final g = guildId, me = _me();
    if (g == null || me == null) return;
    try {
      await _repo.upsertMember(g, me);
    } catch (_) {}
  }

  Future<void> joined(String guildId) async {
    final me = _me();
    if (me != null) await _repo.upsertMember(guildId, me);
  }

  Future<void> left(String guildId) => _repo.removeMember(guildId, uid);

  /// Sends [text] to the guild chat. Returns an error message or null.
  Future<String?> say(String text) async {
    final g = guildId, h = _hero;
    if (g == null || h == null) return 'Join a guild first.';
    final error = chat.check(text);
    if (error != null) return error;
    chat.sent();
    await _repo.send(
      g,
      ChatMessage(
        uid: uid,
        name: h.name,
        text: text.trim(),
        time: DateTime.now(),
      ),
    );
    return null;
  }

  /// Posts a call to arms for the co-op room [code] in the guild chat.
  Future<String?> callToArms(String code, int seatsFree) async {
    final g = guildId, h = _hero;
    if (g == null || h == null) return 'Join a guild first.';
    final error = chat.check('call');
    if (error != null) return error;
    chat.sent();
    await _repo.send(
      g,
      ChatMessage(
        uid: uid,
        name: h.name,
        text:
            'Seeks companions for the dungeon '
            '($seatsFree ${seatsFree == 1 ? 'seat' : 'seats'} free).',
        time: DateTime.now(),
        roomCode: code,
      ),
    );
    return null;
  }

  /// Invites the player [toUid] into the co-op room [code]. Returns an
  /// error message or null.
  Future<String?> invite(String toUid, String code) async {
    final h = _hero;
    if (h == null) return 'Pick a hero first.';
    if (toUid == uid) return 'That is you.';
    final open = sentInvites[toUid];
    if (open != null && open.code == code) return 'Already invited.';
    final error = invites.canInvite(toUid);
    if (error != null) return error;
    final inv = CoopInvite(
      fromUid: uid,
      fromName: h.name,
      toUid: toUid,
      code: code,
      createdAt: DateTime.now(),
    );
    invites.sent(toUid);
    sentInvites[toUid] = inv;
    await _repo.putInvite(inv);
    return null;
  }

  /// Withdraws the invite to [toUid]; inviting them again has to wait.
  Future<void> cancelInvite(String toUid) async {
    final inv = sentInvites.remove(toUid);
    if (inv == null) return;
    invites.cancelled(toUid);
    try {
      await _repo.setInviteStatus(inv.id, InviteStatus.cancelled);
    } catch (_) {}
  }

  /// The room closed or started: open invites to it are void.
  Future<void> cancelAllFor(String code) async {
    for (final to in [
      for (final e in sentInvites.entries)
        if (e.value.code == code) e.key,
    ]) {
      await cancelInvite(to);
    }
  }

  Future<void> answer(CoopInvite invite, {required bool accept}) async {
    try {
      await _repo.setInviteStatus(
        invite.id,
        accept ? InviteStatus.accepted : InviteStatus.declined,
      );
    } catch (_) {}
  }
}

final guildSocialActionsProvider = Provider<GuildSocial>(GuildSocial.new);
