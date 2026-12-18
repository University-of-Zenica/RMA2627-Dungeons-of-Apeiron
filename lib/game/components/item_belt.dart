import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flutter/painting.dart';

import '../../ui/paint.dart';
import '../../ui/rarity.dart';
import '../../ui/fonts.dart';
import '../apeiron_game.dart';
import '../art/game_art.dart';
import '../art/sfx.dart';
import '../combat/utility_items.dart';

/// The bag's six slots at the bottom of the screen; a tap uses the item,
/// holding a slot drops one.
class ItemBelt extends PositionComponent with TapCallbacks {
  ItemBelt(this.game)
    : super(
        size: Vector2(Bag.slots * _step - _gap, _slot),
        anchor: Anchor.bottomCenter,
        priority: 90,
      );

  final ApeironGame game;
  static const _slot = 42.0, _gap = 4.0, _step = _slot + _gap;

  static final _fill = Paint();
  final _counts = <int, TextPainter>{};
  int _pressed = -1;

  /// Red flash of a slot whose item could not be used.
  double _denied = 0;

  @override
  void update(double dt) {
    position.setValues(game.size.x / 2, game.size.y - 8);
    _denied = math.max(0, _denied - dt);
  }

  /// The slot under the finger was held: its item is dropped, not used.
  bool _held = false;

  String? _idAt(int slot) {
    final ids = game.bag.items.keys.toList();
    return slot >= 0 && slot < ids.length ? ids[slot] : null;
  }

  @override
  void onTapDown(TapDownEvent event) {
    _pressed = event.localPosition.x ~/ _step;
    _held = false;
  }

  /// Holding a slot drops one of its items at the hero's feet.
  @override
  void onLongTapDown(TapDownEvent event) {
    final id = _idAt(_pressed);
    if (id == null) return;
    _held = true;
    game.dropItem(id);
  }

  @override
  void onTapUp(TapUpEvent event) {
    if (_held) return;
    final id = _idAt(_pressed);
    if (id != null && !game.useItem(id)) {
      _denied = 0.25;
      Sfx.play('denied', volume: 0.45);
    }
  }

  @override
  void render(Canvas canvas) {
    if (game.inScene) return;
    final art = game.hudArt;
    // The plank the slots sit on.
    art.draw(
      canvas,
      'belt',
      Size(size.x + 16, _slot + 10),
      const Offset(-8, -5),
      (c, s) {
        final r = RRect.fromRectAndRadius(
          Offset.zero & s,
          const Radius.circular(8),
        );
        UiPaint.frame(
          c,
          r,
          art.skin,
          thickness: 5,
          gems: false,
          fittings: false,
        );
        UiPaint.surface(
          c,
          (Offset.zero & s).deflate(5),
          art.skin,
          plank: 80,
          lite: true,
        );
        for (var i = 0; i < Bag.slots; i++) {
          UiPaint.inset(
            c,
            RRect.fromRectAndRadius(
              Rect.fromLTWH(8 + i * _step, 5, _slot, _slot),
              const Radius.circular(6),
            ),
            art.skin,
          );
        }
      },
      opacity: .92,
    );
    final items = game.bag.items.entries.toList();
    for (var i = 0; i < items.length && i < Bag.slots; i++) {
      final item = utilityById(items[i].key)!;
      final box = Rect.fromLTWH(i * _step, 0, _slot, _slot);
      final rarity = Rarity.ofWeight(item.rarity);
      if (rarity != Rarity.common) {
        _fill
          ..color = rarity.color.withValues(alpha: .28)
          ..style = PaintingStyle.fill;
        canvas.drawRRect(
          RRect.fromRectAndRadius(box.deflate(4), const Radius.circular(4)),
          _fill,
        );
      }
      if (_denied > 0 && i == _pressed) {
        _fill.color = const Color(0xB0A02020);
        canvas.drawRRect(
          RRect.fromRectAndRadius(box.deflate(3), const Radius.circular(5)),
          _fill,
        );
      }
      final icon = GameArt.still(item.icon);
      if (icon != null) {
        GameArt.drawAnim(
          canvas,
          [icon],
          0,
          Offset(box.center.dx, _slot - 6),
          28 / icon.srcSize.y,
          recolor: item.recolor,
        );
      }
      final n = items[i].value;
      (_counts[n] ??= TextPainter(
        text: TextSpan(
          text: '$n',
          style: TextStyle(
            fontFamily: UiFont.pixel,
            color: Color(0xFFFFF4D6),
            fontSize: 12,
            fontWeight: FontWeight.w700,
            fontVariations: UiFont.pixelWeight(FontWeight.w700),
            shadows: [
              Shadow(offset: Offset(1, 1), color: Color(0xFF000000)),
              Shadow(offset: Offset(1, 1), color: Color(0xFF000000)),
            ],
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout()).paint(canvas, Offset(box.right - 12, _slot - 17));
    }
  }
}
