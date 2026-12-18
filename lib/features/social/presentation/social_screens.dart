import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../ui/flags.dart';
import '../../../ui/paint.dart';
import '../../../ui/widgets.dart';
import '../../character/domain/character_class.dart';
import '../data/guild_social_controller.dart';
import '../data/social_repository.dart';
import 'guild_hall.dart';

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});
  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardState();
}

class _LeaderboardState extends ConsumerState<LeaderboardScreen> {
  String _scope = 'Global';

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final hero = ref.watch(characterProvider);
    final repo = ref.read(leaderboardRepositoryProvider);
    final future = repo.top(
      country: _scope == 'Country' ? hero?.country : null,
      guildId: _scope == 'Guild' ? hero?.guildId : null,
    );
    return ApeironPage(
      title: 'Leaderboard',
      subtitle: 'Top heroes of Apeiron',
      child: Column(
        children: [
          PlankTabs<String>(
            values: const ['Global', 'Country', 'Guild'],
            labels: const ['Global', 'My country', 'My guild'],
            icons: const [UiIcon.globe, UiIcon.flag, UiIcon.banner],
            selected: _scope,
            height: 36,
            onChanged: (v) => setState(() => _scope = v),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: FutureBuilder<List<LeaderboardEntry>>(
              future: future,
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: ApeironLoader());
                }
                final list = snap.data!;
                if (list.isEmpty) {
                  return Center(
                    child: Text('No entries.', style: UiText.body(s, size: 16)),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.only(right: 10),
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 5),
                  itemBuilder: (_, i) => _RankRow(
                    rank: i + 1,
                    entry: list[i],
                    mine: list[i].name == hero?.name,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _RankRow extends StatelessWidget {
  const _RankRow({required this.rank, required this.entry, required this.mine});
  final int rank;
  final LeaderboardEntry entry;
  final bool mine;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return CustomPaint(
      painter: _RowPainter(s, highlight: rank == 1 || mine),
      child: SizedBox(
        height: 42,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Row(
            children: [
              SizedBox(width: 36, child: Center(child: _RankBadge(rank))),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: Text(
                  entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UiText.gold(s, size: 15),
                ),
              ),
              CountryFlag(entry.country, height: 15),
              const SizedBox(width: 8),
              Expanded(
                flex: 4,
                child: Text(
                  entry.country,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: UiText.body(s, size: 13),
                ),
              ),
              Text(
                'Room ${entry.bestRoom}  -  Lv ${entry.level}',
                style: UiText.body(s, size: 14, weight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Gold, silver and bronze medallions for the top three.
class _RankBadge extends StatelessWidget {
  const _RankBadge(this.rank);
  final int rank;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    if (rank > 3) {
      return Text(
        '$rank',
        style: UiText.body(s, size: 16, weight: FontWeight.w900),
      );
    }
    return SizedBox.square(
      dimension: 32,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: const Size.square(32),
            painter: _MedalPainter(rank),
          ),
          Text(
            '$rank',
            style: TextStyle(
              fontFamily: UiFont.pixel,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              fontVariations: UiFont.pixelWeight(FontWeight.w700),
              color: Color(0xFF3A2410),
            ),
          ),
        ],
      ),
    );
  }
}

class _MedalPainter extends CustomPainter {
  _MedalPainter(this.rank);
  final int rank;

  @override
  void paint(Canvas canvas, Size size) {
    final colors = switch (rank) {
      1 => UiIcons.gold,
      2 => UiIcons.silver,
      _ => UiIcons.bronze,
    };
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    // Laurel wings.
    for (final side in [-1.0, 1.0]) {
      for (var i = 0; i < 3; i++) {
        UiPaint.leaf(
          canvas,
          c + Offset(side * r * .55, r * (.45 - i * .38)),
          side < 0 ? 3.6 + i * .35 : -.5 - i * .35,
          r * .32,
          colors[1],
        );
      }
    }
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * 3.14159 / 4 + .39;
      final p = c + Offset.fromDirection(a, r * .72);
      i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
    }
    path.close();
    canvas.drawPath(
      path,
      Paint()
        ..color = const Color(0xFF1C120A)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: colors,
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_MedalPainter old) => old.rank != rank;
}

/// A long carved plate with diamond ends (leaderboard and list rows).
class _RowPainter extends CustomPainter {
  _RowPainter(this.skin, {this.highlight = false});
  final UiSkin skin;
  final bool highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Rect.fromLTWH(8, 0, size.width - 16, size.height),
      const Radius.circular(5),
    );
    UiPaint.button(
      canvas,
      r,
      skin,
      selected: highlight,
      seed: size.width.round(),
    );
    for (final x in [6.0, size.width - 6]) {
      UiPaint.gem(canvas, Offset(x, size.height / 2), 12, skin.trim);
    }
  }

  @override
  bool shouldRepaint(_RowPainter old) =>
      old.skin.id != skin.id || old.highlight != highlight;
}

class GuildScreen extends ConsumerStatefulWidget {
  const GuildScreen({super.key});
  @override
  ConsumerState<GuildScreen> createState() => _GuildState();
}

class _GuildState extends ConsumerState<GuildScreen> {
  late Future<List<Guild>> _future = ref.read(guildRepositoryProvider).list();
  final _name = TextEditingController();

  void _reload() =>
      setState(() => _future = ref.read(guildRepositoryProvider).list());

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Every guild gets its own banner colour.
  static Color _colour(String id) {
    const colours = [
      Color(0xFF8E2F2F),
      Color(0xFF2F5E8E),
      Color(0xFF3F7A3F),
      Color(0xFF6E3F8E),
      Color(0xFFC8622A),
      Color(0xFF2F6E6E),
    ];
    return colours[id.codeUnits.fold(0, (a, b) => a + b) % colours.length];
  }

  var _tab = _HallTab.chat;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final hero = ref.watch(characterProvider);
    final mine = hero?.guildId;
    final unlocked = ref.watch(guildsUnlockedProvider);
    Widget body;
    if (hero == null) {
      body = Center(
        child: Text('Create a hero first.', style: UiText.body(s, size: 16)),
      );
    } else if (!unlocked) {
      body = _locked(s);
    } else if (mine == null) {
      body = _browse(context, null);
    } else {
      body = Column(
        children: [
          PlankTabs<_HallTab>(
            values: _HallTab.values,
            labels: const ['Chat', 'Members', 'All guilds'],
            icons: const [UiIcon.scroll, UiIcon.party, UiIcon.banner],
            selected: _tab,
            height: 34,
            onChanged: (t) => setState(() => _tab = t),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: switch (_tab) {
              _HallTab.chat => GuildChatTab(key: ValueKey(mine), guildId: mine),
              _HallTab.members => GuildMembersTab(
                key: ValueKey(mine),
                guildId: mine,
              ),
              _HallTab.guilds => _browse(context, mine),
            },
          ),
        ],
      );
    }
    return ApeironPage(
      title: 'Guilds',
      subtitle: 'Brotherhoods of the deep',
      child: body,
    );
  }

  Widget _locked(UiSkin s) {
    final best = ref.watch(accountBestRoomProvider);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const UiIconView(UiIcon.padlock, size: 56),
          const SizedBox(height: 8),
          Text(
            'The guild halls open to proven adventurers.',
            style: UiText.gold(s, size: 16),
          ),
          const SizedBox(height: 4),
          Text(
            'Reach room $kGuildUnlockRoom with any hero to join a guild, '
            'chat with its members and invite them to co-op.\n'
            'Your best so far: room $best.',
            textAlign: TextAlign.center,
            style: UiText.body(s, size: 13),
          ),
        ],
      ),
    );
  }

  /// Every guild, to found, join or leave one.
  Widget _browse(BuildContext context, String? mine) {
    final s = context.skin;
    final actions = ref.read(guildActionsProvider);
    return Column(
      children: [
        if (mine == null)
          Row(
            children: [
              Expanded(
                child: InsetField(
                  controller: _name,
                  hint: 'New guild name',
                  icon: UiIcon.banner,
                  height: 40,
                ),
              ),
              const SizedBox(width: 10),
              PlankButton(
                label: 'Found guild',
                primary: true,
                height: 40,
                onPressed: () async {
                  final n = _name.text.trim();
                  if (n.length < 3) {
                    toastApeiron(
                      context,
                      'A guild name needs at least 3 letters.',
                    );
                    return;
                  }
                  await actions.create(n);
                  _name.clear();
                  _reload();
                },
              ),
            ],
          ),
        const SizedBox(height: 8),
        Expanded(
          child: FutureBuilder<List<Guild>>(
            future: _future,
            builder: (context, snap) {
              if (!snap.hasData) {
                return const Center(child: ApeironLoader());
              }
              return ListView(
                padding: const EdgeInsets.only(right: 10),
                children: [
                  for (final g in snap.data!)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: CustomPaint(
                        painter: _RowPainter(s, highlight: g.id == mine),
                        child: SizedBox(
                          height: 54,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Row(
                              children: [
                                UiIconView(
                                  UiIcon.banner,
                                  size: 40,
                                  tint: _colour(g.id),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        g.name,
                                        style: UiText.gold(s, size: 15),
                                      ),
                                      Row(
                                        children: [
                                          const UiIconView(
                                            UiIcon.party,
                                            size: 16,
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            '${g.members} members',
                                            style: UiText.dim(s),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                if (g.id == mine)
                                  PlankButton(
                                    label: 'Leave',
                                    height: 34,
                                    onPressed: () async {
                                      await actions.leave();
                                      _reload();
                                    },
                                  )
                                else
                                  PlankButton(
                                    label: 'Join',
                                    primary: true,
                                    height: 34,
                                    onPressed: mine != null
                                        ? null
                                        : () async {
                                            await actions.join(g.id);
                                            _reload();
                                          },
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

enum _HallTab { chat, members, guilds }
