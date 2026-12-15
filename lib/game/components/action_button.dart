import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/input.dart';
import 'package:flutter/painting.dart';

import '../art/game_art.dart';

/// Round touch button with a weapon icon or symbol and a cooldown sweep.
class ActionButton extends HudMarginComponent with TapCallbacks, HasVisibility {
  ActionButton({
    required this.label,
    required this.radius,
    required this.color,
    required this.onPressed,
    required EdgeInsets super.margin,
    this.onReleased,
    this.icon,
    this.recolor,
    this.cooldown,
    this.enabled,
  }) : super(size: Vector2.all(radius * 2));

  final String label;
  final double radius;
  final Color color;
  final String? icon;
  final int? recolor;
  final void Function() onPressed;
  final void Function()? onReleased;

  /// Remaining cooldown as a fraction (1 = just used).
  final double Function()? cooldown;
  final bool Function()? enabled;
  bool _down = false;

  late final TextPainter _text = TextPainter(
    text: TextSpan(
      text: label,
      style: TextStyle(
        color: const Color(0xFFF2E6C9),
        fontSize: radius * 0.32,
        fontWeight: FontWeight.w800,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  static final _fill = Paint();
  static final _edge = Paint()..style = PaintingStyle.stroke;

  @override
  void onTapDown(TapDownEvent event) {
    _down = true;
    onPressed();
  }

  @override
  void onTapUp(TapUpEvent event) => _release();

  @override
  void onTapCancel(TapCancelEvent event) => _release();

  void _release() {
    _down = false;
    onReleased?.call();
  }

  @override
  void render(Canvas canvas) {
    final c = Offset(radius, radius);
    final usable = enabled?.call() ?? true;
    final r = _down ? radius * 0.93 : radius;
    _fill.color = color.withAlpha(usable ? (_down ? 230 : 170) : 80);
    canvas.drawCircle(c, r, _fill);
    _edge
      ..color = const Color(0xFFB89B5E).withAlpha(usable ? 230 : 90)
      ..strokeWidth = 2.5;
    canvas.drawCircle(c, r, _edge);
    final sprite = icon == null ? null : GameArt.still(icon!);
    if (sprite != null) {
      GameArt.drawWeapon(
        canvas,
        sprite,
        c - Offset(0, radius * 0.12),
        math.pi / 4,
        centred: true,
        scale: radius * 1.15 / sprite.srcSize.y,
        recolor: recolor,
      );
    }
    _text.paint(
      canvas,
      Offset(
        radius - _text.width / 2,
        sprite == null ? radius - _text.height / 2 : radius * 1.42,
      ),
    );
    final left = cooldown?.call() ?? 0;
    if (left > 0) {
      _fill.color = const Color(0x99000000);
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        -math.pi * 2 * left,
        true,
        _fill,
      );
    }
  }
}
