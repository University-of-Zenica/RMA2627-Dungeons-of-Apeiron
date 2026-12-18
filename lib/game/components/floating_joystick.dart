import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';

/// A joystick that appears wherever the thumb lands on the left part of
/// the screen, so the touch is always its centre. Dragging past the rim
/// pulls the whole stick along. At rest it waits, faded, bottom-left.
class FloatingJoystick extends PositionComponent
    with HasGameReference, DragCallbacks, HasVisibility {
  FloatingJoystick({
    required this.knob,
    required this.background,
    this.mirrored = false,
  }) : super(priority: 80);

  /// Left-handed layout: the stick lives on the right side. Call
  /// [onGameResize] after changing it.
  bool mirrored;

  final PositionComponent knob;
  final PositionComponent background;

  /// How far the knob is pulled from the centre, at most [knobRadius].
  final Vector2 delta = Vector2.zero();
  final Vector2 _centre = Vector2.zero();
  int? _pointer;

  double get knobRadius => background.size.x / 2;
  Vector2 get relativeDelta => delta / knobRadius;
  double get intensity => delta.length2 / (knobRadius * knobRadius);
  bool get active => _pointer != null;

  JoystickDirection get direction =>
      delta.isZero() ? JoystickDirection.idle : JoystickDirection.up;

  static const _restLeft = 44.0, _restBottom = 30.0;

  @override
  Future<void> onLoad() async {
    background.anchor = Anchor.center;
    knob.anchor = Anchor.center;
    addAll([background, knob]);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    // Left side of the screen below the hero panel, stopping short of the
    // item belt in the middle.
    const beltHalf = 144.0;
    final width = math.max(
      math.min(size.x * .42, size.x / 2 - beltHalf),
      120.0,
    );
    final top = size.y * .28;
    position.setValues(mirrored ? size.x - width : 0, top);
    this.size.setValues(width, size.y - top);
    if (!active) _rest();
  }

  void _rest() {
    _centre.setValues(
      mirrored ? size.x - _restLeft - knobRadius : _restLeft + knobRadius,
      size.y - _restBottom - knobRadius,
    );
    delta.setZero();
    _place();
  }

  void _place() {
    background.position.setFrom(_centre);
    knob.position
      ..setFrom(_centre)
      ..add(delta);
  }

  /// Keeps the ring fully on screen.
  void _clampCentre() {
    final r = knobRadius;
    _centre
      ..x = _centre.x.clamp(r + 4, math.max(r + 4, size.x - r))
      ..y = _centre.y.clamp(r, math.max(r, size.y - r - 4));
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    if (_pointer != null) return;
    _pointer = event.pointerId;
    _centre.setFrom(event.localPosition);
    _clampCentre();
    _follow(event.localPosition);
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    if (event.pointerId != _pointer) return;
    _follow(event.localEndPosition);
  }

  void _follow(Vector2 finger) {
    final pull = finger - _centre;
    final r = knobRadius;
    if (pull.length > r) {
      // Drag the base behind the thumb, like a leash.
      _centre.add(pull.normalized()..scale(pull.length - r));
      _clampCentre();
    }
    delta.setFrom(finger - _centre);
    if (delta.length > r) delta.scaleTo(r);
    // A tiny dead zone so a resting thumb does not creep.
    if (delta.length < r * .08) delta.setZero();
    _place();
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    if (event.pointerId == _pointer) _release();
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    if (event.pointerId == _pointer) _release();
  }

  void _release() {
    _pointer = null;
    _rest();
  }

  static final _fade = Paint()..color = const Color(0x80FFFFFF);

  @override
  void update(double dt) {
    // A cutscene hides the stick: let go of the thumb too.
    if (!isVisible && active) _release();
  }

  @override
  void renderTree(Canvas canvas) {
    if (!isVisible) return;
    // Faded while waiting for a thumb.
    if (active) return super.renderTree(canvas);
    canvas.saveLayer(
      Rect.fromCircle(
        center: Offset(position.x + _centre.x, position.y + _centre.y),
        radius: knobRadius + 6,
      ),
      _fade,
    );
    super.renderTree(canvas);
    canvas.restore();
  }
}
