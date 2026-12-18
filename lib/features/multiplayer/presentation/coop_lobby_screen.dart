import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_router.dart';
import '../../../game/combat/run_save.dart';
import '../../../game/coop/coop_transport.dart';
import '../../../ui/widgets.dart';
import '../../character/domain/character_class.dart';
import '../../character/presentation/pixel_art.dart';
import '../data/coop_lobby_repository.dart';

/// Co-op lobby for up to three players: host a room and share its code,
/// join one, or (host only) resume a saved session with the same party.
class CoopLobbyScreen extends ConsumerStatefulWidget {
  const CoopLobbyScreen({super.key});

  @override
  ConsumerState<CoopLobbyScreen> createState() => _CoopLobbyScreenState();
}

class _CoopLobbyScreenState extends ConsumerState<CoopLobbyScreen> {
  final _codeField = TextEditingController();
  CoopRoomInfo? _room;
  int? _slot;
  String? _error;
  bool _busy = false;
  bool _launched = false;
  StreamSubscription<CoopRoomInfo?>? _sub;
  late final CoopLobbyRepository _lobby = ref.read(coopLobbyProvider);

  PlayerCharacter? get _hero => ref.read(characterProvider);
  bool get _isHost => _slot == 0;

  @override
  void dispose() {
    _sub?.cancel();
    _codeField.dispose();
    // Leaving the lobby without starting gives up the place in the room.
    final room = _room;
    final slot = _slot;
    if (room != null && !_launched && slot != null) {
      slot == 0
          ? _lobby.closeRoom(room.code)
          : _lobby.leaveRoom(room.code, slot);
    }
    super.dispose();
  }

  void _watch(String code) {
    _sub?.cancel();
    _sub = _lobby.watch(code).listen((info) {
      if (!mounted) return;
      if (info == null) {
        setState(() {
          _room = null;
          _slot = null;
          _error = 'The room was closed.';
        });
        return;
      }
      setState(() => _room = info);
      if (info.started && !_isHost) _launch(info);
    });
  }

  CoopMember get _me => CoopMember(
    slot: 0,
    name: _hero?.name ?? 'Hero',
    heroClass: (_hero?.characterClass ?? CharacterClass.warrior).name,
  );

  Future<void> _busyDo(Future<void> Function() work) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await work();
    } on CoopJoinException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = 'Something went wrong: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// New room, or [save] to continue a saved session.
  Future<void> _host([CoopRunSave? save]) => _busyDo(() async {
    final info = await _lobby.createRoom(
      seed: save?.run.seed ?? Random().nextInt(1 << 30),
      host: _me,
      sessionId: save?.id,
    );
    _slot = 0;
    _watch(info.code);
    setState(() => _room = info);
  });

  Future<void> _join() async {
    final code = _codeField.text.trim().toUpperCase();
    if (code.isEmpty) return;
    await _busyDo(() async {
      final joined = await _lobby.joinRoom(
        code,
        name: _me.name,
        heroClass: _me.heroClass,
        savedSessions: {for (final c in _hero?.coopRuns ?? const []) c.id},
      );
      _slot = joined.slot;
      _watch(joined.room.code);
      setState(() => _room = joined.room);
    });
  }

  Future<void> _forget(CoopRunSave save) async {
    final hero = _hero;
    if (hero == null) return;
    ref.read(rosterProvider.notifier).update(hero.withoutCoopRun(save.id));
  }

  Future<void> _startAsHost() async {
    final room = _room!;
    await _lobby.start(room.code);
    _launch(room.copyWith(started: true));
  }

  void _launch(CoopRoomInfo info) {
    if (_launched || !mounted) return;
    _launched = true;
    context.pushReplacement(
      Routes.game,
      extra: CoopSessionArgs(
        code: info.code,
        slot: _slot!,
        seed: info.seed,
        sessionId: info.sessionId,
        members: info.members,
      ),
    );
  }

  CharacterClass _classOf(String name) => CharacterClass.values.firstWhere(
    (c) => c.name == name,
    orElse: () => CharacterClass.warrior,
  );

  @override
  Widget build(BuildContext context) {
    final sk = context.skin;
    final room = _room;
    final hero = ref.watch(characterProvider);
    final saves = [
      for (final c in hero?.coopRuns ?? const <CoopRunSave>[])
        if (c.host) c,
    ];
    final note = Text(
      'Up to 3 heroes. Monsters grow 1.5x stronger for every extra hero. '
      'Each hero picks up their own gold; an item goes to whoever reaches it '
      'first. Fallen heroes watch the others, and a slain superboss revives '
      'them. Sessions are saved after every boss.',
      textAlign: TextAlign.center,
      style: UiText.dim(sk, size: 11),
    );
    final error = _error == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _error!,
              textAlign: TextAlign.center,
              style: UiText.body(
                sk,
                size: 13,
              ).copyWith(color: const Color(0xFFFF8A70)),
            ),
          );
    return ApeironPage(
      title: 'Co-op Dungeon',
      subtitle: 'Multiplayer adventures',
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(right: 8),
        child: room == null
            ? Column(
                children: [
                  PlankButton(
                    label: 'Host a room',
                    icon: UiIcon.swords,
                    width: 250,
                    height: 46,
                    primary: true,
                    onPressed: _busy ? null : () => _host(),
                  ),
                  if (saves.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text('Saved sessions', style: UiText.gold(sk, size: 15)),
                    const SizedBox(height: 4),
                    for (final save in saves)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: InsetBox(
                          padding: const EdgeInsets.fromLTRB(10, 6, 8, 6),
                          child: Row(
                            children: [
                              const UiIconView(UiIcon.party, size: 34),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'After room ${save.run.room + 1}',
                                      style: UiText.gold(sk, size: 14),
                                    ),
                                    Text(
                                      save.party.isEmpty
                                          ? 'Solo'
                                          : 'With ${save.party.join(', ')}'
                                                '${save.run.dead ? '  (you had fallen)' : ''}',
                                      style: UiText.dim(sk),
                                    ),
                                  ],
                                ),
                              ),
                              RoundButton(
                                icon: UiIcon.trash,
                                size: 32,
                                tooltip: 'Forget this save',
                                onPressed: _busy ? null : () => _forget(save),
                              ),
                              const SizedBox(width: 6),
                              PlankButton(
                                label: 'Resume',
                                height: 34,
                                onPressed: _busy ? null : () => _host(save),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                  const SizedBox(height: 10),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: InsetField(
                      controller: _codeField,
                      hint: 'Enter room code',
                      icon: UiIcon.key,
                      capitalization: TextCapitalization.characters,
                      onSubmitted: (_) => _busy ? null : _join(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  PlankButton(
                    label: 'Join room',
                    icon: UiIcon.door,
                    width: 250,
                    height: 46,
                    onPressed: _busy ? null : _join,
                  ),
                  ?error,
                  const SizedBox(height: 10),
                  note,
                ],
              )
            : Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text('Room code', style: UiText.dim(sk, size: 13)),
                      const SizedBox(width: 10),
                      InsetBox(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 4,
                        ),
                        child: SelectableText(
                          room.code,
                          style: UiText.gold(
                            sk,
                            size: 26,
                          ).copyWith(letterSpacing: 6),
                        ),
                      ),
                    ],
                  ),
                  if (room.resumed)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        'Saved session: only its original party can join.',
                        style: UiText.dim(sk),
                      ),
                    ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var slot = 0; slot < kMaxCoopPlayers; slot++)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: _SeatCard(
                            slot: slot,
                            member: room.members
                                .where((m) => m.slot == slot)
                                .firstOrNull,
                            you: slot == _slot,
                            classOf: _classOf,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_isHost)
                    PlankButton(
                      label: 'Start dungeon',
                      icon: UiIcon.play,
                      primary: true,
                      width: 240,
                      height: 46,
                      onPressed: room.guests.isEmpty ? null : _startAsHost,
                    )
                  else
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const ApeironLoader(size: 20),
                        const SizedBox(width: 10),
                        Text(
                          'Waiting for the host to start...',
                          style: UiText.body(sk, size: 14),
                        ),
                      ],
                    ),
                  ?error,
                  const SizedBox(height: 10),
                  note,
                ],
              ),
      ),
    );
  }
}

/// One of the three places in a room.
class _SeatCard extends StatelessWidget {
  const _SeatCard({
    required this.slot,
    required this.member,
    required this.you,
    required this.classOf,
  });
  final int slot;
  final CoopMember? member;
  final bool you;
  final CharacterClass Function(String) classOf;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final m = member;
    return Column(
      children: [
        PortraitFrame(
          width: 92,
          height: 96,
          selected: you,
          child: m == null
              ? Opacity(
                  opacity: .35,
                  child: UiIconView(UiIcon.person, size: 46),
                )
              : PixelSprite(classSprite(classOf(m.heroClass)), height: 52),
        ),
        const SizedBox(height: 4),
        Text(
          slot == 0 ? 'Host' : 'Player ${slot + 1}',
          style: UiText.dim(s, size: 11),
        ),
        SizedBox(
          width: 110,
          child: Text(
            m == null ? 'waiting...' : '${m.name}${you ? ' (you)' : ''}',
            maxLines: 1,
            textAlign: TextAlign.center,
            overflow: TextOverflow.ellipsis,
            style: m == null ? UiText.dim(s) : UiText.gold(s, size: 13),
          ),
        ),
        if (m != null)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              UiIconView(classIcon(classOf(m.heroClass)), size: 14),
              const SizedBox(width: 3),
              Text(
                classOf(m.heroClass).displayName,
                style: UiText.body(s, size: 11),
              ),
            ],
          ),
      ],
    );
  }
}
