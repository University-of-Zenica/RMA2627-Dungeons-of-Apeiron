import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_router.dart';
import '../../../game/art/sfx.dart';
import '../../../ui/widgets.dart';
import '../../character/domain/character_class.dart';
import '../../character/presentation/pixel_art.dart';
import '../../multiplayer/data/coop_lobby_repository.dart';
import '../data/guild_social_controller.dart';
import '../data/guild_social_repository.dart';

/// Lets the player choose which hero goes into a co-op dungeon. Selects it
/// and returns it, or null when cancelled.
Future<PlayerCharacter?> pickCoopHero(
  BuildContext context,
  WidgetRef ref, {
  String title = 'Choose your hero',
}) async {
  final roster = ref.read(rosterProvider);
  if (roster.heroes.isEmpty) return null;
  if (roster.heroes.length == 1) return roster.active;
  final picked = await showDialog<PlayerCharacter>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: .6),
    builder: (ctx) {
      final s = ctx.skin;
      return ApeironDialog(
        title: title,
        maxWidth: 520,
        onClose: () => Navigator.of(ctx).pop(),
        child: SingleChildScrollView(
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final h in roster.heroes)
                GestureDetector(
                  onTap: () => Navigator.of(ctx).pop(h),
                  child: SizedBox(
                    width: 140,
                    child: InsetBox(
                      glow: h.id == roster.active?.id ? s.glow : null,
                      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
                      child: Column(
                        children: [
                          PixelSprite(
                            classSprite(h.characterClass),
                            height: 44,
                          ),
                          Text(
                            h.name,
                            overflow: TextOverflow.ellipsis,
                            style: UiText.gold(s, size: 14),
                          ),
                          Text(
                            '${h.characterClass.displayName}  Lv ${h.level}',
                            style: UiText.dim(s, size: 11),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );
  if (picked != null) ref.read(rosterProvider.notifier).select(picked.id);
  return picked;
}

/// Picks a hero, then opens the co-op lobby and joins room [code].
Future<void> joinCoopRoom(
  BuildContext context,
  WidgetRef ref,
  String code,
) async {
  final hero = await pickCoopHero(context, ref);
  if (hero == null || !context.mounted) return;
  unawaited(context.push(Routes.coop, extra: CoopLobbyIntent(joinCode: code)));
}

/// Picks a hero, then hosts a room and invites [uids] or calls the guild.
Future<void> hostCoopFor(
  BuildContext context,
  WidgetRef ref, {
  List<String> uids = const [],
  bool callToArms = false,
}) async {
  final hero = await pickCoopHero(context, ref);
  if (hero == null || !context.mounted) return;
  unawaited(
    context.push(
      Routes.coop,
      extra: CoopLobbyIntent(inviteUids: uids, callToArms: callToArms),
    ),
  );
}

/// Pops a banner when a guild mate invites this player to co-op. Lives
/// above the router, so it shows on every menu screen (not in a dungeon).
class InviteBanner extends ConsumerStatefulWidget {
  const InviteBanner({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<InviteBanner> createState() => _InviteBannerState();
}

class _InviteBannerState extends ConsumerState<InviteBanner> {
  CoopInvite? _shown;
  Timer? _hide;
  Timer? _presence;

  /// Already notified, so an invite pops up once.
  final _seen = <String>{};

  @override
  void initState() {
    super.initState();
    // Guild mates see who is online: a heartbeat every minute.
    _presence = Timer.periodic(
      const Duration(minutes: 1),
      (_) => ref.read(guildSocialActionsProvider).heartbeat(),
    );
    Future.microtask(() => ref.read(guildSocialActionsProvider).heartbeat());
  }

  @override
  void dispose() {
    _hide?.cancel();
    _presence?.cancel();
    super.dispose();
  }

  void _onInvites(List<CoopInvite> invites) {
    final now = DateTime.now();
    final social = ref.read(guildSocialActionsProvider);
    for (final i in invites) {
      final key = '${i.id}@${i.createdAt.millisecondsSinceEpoch}';
      if (!i.fresh(now) || !_seen.add(key)) continue;
      // Cancel-and-resend cannot flood the screen: one pop-up per sender
      // per minute; the rest only wait in the guild's member list.
      if (!social.invites.shouldNotify(i.fromUid)) continue;
      if (_inDungeon) continue;
      Sfx.play('door', volume: .5);
      setState(() => _shown = i);
      _hide?.cancel();
      _hide = Timer(const Duration(seconds: 20), _dismiss);
    }
    // Withdrawn while on screen.
    final shown = _shown;
    if (shown != null && !invites.any((i) => i.id == shown.id)) _dismiss();
  }

  bool get _inDungeon {
    final router = ref.read(routerProvider);
    return router.routerDelegate.currentConfiguration.uri.path == Routes.game;
  }

  void _dismiss() {
    if (mounted) setState(() => _shown = null);
  }

  Future<void> _answer(bool accept) async {
    final invite = _shown;
    if (invite == null) return;
    _dismiss();
    await ref.read(guildSocialActionsProvider).answer(invite, accept: accept);
    if (!accept) return;
    final nav = ref.read(routerProvider).routerDelegate.navigatorKey;
    final ctx = nav.currentContext;
    if (ctx == null || !ctx.mounted) return;
    await joinCoopRoom(ctx, ref, invite.code);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(myInvitesProvider, (_, next) => _onInvites(next.value ?? []));
    final invite = _shown;
    final s = context.skin;
    return Stack(
      children: [
        widget.child,
        if (invite != null)
          SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Material(
                  type: MaterialType.transparency,
                  child: Board(
                    thickness: 8,
                    decor: false,
                    padding: const EdgeInsets.fromLTRB(12, 4, 6, 4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const UiIconView(UiIcon.torches, size: 28),
                        const SizedBox(width: 8),
                        Text(
                          '${invite.fromName} invites you to a co-op dungeon',
                          style: UiText.body(s, size: 14),
                        ),
                        const SizedBox(width: 10),
                        PlankButton(
                          label: 'Decline',
                          height: 32,
                          onPressed: () => _answer(false),
                        ),
                        const SizedBox(width: 6),
                        PlankButton(
                          label: 'Join',
                          primary: true,
                          height: 32,
                          onPressed: () => _answer(true),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
