import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../game/apeiron_game.dart';
import '../../character/domain/character_class.dart';

class GameScreen extends ConsumerStatefulWidget {
  const GameScreen({super.key});

  @override
  ConsumerState<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends ConsumerState<GameScreen> {
  late final ApeironGame _game;

  @override
  void initState() {
    super.initState();
    final c = ref.read(characterProvider)?.characterClass;
    final ranged = c == CharacterClass.archer || c == CharacterClass.mage;
    _game = ApeironGame(
      maxHp: c?.hp ?? 100,
      attackPower: c?.attack ?? 10,
      defense: c?.defense ?? 5,
      speed: (c?.speed ?? 110) * 0.75,
      attackRange: ranged ? 90 : 52,
      onDeath: _onDeath,
    );
  }

  void _onDeath() {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('You have fallen'),
        content: Text('Enemies slain: ${_game.kills}'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              context.pop();
            },
            child: const Text('Return'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          GameWidget(game: _game),
          SafeArea(
            child: Align(
              alignment: Alignment.topLeft,
              child: IconButton(
                tooltip: 'Leave dungeon',
                icon: const Icon(Icons.arrow_back),
                onPressed: () => context.pop(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
