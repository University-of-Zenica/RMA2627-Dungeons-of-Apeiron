import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../character/domain/character_class.dart';
import '../../character/presentation/pixel_art.dart';
import '../../../ui/widgets.dart';
import '../data/guild_social_controller.dart';
import '../data/guild_social_repository.dart';
import '../domain/invite_guard.dart';
import 'invite_flow.dart';

CharacterClass _classOf(String name) => CharacterClass.values.firstWhere(
  (c) => c.name == name,
  orElse: () => CharacterClass.warrior,
);

String _ago(DateTime t, DateTime now) {
  final d = now.difference(t);
  if (d.inMinutes < 1) return 'just now';
  if (d.inHours < 1) return '${d.inMinutes}m ago';
  if (d.inDays < 1) return '${d.inHours}h ago';
  return '${d.inDays}d ago';
}

/// The guild's chat: talk, and calls to arms with a Join button.
class GuildChatTab extends ConsumerStatefulWidget {
  const GuildChatTab({super.key, required this.guildId});
  final String guildId;

  @override
  ConsumerState<GuildChatTab> createState() => _GuildChatTabState();
}

class _GuildChatTabState extends ConsumerState<GuildChatTab> {
  final _text = TextEditingController();
  late final Stream<List<ChatMessage>> _stream = ref
      .read(guildSocialProvider)
      .chat(widget.guildId);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final error = await ref.read(guildSocialActionsProvider).say(_text.text);
    if (!mounted) return;
    if (error != null) return toastApeiron(context, error);
    _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final me = ref.read(guildSocialActionsProvider).uid;
    return Column(
      children: [
        Expanded(
          child: InsetBox(
            padding: const EdgeInsets.fromLTRB(10, 6, 6, 6),
            child: StreamBuilder<List<ChatMessage>>(
              stream: _stream,
              builder: (context, snap) {
                if (snap.hasError) {
                  return Center(
                    child: Text(
                      'The chat could not be reached.',
                      style: UiText.dim(s, size: 13),
                    ),
                  );
                }
                final list = snap.data;
                if (list == null) return const Center(child: ApeironLoader());
                if (list.isEmpty) {
                  return Center(
                    child: Text(
                      'No words yet. Greet your guild!',
                      style: UiText.dim(s, size: 13),
                    ),
                  );
                }
                final now = DateTime.now();
                return ListView(
                  reverse: true,
                  padding: const EdgeInsets.only(right: 6),
                  children: [
                    for (final m in list.reversed)
                      _ChatLine(message: m, mine: m.uid == me, now: now),
                  ],
                );
              },
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: InsetField(
                controller: _text,
                hint: 'Say something (max ${ChatGuard.maxLength})',
                icon: UiIcon.scroll,
                height: 40,
                onSubmitted: (_) => _send(),
              ),
            ),
            const SizedBox(width: 6),
            RoundButton(
              icon: UiIcon.envelope,
              size: 40,
              tooltip: 'Send',
              onPressed: _send,
            ),
            const SizedBox(width: 6),
            PlankButton(
              label: 'Call to arms',
              icon: UiIcon.horn,
              height: 40,
              tooltip: 'Host a co-op room and ask the guild to join',
              onPressed: () => hostCoopFor(context, ref, callToArms: true),
            ),
          ],
        ),
      ],
    );
  }
}

class _ChatLine extends ConsumerWidget {
  const _ChatLine({
    required this.message,
    required this.mine,
    required this.now,
  });
  final ChatMessage message;
  final bool mine;
  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = context.skin;
    final m = message;
    final head = Row(
      children: [
        Text(m.name, style: UiText.gold(s, size: 13)),
        const SizedBox(width: 6),
        Text(_ago(m.time, now), style: UiText.dim(s, size: 10)),
      ],
    );
    if (!m.isCall) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            head,
            Text(m.text, style: UiText.body(s, size: 13)),
          ],
        ),
      );
    }
    final fresh = now.difference(m.time) < CoopInvite.lifetime;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: InsetBox(
        glow: fresh ? s.glow : null,
        padding: const EdgeInsets.fromLTRB(8, 4, 6, 4),
        child: Row(
          children: [
            const UiIconView(UiIcon.horn, size: 28),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  head,
                  Text(m.text, style: UiText.body(s, size: 13)),
                ],
              ),
            ),
            if (!mine)
              PlankButton(
                label: fresh ? 'Join' : 'Too late',
                primary: fresh,
                height: 32,
                onPressed: fresh
                    ? () => joinCoopRoom(context, ref, m.roomCode!)
                    : null,
              ),
          ],
        ),
      ),
    );
  }
}

/// Everyone in the guild, online first, with co-op invites.
class GuildMembersTab extends ConsumerStatefulWidget {
  const GuildMembersTab({super.key, required this.guildId});
  final String guildId;

  @override
  ConsumerState<GuildMembersTab> createState() => _GuildMembersTabState();
}

class _GuildMembersTabState extends ConsumerState<GuildMembersTab> {
  late final Stream<List<GuildMember>> _stream = ref
      .read(guildSocialProvider)
      .members(widget.guildId);

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final me = ref.read(guildSocialActionsProvider).uid;
    final now = DateTime.now();
    final invites = [
      for (final i in ref.watch(myInvitesProvider).value ?? const [])
        if (i.fresh(now)) i,
    ];
    return StreamBuilder<List<GuildMember>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Text(
              'The member list could not be reached.',
              style: UiText.dim(s, size: 13),
            ),
          );
        }
        final list = snap.data;
        if (list == null) return const Center(child: ApeironLoader());
        final sorted = [...list]
          ..sort((a, b) {
            final on = (b.online(now) ? 1 : 0) - (a.online(now) ? 1 : 0);
            return on != 0 ? on : b.level - a.level;
          });
        final online = sorted.where((m) => m.online(now) && m.uid != me);
        return ListView(
          padding: const EdgeInsets.only(right: 10),
          children: [
            for (final i in invites)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InsetBox(
                  glow: s.glow,
                  padding: const EdgeInsets.fromLTRB(10, 4, 6, 4),
                  child: Row(
                    children: [
                      const UiIconView(UiIcon.torches, size: 28),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '${i.fromName} invited you to co-op',
                          style: UiText.body(s, size: 13),
                        ),
                      ),
                      PlankButton(
                        label: 'Decline',
                        height: 32,
                        onPressed: () => ref
                            .read(guildSocialActionsProvider)
                            .answer(i, accept: false),
                      ),
                      const SizedBox(width: 6),
                      PlankButton(
                        label: 'Join',
                        primary: true,
                        height: 32,
                        onPressed: () async {
                          await ref
                              .read(guildSocialActionsProvider)
                              .answer(i, accept: true);
                          if (context.mounted) {
                            await joinCoopRoom(context, ref, i.code);
                          }
                        },
                      ),
                    ],
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${sorted.length} members, '
                      '${sorted.where((m) => m.online(now)).length} online',
                      style: UiText.dim(s, size: 12),
                    ),
                  ),
                  if (online.length >= 2)
                    PlankButton(
                      label: 'Invite two online',
                      icon: UiIcon.party,
                      height: 32,
                      tooltip: 'Host a room for three',
                      onPressed: () => hostCoopFor(
                        context,
                        ref,
                        uids: [for (final m in online.take(2)) m.uid],
                      ),
                    ),
                ],
              ),
            ),
            for (final m in sorted)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: InsetBox(
                  padding: const EdgeInsets.fromLTRB(8, 4, 6, 4),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 40,
                        child: PixelSprite(
                          classSprite(_classOf(m.heroClass)),
                          height: 36,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              m.uid == me ? '${m.name} (you)' : m.name,
                              style: UiText.gold(s, size: 14),
                            ),
                            Text(
                              '${_classOf(m.heroClass).displayName}  '
                              'Lv ${m.level}  -  best room ${m.bestRoom}',
                              style: UiText.dim(s, size: 11),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: 9,
                        height: 9,
                        color: m.online(now)
                            ? const Color(0xFF6FD36F)
                            : const Color(0xFF55504A),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 64,
                        child: Text(
                          m.online(now) ? 'online' : _ago(m.lastSeen, now),
                          style: UiText.dim(s, size: 11),
                        ),
                      ),
                      if (m.uid != me)
                        PlankButton(
                          label: 'Invite',
                          icon: UiIcon.torches,
                          height: 32,
                          tooltip: m.online(now)
                              ? 'Host a co-op room and invite them'
                              : 'They are not online',
                          onPressed: m.online(now)
                              ? () => hostCoopFor(context, ref, uids: [m.uid])
                              : null,
                        ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
