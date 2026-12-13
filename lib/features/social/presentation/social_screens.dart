import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/app_theme.dart';
import '../../character/domain/character_class.dart';
import '../data/social_repository.dart';

class LeaderboardScreen extends ConsumerStatefulWidget {
  const LeaderboardScreen({super.key});
  @override
  ConsumerState<LeaderboardScreen> createState() => _LeaderboardState();
}

class _LeaderboardState extends ConsumerState<LeaderboardScreen> {
  String _scope = 'Global';

  @override
  Widget build(BuildContext context) {
    final hero = ref.watch(characterProvider);
    final repo = ref.read(leaderboardRepositoryProvider);
    final future = repo.top(
      country: _scope == 'Country' ? hero?.country : null,
      guildId: _scope == 'Guild' ? hero?.guildId : null,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Leaderboard')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'Global', label: Text('Global')),
                ButtonSegment(value: 'Country', label: Text('My country')),
                ButtonSegment(value: 'Guild', label: Text('My guild')),
              ],
              selected: {_scope},
              onSelectionChanged: (s) => setState(() => _scope = s.first),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<LeaderboardEntry>>(
              future: future,
              builder: (context, snap) {
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final list = snap.data!;
                if (list.isEmpty) {
                  return const Center(child: Text('No entries.'));
                }
                return ListView(
                  children: [
                    for (var i = 0; i < list.length; i++)
                      ListTile(
                        dense: true,
                        leading: Text('${i + 1}'),
                        title: Text(list[i].name),
                        subtitle: Text(list[i].country),
                        trailing: Text(
                          'Room ${list[i].bestRoom}  -  Lv ${list[i].level}',
                          style: const TextStyle(color: AppColors.gold),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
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
  Widget build(BuildContext context) {
    final hero = ref.watch(characterProvider);
    final actions = ref.read(guildActionsProvider);
    final mine = hero?.guildId;
    return Scaffold(
      appBar: AppBar(title: const Text('Guilds')),
      body: hero == null
          ? const Center(child: Text('Create a hero first.'))
          : Column(
              children: [
                if (mine == null)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _name,
                            decoration: const InputDecoration(
                              labelText: 'New guild name',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () async {
                            final n = _name.text.trim();
                            if (n.length < 3) return;
                            await actions.create(n);
                            _name.clear();
                            _reload();
                          },
                          child: const Text('Create'),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: FutureBuilder<List<Guild>>(
                    future: _future,
                    builder: (context, snap) {
                      if (!snap.hasData) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      return ListView(
                        children: [
                          for (final g in snap.data!)
                            ListTile(
                              title: Text(g.name),
                              subtitle: Text('${g.members} members'),
                              trailing: g.id == mine
                                  ? OutlinedButton(
                                      onPressed: () async {
                                        await actions.leave();
                                        _reload();
                                      },
                                      child: const Text('Leave'),
                                    )
                                  : FilledButton(
                                      onPressed: mine != null
                                          ? null
                                          : () async {
                                              await actions.join(g.id);
                                              _reload();
                                            },
                                      child: const Text('Join'),
                                    ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}
