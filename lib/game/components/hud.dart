import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flutter/painting.dart'
    show TextPainter, TextSpan, TextStyle, TextDirection;

import '../apeiron_game.dart';

/// Screen-space HUD: HP bar, kill count and room / death banners.
class Hud extends PositionComponent {
  Hud(this.game) : super(priority: 100);

  final ApeironGame game;

  @override
  void render(Canvas canvas) {
    final p = game.player;
    const x = 64.0, y = 14.0, w = 170.0, h = 14.0;
    canvas.drawRect(
      const Rect.fromLTWH(x, y, w, h),
      Paint()..color = const Color(0xAA000000),
    );
    canvas.drawRect(
      Rect.fromLTWH(x, y, w * (p.hp / p.maxHp), h),
      Paint()..color = const Color(0xFFB03030),
    );
    canvas.drawRect(
      const Rect.fromLTWH(x, y + 16, w, 8),
      Paint()..color = const Color(0xAA000000),
    );
    canvas.drawRect(
      Rect.fromLTWH(x, y + 16, w * (p.mp / p.maxMp), 8),
      Paint()..color = const Color(0xFF3A6AB8),
    );
    _text(
      canvas,
      'MP ${p.mp}/${p.maxMp}   ${game.ability.kind.name} rank ${game.abilityLevel}${p.abilityCooldownLeft > 0 ? ' (${p.abilityCooldownLeft.ceil()}s)' : ''}',
      x + 4,
      y + 44,
      11,
    );
    _text(
      canvas,
      'HP ${p.hp}/${p.maxHp}   Lv ${game.level}   Gold ${game.gold}   ${game.inSideRoom ? 'Side room' : 'Room ${game.roomIndex + 1}/20'}',
      x + 4,
      y + 26,
      12,
    );

    if (p.isDead) {
      _banner(canvas, 'You have fallen');
    } else if (game.phase == RoomPhase.victory) {
      _banner(canvas, 'The dungeon is conquered!');
    } else if (game.phase == RoomPhase.unlocked) {
      _banner(canvas, 'Room cleared — head through the right door');
    }
  }

  void _banner(Canvas canvas, String text) {
    final size = game.size;
    _text(canvas, text, size.x / 2 - text.length * 5.2, 48, 20);
  }

  void _text(Canvas canvas, String s, double x, double y, double fs) {
    final tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: const Color(0xFFF2E6C9),
          fontSize: fs,
          fontWeight: FontWeight.bold,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(x, y));
  }
}
