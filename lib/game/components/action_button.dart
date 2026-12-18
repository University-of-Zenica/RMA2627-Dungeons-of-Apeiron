import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/input.dart';
import 'package:flutter/painting.dart';

import '../../ui/gen_art.dart';
import '../../ui/icons.dart';
import '../art/game_art.dart';
import 'hud_art.dart';

/// Round touch button: a metal-ringed glass orb with a weapon sprite or a
/// painted icon, and a cooldown sweep.
class ActionButton extends HudMarginComponent with TapCallbacks, HasVisibility {
  ActionButton({
    required this.art,
    required this.radius,
    required this.color,
    required this.onPressed,
    required EdgeInsets super.margin,
    this.onReleased,
    this.icon,
    this.symbol,
    this.recolor,
    this.cooldown,
    this.enabled,
    this.gen,
  }) : super(size: Vector2.all(radius * 2));

  /// Generated icon (`assets/images/gen/<gen>.png`) used instead, if added.
  final String? gen;

  final HudArt art;
  final double radius;
  final Color color;

  /// Weapon sprite name, or a painted [symbol].
  final String? icon;
  final UiIcon? symbol;
  final int? recolor;
  final void Function() onPressed;
  final void Function()? onReleased;

  /// Remaining cooldown as a fraction (1 = just used).
  final double Function()? cooldown;
  final bool Function()? enabled;
  bool _down = false;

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
    final scale = _down ? .93 : 1.0;
    art.draw(
      canvas,
      'orb:$radius:${color.toARGB32()}',
      Size.square(radius * 2),
      Offset.zero,
      (cv, s) => HudArt.drawOrb(cv, s, art.skin, color),
      scale: scale,
      opacity: usable ? 1 : .55,
    );
    final sprite = icon == null ? null : GameArt.still(icon!);
    final made = gen == null ? null : GenArt.image(gen!);
    if (made != null) {
      final s = radius * 1.1 * scale;
      canvas.drawImageRect(
        made,
        Rect.fromLTWH(0, 0, made.width.toDouble(), made.height.toDouble()),
        Rect.fromCenter(center: c, width: s, height: s),
        GameArt.pixelPaint,
      );
    } else if (sprite != null) {
      GameArt.drawWeapon(
        canvas,
        sprite,
        c,
        math.pi / 4,
        centred: true,
        scale: radius * 1.05 * scale / sprite.srcSize.y,
        recolor: recolor,
      );
    } else if (symbol != null) {
      art.icon(
        canvas,
        symbol!,
        c,
        radius * .95 * scale,
        opacity: usable ? 1 : .5,
      );
    }
    final left = cooldown?.call() ?? 0;
    final r = radius * .7 * scale;
    if (left > 0) {
      _fill.color = const Color(0xA0000000);
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r),
        -math.pi / 2,
        -math.pi * 2 * left,
        true,
        _fill,
      );
      _edge
        ..color = art.skin.trimLight.withValues(alpha: .9)
        ..strokeWidth = 2.5;
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: radius * .86 * scale),
        -math.pi / 2,
        math.pi * 2 * (1 - left),
        false,
        _edge,
      );
    }
  }
}
