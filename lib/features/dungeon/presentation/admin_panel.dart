import 'package:flutter/material.dart';

import '../../../game/apeiron_game.dart';
import '../../../ui/widgets.dart';

/// Admin-only playtest tools: god mode and skipping ahead through the run.
Future<void> showAdminPanel(BuildContext context, ApeironGame game) =>
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .6),
      builder: (ctx) => ApeironDialog(
        title: 'Admin',
        maxWidth: 420,
        onClose: () => Navigator.of(ctx).pop(),
        child: _AdminPanel(game: game),
      ),
    );

class _AdminPanel extends StatefulWidget {
  const _AdminPanel({required this.game});
  final ApeironGame game;

  @override
  State<_AdminPanel> createState() => _AdminPanelState();
}

class _AdminPanelState extends State<_AdminPanel> {
  ApeironGame get game => widget.game;

  /// Skips, then closes the panel so the new room can be seen.
  void _skip({int? to}) {
    game.skipRoom(to: to);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    // Rooms are counted from 1 on screen, from 0 in the game.
    final here = game.roomIndex + 1;
    final boss = game.nextBossRoom;
    final superboss = game.nextSuperbossRoom;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InsetBox(
          padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
          child: Row(
            children: [
              const UiIconView(UiIcon.shield, size: 30),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'God mode',
                  style: UiText.body(s, size: 14, weight: FontWeight.w700),
                ),
              ),
              PixelToggle(
                value: game.godMode,
                onChanged: (v) => setState(() => game.godMode = v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'You are in room $here',
          textAlign: TextAlign.center,
          style: UiText.dim(s),
        ),
        const SizedBox(height: 6),
        PlankButton(
          label: 'Next room',
          icon: UiIcon.door,
          primary: true,
          onPressed: () => _skip(),
        ),
        const SizedBox(height: 6),
        PlankButton(
          label: 'Next boss (room ${boss + 1})',
          icon: UiIcon.skull,
          onPressed: () => _skip(to: boss),
        ),
        const SizedBox(height: 6),
        PlankButton(
          label: 'Next superboss (room ${superboss + 1})',
          icon: UiIcon.crown,
          onPressed: () => _skip(to: superboss),
        ),
      ],
    );
  }
}
