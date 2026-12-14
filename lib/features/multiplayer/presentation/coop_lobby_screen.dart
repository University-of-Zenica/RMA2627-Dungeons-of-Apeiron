import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_router.dart';
import '../../../game/coop/coop_transport.dart';
import '../../character/domain/character_class.dart';
import '../data/coop_lobby_repository.dart';

/// 2-player co-op lobby: host a room and share its code, or join one.
class CoopLobbyScreen extends ConsumerStatefulWidget {
  const CoopLobbyScreen({super.key});

  @override
  ConsumerState<CoopLobbyScreen> createState() => _CoopLobbyScreenState();
}

class _CoopLobbyScreenState extends ConsumerState<CoopLobbyScreen> {
  final _codeField = TextEditingController();
  CoopRoomInfo? _room;
  CoopRole? _role;
  String? _error;
  bool _busy = false;
  bool _launched = false;
  StreamSubscription<CoopRoomInfo?>? _sub;

  String get _name => ref.read(characterProvider)?.name ?? 'Hero';

  @override
  void dispose() {
    _sub?.cancel();
    _codeField.dispose();
    // Leaving the lobby without starting abandons the room.
    final room = _room;
    if (room != null && !_launched && _role == CoopRole.host) {
      ref.read(coopLobbyProvider).closeRoom(room.code);
    }
    super.dispose();
  }

  void _watch(String code) {
    _sub?.cancel();
    _sub = ref.read(coopLobbyProvider).watch(code).listen((info) {
      if (!mounted) return;
      if (info == null) {
        setState(() {
          _room = null;
          _error = 'The room was closed.';
        });
        return;
      }
      setState(() => _room = info);
      if (info.started && _role == CoopRole.guest) _launch(info);
    });
  }

  Future<void> _host() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final info = await ref
          .read(coopLobbyProvider)
          .createRoom(seed: Random().nextInt(1 << 30), hostName: _name);
      _role = CoopRole.host;
      _watch(info.code);
      setState(() => _room = info);
    } catch (e) {
      setState(() => _error = 'Could not create a room: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join() async {
    final code = _codeField.text.trim().toUpperCase();
    if (code.isEmpty) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final info = await ref.read(coopLobbyProvider).joinRoom(code, _name);
      if (info == null) {
        setState(() => _error = 'No free room with that code.');
      } else {
        _role = CoopRole.guest;
        _watch(info.code);
        setState(() => _room = info);
      }
    } catch (e) {
      setState(() => _error = 'Could not join: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startAsHost() async {
    final room = _room!;
    await ref.read(coopLobbyProvider).start(room.code);
    _launch(room.copyWith(started: true));
  }

  void _launch(CoopRoomInfo info) {
    if (_launched || !mounted) return;
    _launched = true;
    context.pushReplacement(
      Routes.game,
      extra: CoopSessionArgs(code: info.code, role: _role!, seed: info.seed),
    );
  }

  @override
  Widget build(BuildContext context) {
    final room = _room;
    return Scaffold(
      appBar: AppBar(title: const Text('Co-op Dungeon')),
      body: Center(
        child: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (room == null) ...[
                  FilledButton(
                    onPressed: _busy ? null : _host,
                    child: const Text('Host a room'),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: _codeField,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Room code',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  FilledButton(
                    onPressed: _busy ? null : _join,
                    child: const Text('Join room'),
                  ),
                ] else ...[
                  Text(
                    'Room ${room.code}',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 8),
                  Text('Host: ${room.hostName}'),
                  Text('Guest: ${room.guestName ?? 'waiting for a player...'}'),
                  const SizedBox(height: 16),
                  if (_role == CoopRole.host)
                    FilledButton(
                      onPressed: room.guestName == null ? null : _startAsHost,
                      child: const Text('Start dungeon'),
                    )
                  else
                    const Text('Waiting for the host to start...'),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    _error!,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'Host-authoritative co-op: the host simulates the dungeon, '
                  'the guest mirrors it. Both heroes share kill XP.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
