import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/painting.dart';

import '../apeiron_game.dart';
import '../art/game_art.dart';
import '../combat/utility_items.dart';

/// The bag's six slots at the bottom of the screen; a tap uses the item.
class ItemBelt extends PositionComponent with TapCallbacks {
  ItemBelt(this.game)
    : super(
        size: Vector2(Bag.slots * _step - _gap, _slot),
        anchor: Anchor.bottomCenter,
        priority: 90,
      );

  final ApeironGame game;
  static const _slot = 40.0, _gap = 5.0, _step = _slot + _gap;

  static final _fill = Paint();
  static final _edge = Paint()..style = PaintingStyle.stroke;
  final _counts = <int, TextPainter>{};
  int _pressed = -1;

  /// Red flash of a slot whose item could not be used.
  double _denied = 0;

  @override
  void update(double dt) {
    position.setValues(game.size.x / 2, game.size.y - 10);
    _denied = math.max(0, _denied - dt);
  }

  @override
  void onTapDown(TapDownEvent event) {
    _pressed = event.localPosition.x ~/ _step;
    final ids = game.bag.items.keys.toList();
    if (_pressed < ids.length && !game.useItem(ids[_pressed])) _denied = 0.25;
  }

  @override
  void render(Canvas canvas) {
    if (game.inScene) return;
    final items = game.bag.items.entries.toList();
    for (var i = 0; i < Bag.slots; i++) {
      final box = RRect.fromRectAndRadius(
        Rect.fromLTWH(i * _step, 0, _slot, _slot),
        const Radius.circular(7),
      );
      final filled = i < items.length;
      final denied = _denied > 0 && i == _pressed;
      _fill.color = Color(
        denied
            ? 0xC0702020
            : filled
            ? 0xB0201812
            : 0x50100C0A,
      );
      canvas.drawRRect(box, _fill);
      _edge
        ..color = Color(filled ? 0xD8B89B5E : 0x50B89B5E)
        ..strokeWidth = filled ? 2 : 1;
      canvas.drawRRect(box, _edge);
      if (!filled) continue;
      final item = utilityById(items[i].key)!;
      final icon = GameArt.still(item.icon);
      if (icon != null) {
        GameArt.drawAnim(
          canvas,
          [icon],
          0,
          Offset(i * _step + _slot / 2, _slot - 5),
          30 / icon.srcSize.y,
          recolor: item.recolor,
        );
      }
      final n = items[i].value;
      (_counts[n] ??= TextPainter(
        text: TextSpan(
          text: '$n',
          style: const TextStyle(
            color: Color(0xFFF2E6C9),
            fontSize: 12,
            fontWeight: FontWeight.w900,
            shadows: [Shadow(blurRadius: 3, color: Color(0xFF000000))],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout()).paint(canvas, Offset(i * _step + _slot - 11, _slot - 16));
    }
  }
}
