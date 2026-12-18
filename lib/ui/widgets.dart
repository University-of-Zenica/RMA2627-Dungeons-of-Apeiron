import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../game/art/sfx.dart';
import '../game/generation/seeded_random.dart';
import 'fonts.dart';
import 'icons.dart';
import 'dungeon_backdrop.dart';
import 'paint.dart';
import 'pixel.dart';
import 'rarity.dart';
import 'skin.dart';

export 'fonts.dart';
export 'icons.dart';
export 'pixel.dart' show kUiPixel, Pixelated;
export 'rarity.dart';
export 'skin.dart';

/// Hands the active [UiSkin] down the widget tree.
class SkinScope extends InheritedWidget {
  const SkinScope({super.key, required this.skin, required super.child});
  final UiSkin skin;

  static UiSkin of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SkinScope>()?.skin ??
      kStoneSkin;

  @override
  bool updateShouldNotify(SkinScope old) => old.skin.id != skin.id;
}

/// Every button knocks on wood.
void _press(VoidCallback action) {
  Sfx.play('click', volume: .5);
  action();
}

extension SkinContext on BuildContext {
  UiSkin get skin => SkinScope.of(this);
}

/// Text on boards: serif, warm, with a dark drop shadow.
abstract final class UiText {
  /// Hard one-pixel drop shadow, as pixel art has no blur.
  static List<Shadow> hardShadow(Color c, double size) => [
    Shadow(offset: Offset(0, size >= 15 ? 2 : 1.5), color: c),
  ];

  /// All small text uses the pixel face; bold text is a little heavier.
  static TextStyle body(UiSkin s, {double size = 14, FontWeight? weight}) {
    final heavy = weight != null && weight.value >= 700;
    return TextStyle(
      fontFamily: UiFont.pixel,
      fontSize: size * 1.06,
      fontWeight: heavy ? FontWeight.w700 : FontWeight.w400,
      fontVariations: UiFont.pixelWeight(
        heavy ? FontWeight.w700 : (weight ?? FontWeight.w400),
      ),
      color: s.text,
      height: 1.25,
      shadows: hardShadow(
        s.isLight ? const Color(0x66FFFFFF) : const Color(0xDD000000),
        size,
      ),
    );
  }

  static TextStyle dim(UiSkin s, {double size = 12}) =>
      body(s, size: size, weight: FontWeight.w500).copyWith(color: s.textDim);

  static TextStyle gold(UiSkin s, {double size = 16}) => body(
    s,
    size: size,
    weight: FontWeight.w800,
  ).copyWith(color: s.isLight ? s.title : s.trimLight);

  /// Text on primary (amber) buttons.
  static TextStyle onPrimary({double size = 16}) => TextStyle(
    fontFamily: UiFont.pixel,
    fontSize: size * 1.06,
    fontWeight: FontWeight.w700,
    fontVariations: UiFont.pixelWeight(FontWeight.w700),
    color: const Color(0xFFFFF4D6),
    letterSpacing: .5,
    shadows: hardShadow(const Color(0xFF5A2A08), size),
  );
}

/// Painted icon.
class UiIconView extends StatelessWidget {
  const UiIconView(this.icon, {super.key, this.size = 28, this.tint});
  final UiIcon icon;
  final double size;
  final Color? tint;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CustomPaint(painter: _IconPainter(icon, tint)),
  );
}

class _IconPainter extends CustomPainter {
  _IconPainter(this.icon, this.tint);
  final UiIcon icon;
  final Color? tint;

  @override
  void paint(Canvas canvas, Size size) =>
      UiIcons.paint(canvas, icon, Offset.zero & size, tint: tint);

  @override
  bool shouldRepaint(_IconPainter old) => old.icon != icon || old.tint != tint;
}

/// Title lettering: gold gradient with a dark carved outline.
class GoldTitle extends StatelessWidget {
  const GoldTitle(
    this.text, {
    super.key,
    this.size = 30,
    this.upper = true,
    this.letterSpacing = 2,
  });
  final String text;
  final double size;
  final bool upper;
  final double letterSpacing;

  /// Below this size Cinzel has too few pixels to read; the pixel face is
  /// used instead.
  static const _carvedFrom = 17.0;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final painter = _TitlePainter(
      upper ? text.toUpperCase() : text,
      size,
      letterSpacing,
      s.isLight,
      s.title,
      carved: size >= _carvedFrom,
    );
    return SizedBox.fromSize(
      size: painter.measure(),
      child: Stack(
        children: [
          // Invisible copy of the words for screen readers and tests.
          Positioned.fill(
            child: Opacity(
              opacity: 0,
              child: Text(
                upper ? text.toUpperCase() : text,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
              ),
            ),
          ),
          Positioned.fill(
            child: CustomPaint(
              painter: painter.carved ? Pixelated(painter, bleed: 12) : painter,
            ),
          ),
        ],
      ),
    );
  }
}

/// Gold lettering with a solid dark outline and drop shadow, in three hard
/// bands of colour like hand-pixelled text.
class _TitlePainter extends CustomPainter {
  _TitlePainter(
    this.text,
    this.size,
    this.spacing,
    this.light,
    this.mid, {
    required this.carved,
  });
  final String text;
  final double size;
  final double spacing;
  final bool light;
  final Color mid;
  final bool carved;

  /// Outline thickness: one interface pixel for carved titles.
  double get _k => carved ? kUiPixel : math.max(1.0, size * .07);

  TextPainter _layout(Paint? fg, Color? color) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontFamily: carved ? UiFont.title : UiFont.pixel,
        fontSize: carved ? size : size * 1.06,
        fontWeight: FontWeight.w700,
        fontVariations: carved
            ? UiFont.w900
            : UiFont.pixelWeight(FontWeight.w700),
        letterSpacing: carved ? spacing : spacing * .4,
        height: 1.1,
        foreground: fg,
        color: fg == null ? color : null,
      ),
    ),
    textDirection: TextDirection.ltr,
    maxLines: 1,
  )..layout();

  Size measure() {
    final t = _layout(null, const Color(0xFF000000));
    return Size(t.width + _k * 2, t.height + _k * 3);
  }

  @override
  void paint(Canvas canvas, Size box) {
    final ink = light ? const Color(0xFFF6EAD2) : const Color(0xFF1E1008);
    final hi = light ? const Color(0xFFD8A060) : const Color(0xFFFFF0A8);
    final lo = light ? const Color(0xFF5A3414) : const Color(0xFFB06A18);
    final k = _k;
    final at = Offset(k, k);
    final dark = _layout(null, ink);
    // Drop shadow, then a solid outline all round.
    dark.paint(canvas, at + Offset(0, k * 2));
    for (final o in const [
      Offset(-1, 0),
      Offset(1, 0),
      Offset(0, -1),
      Offset(0, 1),
      Offset(-1, -1),
      Offset(1, -1),
      Offset(-1, 1),
      Offset(1, 1),
    ]) {
      dark.paint(canvas, at + o * k);
    }
    final h = dark.height;
    final face = Paint()
      ..shader = ui.Gradient.linear(
        Offset(0, at.dy),
        Offset(0, at.dy + h),
        [hi, hi, mid, mid, lo, lo],
        const [0, .34, .34, .66, .66, 1],
      );
    _layout(face, null).paint(canvas, at);
  }

  @override
  bool shouldRepaint(_TitlePainter old) =>
      old.text != text || old.size != size || old.mid != mid;
}

// ------------------------------------------------------------------ backdrop

/// The scene behind every screen, with drifting embers or snow.
class ApeironBackdrop extends StatefulWidget {
  const ApeironBackdrop({super.key});

  /// Widget tests turn the drifting particles off so that frames settle.
  static bool animated = true;

  @override
  State<ApeironBackdrop> createState() => _ApeironBackdropState();
}

class _ApeironBackdropState extends State<ApeironBackdrop>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final _time = ValueNotifier<double>(0);
  static final _clock = Stopwatch()..start();

  @override
  void initState() {
    super.initState();
    // One clock for every screen, so the scene does not jump on navigation.
    _ticker = createTicker(
      (_) => _time.value = _clock.elapsedMicroseconds / 1e6,
    );
    if (ApeironBackdrop.animated) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return Stack(
      fit: StackFit.expand,
      children: [
        RepaintBoundary(
          child: CustomPaint(painter: Pixelated(_BackdropPainter(s))),
        ),
        // The real dungeon, once its artwork is loaded.
        if (ApeironBackdrop.animated && DungeonScene.current != null)
          RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: DungeonScenePainter(
                DungeonScene.current!,
                _time,
                skin: s,
              ),
            ),
          )
        else if (ApeironBackdrop.animated)
          RepaintBoundary(
            child: FutureBuilder<DungeonScene>(
              future: DungeonScene.load(),
              builder: (context, snap) {
                final scene = snap.data;
                if (scene == null) return const SizedBox.expand();
                return TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 900),
                  builder: (context, fade, child) =>
                      Opacity(opacity: fade, child: child),
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: DungeonScenePainter(scene, _time, skin: s),
                  ),
                );
              },
            ),
          ),
        RepaintBoundary(
          child: CustomPaint(painter: _ParticlePainter(s, _time)),
        ),
      ],
    );
  }
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.skin);
  final UiSkin skin;

  @override
  void paint(Canvas canvas, Size size) =>
      UiPaint.backdrop(canvas, Offset.zero & size, skin);

  @override
  bool shouldRepaint(_BackdropPainter old) => old.skin.id != skin.id;
}

class _ParticlePainter extends CustomPainter {
  _ParticlePainter(this.skin, this.time) : super(repaint: time);
  final UiSkin skin;
  final ValueNotifier<double> time;

  @override
  void paint(Canvas canvas, Size size) {
    final t = time.value;
    final rnd = SeededRandom(42);
    final snow = skin.decor == SkinDecor.festive;
    final n = snow ? 70 : 26;
    final paint = Paint();
    for (var i = 0; i < n; i++) {
      final x0 = rnd.nextDouble() * size.width;
      final speed = (snow ? 18 : 10) + rnd.nextDouble() * 22;
      final phase = rnd.nextDouble() * 1000;
      final r = (snow ? 1.2 : .8) + rnd.nextDouble() * (snow ? 2.2 : 1.6);
      final span = size.height + 20;
      if (snow) {
        final y = (phase + t * speed) % span - 10;
        final x = x0 + math.sin(t * .8 + phase) * 14;
        paint.color = Colors.white.withValues(
          alpha: .55 + rnd.nextDouble() * .4,
        );
        _dot(canvas, x, y, r, paint);
      } else {
        // Embers float up and flicker.
        final y = size.height - ((phase + t * speed) % span) + 10;
        final x = x0 + math.sin(t * .6 + phase) * 20;
        final flicker = .35 + .35 * math.sin(t * 3 + phase);
        paint.color = skin.glow.withValues(alpha: flicker * .22);
        _dot(canvas, x, y, r * 2.6, paint);
        paint.color = skin.glow.withValues(alpha: flicker.clamp(0, 1));
        _dot(canvas, x, y, r, paint);
      }
    }
  }

  /// A square speck on the interface's pixel grid, like the dungeon's motes.
  static void _dot(Canvas c, double x, double y, double r, Paint p) {
    const px = kUiPixel;
    final side = (r * 2 / px).ceilToDouble().clamp(1, 8) * px;
    c.drawRect(
      Rect.fromLTWH(
        (x / px).floorToDouble() * px - side / 2,
        (y / px).floorToDouble() * px - side / 2,
        side,
        side,
      ),
      p,
    );
  }

  @override
  bool shouldRepaint(_ParticlePainter old) => old.skin.id != skin.id;
}

// -------------------------------------------------------------------- boards

/// A framed board: the main panel of every screen and dialog.
class Board extends StatelessWidget {
  const Board({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.thickness = 13,
    this.crest = false,
    this.decor = true,
    this.seed = 1,
  });

  final Widget child;
  final EdgeInsets padding;
  final double thickness;
  final bool crest;
  final bool decor;
  final int seed;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return CustomPaint(
      painter: Pixelated(_BoardPainter(s, thickness, seed)),
      foregroundPainter: Pixelated(_BoardDecorPainter(s, crest, decor, seed)),
      child: Padding(
        padding: padding + EdgeInsets.all(thickness),
        child: child,
      ),
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.skin, this.thickness, this.seed);
  final UiSkin skin;
  final double thickness;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final outer = RRect.fromRectAndRadius(r, const Radius.circular(10));
    UiPaint.surface(canvas, r.deflate(thickness - 2), skin, seed: seed);
    if (skin.decor == SkinDecor.laurel && size.height > 120) {
      final band = Rect.fromLTWH(
        r.left + thickness + 6,
        r.top + thickness + 3,
        r.width - 2 * thickness - 12,
        9,
      );
      UiPaint.meander(canvas, band, skin.trim.withValues(alpha: .75));
      UiPaint.meander(
        canvas,
        band.shift(Offset(0, r.height - 2 * thickness - 15)),
        skin.trim.withValues(alpha: .75),
      );
    }
    UiPaint.frame(canvas, outer, skin, thickness: thickness);
  }

  @override
  bool shouldRepaint(_BoardPainter old) =>
      old.skin.id != skin.id || old.thickness != thickness;
}

class _BoardDecorPainter extends CustomPainter {
  _BoardDecorPainter(this.skin, this.crest, this.decor, this.seed);
  final UiSkin skin;
  final bool crest;
  final bool decor;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    if (decor) UiPaint.decor(canvas, r, skin, seed: seed + 4);
    if (crest) UiPaint.crest(canvas, Offset(r.center.dx, r.top + 4), 56, skin);
  }

  @override
  bool shouldRepaint(_BoardDecorPainter old) =>
      old.skin.id != skin.id || old.crest != crest || old.decor != decor;
}

/// A sunken well for lists and details inside a board.
class InsetBox extends StatelessWidget {
  const InsetBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(10),
    this.glow,
  });
  final Widget child;
  final EdgeInsets padding;
  final Color? glow;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: Pixelated(_InsetPainter(context.skin, glow: glow)),
    child: Padding(padding: padding, child: child),
  );
}

class _InsetPainter extends CustomPainter {
  _InsetPainter(this.skin, {this.focused = false, this.glow, this.radius = 7});
  final UiSkin skin;
  final bool focused;
  final Color? glow;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) => UiPaint.inset(
    canvas,
    RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
    skin,
    focused: focused,
    glow: glow,
  );

  @override
  bool shouldRepaint(_InsetPainter old) =>
      old.skin.id != skin.id || old.focused != focused || old.glow != glow;
}

// ------------------------------------------------------------------- banner

/// Ribbon banner with the screen's title and a parchment subtitle.
class TitleBanner extends StatelessWidget {
  const TitleBanner({
    super.key,
    required this.title,
    this.subtitle,
    this.height = 74,
    this.width,
    this.upper = true,
  });
  final String title;
  final String? subtitle;
  final double height;
  final double? width;

  /// Capital letters (screen titles); dialogs keep the text as written.
  final bool upper;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final ribbon = height * (subtitle == null ? .92 : .74);
    final w = width ?? math.max(300.0, title.length * height * .34 + 120);
    return SizedBox(
      width: w,
      height: height,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: ribbon,
            child: CustomPaint(painter: Pixelated(_BannerPainter(s))),
          ),
          Positioned(
            left: w * .12,
            right: w * .12,
            top: 0,
            height: ribbon * .84,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: GoldTitle(title, size: ribbon * .44, upper: upper),
              ),
            ),
          ),
          if (subtitle != null)
            Positioned(
              bottom: 0,
              child: Plaque(subtitle!, height: height * .3),
            ),
        ],
      ),
    );
  }
}

class _BannerPainter extends CustomPainter {
  _BannerPainter(this.skin);
  final UiSkin skin;

  @override
  void paint(Canvas canvas, Size size) =>
      UiPaint.banner(canvas, Offset.zero & size, skin);

  @override
  bool shouldRepaint(_BannerPainter old) => old.skin.id != skin.id;
}

/// Parchment label with pointed ends.
class Plaque extends StatelessWidget {
  const Plaque(this.text, {super.key, this.height = 24, this.icon});
  final String text;
  final double height;
  final UiIcon? icon;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: Pixelated(_PlaquePainter(context.skin)),
    child: Padding(
      padding: EdgeInsets.symmetric(horizontal: height * .95),
      child: SizedBox(
        height: height,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              UiIconView(icon!, size: height * .7),
              const SizedBox(width: 5),
            ],
            Text(
              text,
              maxLines: 1,
              style: TextStyle(
                fontFamily: UiFont.pixel,
                fontSize: height * .55,
                fontWeight: FontWeight.w700,
                fontVariations: UiFont.pixelWeight(FontWeight.w700),
                color: const Color(0xFF4A2E14),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _PlaquePainter extends CustomPainter {
  _PlaquePainter(this.skin);
  final UiSkin skin;

  @override
  void paint(Canvas canvas, Size size) =>
      UiPaint.plaque(canvas, Offset.zero & size, skin);

  @override
  bool shouldRepaint(_PlaquePainter old) => old.skin.id != skin.id;
}

// ------------------------------------------------------------------- buttons

/// Wooden plank button. [primary] is the glossy amber call to action.
class PlankButton extends StatefulWidget {
  const PlankButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.iconTint,
    this.primary = false,
    this.selected = false,
    this.width,
    this.height = 44,
    this.fontSize,
    this.leading,
    this.trailing,
    this.tooltip,
    this.child,
  });

  final String label;

  /// Replaces the icon and label row.
  final Widget? child;
  final VoidCallback? onPressed;
  final UiIcon? icon;
  final Color? iconTint;
  final bool primary;
  final bool selected;
  final double? width;
  final double height;
  final double? fontSize;

  /// Widgets before / after the label, instead of or next to [icon].
  final Widget? leading;
  final Widget? trailing;
  final String? tooltip;

  @override
  State<PlankButton> createState() => _PlankButtonState();
}

class _PlankButtonState extends State<PlankButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final enabled = widget.onPressed != null;
    final fs = widget.fontSize ?? math.min(widget.height * .36, 17);
    final style = widget.primary
        ? UiText.onPrimary(size: fs)
        : UiText.body(s, size: fs, weight: FontWeight.w700).copyWith(
            color: widget.selected
                ? (s.isLight ? s.title : s.trimLight)
                : s.text,
          );
    Widget button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: enabled ? (_) => setState(() => _down = true) : null,
      onTapCancel: () => setState(() => _down = false),
      onTapUp: enabled ? (_) => setState(() => _down = false) : null,
      onTap: enabled ? () => _press(widget.onPressed!) : null,
      child: CustomPaint(
        painter: Pixelated(
          _ButtonPainter(
            s,
            primary: widget.primary,
            pressed: _down,
            selected: widget.selected,
            enabled: enabled,
            seed: widget.label.hashCode & 0xFFFF,
          ),
        ),
        child: SizedBox(
          width: widget.width,
          height: widget.height,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              math.min(widget.height * .3, 14),
              _down ? 2 : 0,
              math.min(widget.height * .3, 14),
              0,
            ),
            child:
                widget.child ??
                Row(
                  mainAxisSize: widget.width == null
                      ? MainAxisSize.min
                      : MainAxisSize.max,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (widget.selected && !widget.primary) ...[
                      UiIconView(UiIcon.check, size: widget.height * .42),
                      const SizedBox(width: 6),
                    ],
                    ?widget.leading,
                    if (widget.icon != null) ...[
                      UiIconView(
                        widget.icon!,
                        size: math.min(widget.height * .62, 40),
                        tint: widget.iconTint,
                      ),
                      const SizedBox(width: 8),
                    ],
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style,
                      ),
                    ),
                    ?widget.trailing,
                  ],
                ),
          ),
        ),
      ),
    );
    if (widget.tooltip != null) {
      button = Tooltip(message: widget.tooltip!, child: button);
    }
    return Semantics(button: true, enabled: enabled, child: button);
  }
}

class _ButtonPainter extends CustomPainter {
  _ButtonPainter(
    this.skin, {
    required this.primary,
    required this.pressed,
    required this.selected,
    required this.enabled,
    required this.seed,
  });
  final UiSkin skin;
  final bool primary, pressed, selected, enabled;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) => UiPaint.button(
    canvas,
    RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height * .2),
    ),
    skin,
    primary: primary,
    pressed: pressed,
    selected: selected,
    enabled: enabled,
    seed: seed,
  );

  @override
  bool shouldRepaint(_ButtonPainter old) =>
      old.skin.id != skin.id ||
      old.pressed != pressed ||
      old.selected != selected ||
      old.enabled != enabled ||
      old.primary != primary;
}

/// Round wooden button with an icon: back, close, logout, bag.
class RoundButton extends StatefulWidget {
  const RoundButton({
    super.key,
    required this.icon,
    required this.onPressed,
    this.tooltip,
    this.size = 44,
    this.glow = false,
  });
  final UiIcon icon;
  final VoidCallback? onPressed;
  final String? tooltip;
  final double size;
  final bool glow;

  @override
  State<RoundButton> createState() => _RoundButtonState();
}

class _RoundButtonState extends State<RoundButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final button = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) => setState(() => _down = false),
      onTap: widget.onPressed == null ? null : () => _press(widget.onPressed!),
      child: CustomPaint(
        painter: Pixelated(_RoundPainter(s, _down, widget.glow)),
        child: SizedBox.square(
          dimension: widget.size,
          child: Center(child: UiIconView(widget.icon, size: widget.size * .5)),
        ),
      ),
    );
    return widget.tooltip == null
        ? button
        : Tooltip(message: widget.tooltip!, child: button);
  }
}

class _RoundPainter extends CustomPainter {
  _RoundPainter(this.skin, this.pressed, this.glow);
  final UiSkin skin;
  final bool pressed, glow;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    if (glow) {
      canvas.drawCircle(
        c,
        size.width * .62,
        Paint()
          ..color = skin.trim.withValues(alpha: .7)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
    UiPaint.roundButton(canvas, c, size.width / 2 - 1, skin, pressed: pressed);
  }

  @override
  bool shouldRepaint(_RoundPainter old) =>
      old.skin.id != skin.id || old.pressed != pressed || old.glow != glow;
}

/// A row of tab planks; the selected one glows and shows a check.
class PlankTabs<T> extends StatelessWidget {
  const PlankTabs({
    super.key,
    required this.values,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.icons,
    this.height = 38,
  });
  final List<T> values;
  final List<String> labels;
  final List<UiIcon>? icons;
  final T selected;
  final ValueChanged<T> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 6,
    alignment: WrapAlignment.center,
    children: [
      for (var i = 0; i < values.length; i++)
        PlankButton(
          label: labels[i],
          icon: values[i] == selected ? null : icons?[i],
          selected: values[i] == selected,
          height: height,
          onPressed: () => onChanged(values[i]),
        ),
    ],
  );
}

// -------------------------------------------------------------------- fields

/// Sunken text field with a leading icon.
class InsetField extends StatefulWidget {
  const InsetField({
    super.key,
    required this.controller,
    required this.hint,
    this.icon,
    this.obscure = false,
    this.keyboardType,
    this.capitalization = TextCapitalization.none,
    this.onSubmitted,
    this.height = 44,
    this.label,
  });
  final TextEditingController controller;
  final String hint;
  final UiIcon? icon;
  final bool obscure;
  final TextInputType? keyboardType;
  final TextCapitalization capitalization;
  final ValueChanged<String>? onSubmitted;
  final double height;

  /// Accessibility label; the hint is shown in the field.
  final String? label;

  @override
  State<InsetField> createState() => _InsetFieldState();
}

class _InsetFieldState extends State<InsetField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final fieldText = UiText.body(
      s,
      size: widget.height * .36,
    ).copyWith(color: s.isLight ? s.text : const Color(0xFFF6E8C8));
    return CustomPaint(
      painter: Pixelated(_InsetPainter(s, focused: _focus.hasFocus)),
      child: SizedBox(
        height: widget.height,
        child: Row(
          children: [
            SizedBox(width: widget.height * .28),
            if (widget.icon != null) ...[
              UiIconView(widget.icon!, size: widget.height * .54),
              SizedBox(width: widget.height * .22),
            ],
            Expanded(
              child: TextField(
                controller: widget.controller,
                focusNode: _focus,
                obscureText: widget.obscure,
                keyboardType: widget.keyboardType,
                textCapitalization: widget.capitalization,
                onSubmitted: widget.onSubmitted,
                cursorColor: s.trim,
                style: fieldText,
                decoration: InputDecoration(
                  isCollapsed: true,
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  hintText: widget.hint,
                  labelText: null,
                  semanticCounterText: widget.label,
                  hintStyle: fieldText.copyWith(
                    color: (s.isLight ? s.textDim : const Color(0xFFB59A70))
                        .withValues(alpha: .85),
                    shadows: const [],
                  ),
                ),
              ),
            ),
            SizedBox(width: widget.height * .28),
          ],
        ),
      ),
    );
  }
}

/// Sunken dropdown in the same look as [InsetField].
class InsetDropdown<T> extends StatelessWidget {
  const InsetDropdown({
    super.key,
    required this.value,
    required this.items,
    required this.label,
    required this.onChanged,
    this.height = 42,
  });
  final T value;
  final List<T> items;
  final String Function(T) label;
  final ValueChanged<T> onChanged;
  final double height;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return CustomPaint(
      painter: Pixelated(_InsetPainter(s)),
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              dropdownColor: s.frameDark,
              iconEnabledColor: s.trim,
              style: UiText.body(s, size: height * .36),
              borderRadius: BorderRadius.circular(8),
              items: [
                for (final i in items)
                  DropdownMenuItem(value: i, child: Text(label(i))),
              ],
              onChanged: (v) => v == null ? null : onChanged(v),
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------- items & info

/// Square sunken slot for an item picture, glowing in its rarity colour.
class ItemSlot extends StatelessWidget {
  const ItemSlot({
    super.key,
    this.child,
    this.size = 56,
    this.rarity,
    this.count,
    this.selected = false,
    this.onTap,
  });
  final Widget? child;
  final double size;
  final Rarity? rarity;
  final int? count;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final glow = rarity == null || rarity == Rarity.common
        ? null
        : rarity!.color;
    return GestureDetector(
      onTap: onTap == null ? null : () => _press(onTap!),
      child: CustomPaint(
        painter: Pixelated(
          _InsetPainter(s, glow: glow, focused: selected, radius: 6),
        ),
        foregroundPainter: rarity == null
            ? null
            : _RarityEdgePainter(rarity!.color),
        child: SizedBox.square(
          dimension: size,
          child: Stack(
            children: [
              Positioned.fill(
                child: Padding(
                  padding: EdgeInsets.all(size * .14),
                  child: Center(child: child),
                ),
              ),
              if (count != null)
                Positioned(
                  right: size * .08,
                  bottom: size * .02,
                  child: Text(
                    '$count',
                    style: UiText.body(
                      s,
                      size: size * .26,
                      weight: FontWeight.w900,
                    ).copyWith(color: Colors.white),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RarityEdgePainter extends CustomPainter {
  _RarityEdgePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(3.5),
      const Radius.circular(5),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = color.withValues(alpha: .9),
    );
    // Little corner brackets.
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..color = color;
    const k = 7.0;
    final o = r.outerRect;
    for (final (c, dx, dy) in [
      (o.topLeft, 1.0, 1.0),
      (o.topRight, -1.0, 1.0),
      (o.bottomLeft, 1.0, -1.0),
      (o.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawPath(
        Path()
          ..moveTo(c.dx + dx * k, c.dy)
          ..lineTo(c.dx, c.dy)
          ..lineTo(c.dx, c.dy + dy * k),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_RarityEdgePainter old) => old.color != color;
}

/// Small coloured tag: rarity, "Equipped", "Owned".
class Tag extends StatelessWidget {
  const Tag(this.text, this.color, {super.key, this.size = 10});
  final String text;
  final Color color;
  final double size;

  factory Tag.rarity(Rarity r) => Tag(r.label.toUpperCase(), r.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: EdgeInsets.symmetric(horizontal: size * .6, vertical: size * .18),
    decoration: BoxDecoration(
      color: Color.lerp(color, Colors.black, .72),
      border: Border.all(color: color, width: 2),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontFamily: UiFont.pixel,
        fontSize: size * 1.08,
        letterSpacing: .6,
        fontWeight: FontWeight.w700,
        fontVariations: UiFont.pixelWeight(FontWeight.w700),
        color: Color.lerp(color, Colors.white, .45),
      ),
    ),
  );
}

/// Icon and amount of a currency, in a small sunken pill.
class CurrencyChip extends StatelessWidget {
  const CurrencyChip({
    super.key,
    required this.amount,
    this.icon = UiIcon.aperon,
    this.label,
    this.height = 34,
  });
  final int amount;
  final UiIcon icon;
  final String? label;
  final double height;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return CustomPaint(
      painter: Pixelated(_InsetPainter(s, radius: height / 2)),
      child: Padding(
        padding: EdgeInsets.fromLTRB(height * .18, 0, height * .4, 0),
        child: SizedBox(
          height: height,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              UiIconView(icon, size: height * .78),
              const SizedBox(width: 5),
              Text(
                '${formatAmount(amount)}${label == null ? '' : ' $label'}',
                style: UiText.gold(
                  s,
                  size: height * .44,
                ).copyWith(color: s.isLight ? const Color(0xFFFFF0C8) : null),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 1234567 -> "1,234,567".
String formatAmount(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// A labelled value with an icon: "HP 120".
class StatChip extends StatelessWidget {
  const StatChip(
    this.icon,
    this.label,
    this.value, {
    super.key,
    this.size = 13,
  });
  final UiIcon icon;
  final String label;
  final String value;
  final double size;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        UiIconView(icon, size: size * 1.35),
        const SizedBox(width: 4),
        Text('$label ', style: UiText.dim(s, size: size)),
        Text(
          value,
          style: UiText.body(s, size: size, weight: FontWeight.w800),
        ),
      ],
    );
  }
}

/// The hero picture in an ornate frame with a warm light behind it.
class PortraitFrame extends StatelessWidget {
  const PortraitFrame({
    super.key,
    required this.child,
    this.width = 120,
    this.height = 140,
    this.selected = false,
  });
  final Widget child;
  final double width, height;
  final bool selected;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: Pixelated(_PortraitPainter(context.skin, selected)),
    child: SizedBox(
      width: width,
      height: height,
      child: Padding(
        padding: EdgeInsets.all(width * .12),
        child: Center(child: child),
      ),
    ),
  );
}

class _PortraitPainter extends CustomPainter {
  _PortraitPainter(this.skin, this.selected);
  final UiSkin skin;
  final bool selected;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final t = math.max(6.0, size.shortestSide * .07);
    if (selected) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(r.inflate(2), const Radius.circular(8)),
        Paint()
          ..color = skin.trim.withValues(alpha: .8)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
      );
    }
    final inner = r.deflate(t);
    canvas.drawRect(
      inner,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Color.lerp(skin.boardLight, skin.glow, .25)!,
            skin.boardDark,
            Color.lerp(skin.boardDark, Colors.black, .5)!,
          ],
          stops: const [0, .7, 1],
        ).createShader(inner),
    );
    // A stone floor for the hero to stand on.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(inner.center.dx, inner.bottom - inner.height * .12),
        width: inner.width * .6,
        height: inner.height * .08,
      ),
      Paint()..color = Colors.black.withValues(alpha: .45),
    );
    UiPaint.frame(
      canvas,
      RRect.fromRectAndRadius(r, const Radius.circular(6)),
      skin.copyWithFrameAsTrim,
      thickness: t,
      gems: size.height > 100,
      fittings: size.height > 70,
    );
  }

  @override
  bool shouldRepaint(_PortraitPainter old) =>
      old.skin.id != skin.id || old.selected != selected;
}

extension on UiSkin {
  /// Portrait frames are all metal.
  UiSkin get copyWithFrameAsTrim => UiSkin(
    id: '$id-metal',
    name: name,
    blurb: blurb,
    price: price,
    material: material,
    decor: decor,
    board: board,
    boardLight: boardLight,
    boardDark: boardDark,
    frame: trim,
    frameLight: trimLight,
    frameDark: trimDark,
    trim: trimDark,
    trimLight: trim,
    trimDark: frameDark,
    text: text,
    textDim: textDim,
    title: title,
    inset: inset,
    backdropTop: backdropTop,
    backdropBottom: backdropBottom,
    glow: glow,
    leaf: leaf,
  );
}

/// Board-coloured progress spinner.
class ApeironLoader extends StatelessWidget {
  const ApeironLoader({super.key, this.size = 36});
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: CircularProgressIndicator(
      strokeWidth: 3.5,
      color: context.skin.trim,
      backgroundColor: context.skin.frameDark,
    ),
  );
}

// ------------------------------------------------------------------ pages

/// A full screen: backdrop, title banner, framed board, round back button
/// and optional [actions] (currency chips, close buttons) top right.
class ApeironPage extends StatelessWidget {
  const ApeironPage({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.actions = const [],
    this.onBack,
    this.showBack = true,
    this.boardPadding = const EdgeInsets.fromLTRB(16, 30, 16, 12),
    this.bannerHeight = 72,
    this.footer,
  });

  final String title;
  final String? subtitle;
  final Widget child;
  final List<Widget> actions;
  final VoidCallback? onBack;
  final bool showBack;
  final EdgeInsets boardPadding;
  final double bannerHeight;

  /// Under the board (shop tabs and the like).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final overlap = bannerHeight * .55;
    return Scaffold(
      backgroundColor: Colors.black,
      resizeToAvoidBottomInset: false,
      body: Stack(
        children: [
          const Positioned.fill(child: ApeironBackdrop()),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(54, 4, 54, 6),
              child: Column(
                children: [
                  Expanded(
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          top: overlap,
                          child: Board(
                            padding: boardPadding.copyWith(
                              top:
                                  boardPadding.top +
                                  bannerHeight -
                                  overlap -
                                  12,
                            ),
                            seed: title.length,
                            child: child,
                          ),
                        ),
                        Align(
                          alignment: Alignment.topCenter,
                          child: TitleBanner(
                            title: title,
                            subtitle: subtitle,
                            height: bannerHeight,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (footer != null) ...[const SizedBox(height: 6), footer!],
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (showBack)
                    RoundButton(
                      icon: UiIcon.back,
                      tooltip: 'Back',
                      onPressed:
                          onBack ?? () => Navigator.of(context).maybePop(),
                    ),
                  const Spacer(),
                  ...actions,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------------------- dialogs

/// A board with a small banner, for dialogs.
class ApeironDialog extends StatelessWidget {
  const ApeironDialog({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.maxWidth = 460,
    this.trailing,
    this.onClose,
  });
  final String title;
  final Widget child;
  final List<Widget> actions;
  final double maxWidth;

  /// Shown top right inside the board (a currency chip).
  final Widget? trailing;

  /// Shows a round close button.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    const banner = 50.0;
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 36, vertical: 10),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: banner * .5),
              child: Board(
                thickness: 11,
                padding: const EdgeInsets.fromLTRB(14, banner * .5 + 4, 14, 12),
                seed: title.length + 3,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (trailing != null)
                      Align(alignment: Alignment.centerRight, child: trailing),
                    Flexible(child: child),
                    if (actions.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 10,
                        runSpacing: 8,
                        children: actions,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            // heightFactor keeps the Align as tall as the banner; without it
            // the Stack fills the screen and the board sticks to the top.
            Align(
              alignment: Alignment.topCenter,
              heightFactor: 1,
              child: TitleBanner(
                title: title,
                upper: false,
                height: banner,
                width: math.min(maxWidth * .8, title.length * 16.0 + 120),
              ),
            ),
            if (onClose != null)
              Positioned(
                right: -6,
                top: banner * .5 - 10,
                child: RoundButton(
                  icon: UiIcon.close,
                  size: 36,
                  tooltip: 'Close',
                  onPressed: onClose,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Asks a yes/no question on a board. Returns true for [confirm].
Future<bool> askApeiron(
  BuildContext context, {
  required String title,
  required String message,
  String confirm = 'OK',
  String cancel = 'Cancel',
  bool danger = false,
  bool dismissible = true,
}) async {
  final yes = await showDialog<bool>(
    context: context,
    barrierDismissible: dismissible,
    barrierColor: Colors.black.withValues(alpha: .6),
    builder: (ctx) {
      final s = ctx.skin;
      return ApeironDialog(
        title: title,
        actions: [
          PlankButton(
            label: cancel,
            height: 40,
            onPressed: () => Navigator.of(ctx).pop(false),
          ),
          PlankButton(
            label: confirm,
            height: 40,
            primary: !danger,
            icon: danger ? UiIcon.skull : null,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
        child: SingleChildScrollView(
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: UiText.body(s, size: 14),
          ),
        ),
      );
    },
  );
  return yes ?? false;
}

/// A message on a board with one button.
Future<void> tellApeiron(
  BuildContext context, {
  required String title,
  required String message,
  String button = 'OK',
  UiIcon? icon,
  bool dismissible = true,
}) => showDialog<void>(
  context: context,
  barrierDismissible: dismissible,
  barrierColor: Colors.black.withValues(alpha: .6),
  builder: (ctx) => ApeironDialog(
    title: title,
    actions: [
      PlankButton(
        label: button,
        primary: true,
        height: 40,
        onPressed: () => Navigator.of(ctx).pop(),
      ),
    ],
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          UiIconView(icon, size: 48),
          const SizedBox(height: 8),
        ],
        Flexible(
          child: SingleChildScrollView(
            child: Text(
              message,
              textAlign: TextAlign.center,
              style: UiText.body(ctx.skin, size: 14),
            ),
          ),
        ),
      ],
    ),
  ),
);

/// Short note at the bottom of the screen, on a plank.
void toastApeiron(BuildContext context, String message, {UiIcon? icon}) {
  final s = context.skin;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        padding: EdgeInsets.zero,
        content: Center(
          child: CustomPaint(
            painter: Pixelated(
              _ButtonPainter(
                s,
                primary: false,
                pressed: false,
                selected: true,
                enabled: true,
                seed: 3,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 11),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    UiIconView(icon, size: 22),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(message, style: UiText.body(s, size: 14)),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
}

// ------------------------------------------------------------------ toggle

/// On/off switch: a sunken slot with a round metal knob that slides over and
/// lights its gem when on.
class PixelToggle extends StatelessWidget {
  const PixelToggle({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: () => _press(() => onChanged(!value)),
    child: Padding(
      padding: const EdgeInsets.all(6),
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value ? 1 : 0),
        duration: const Duration(milliseconds: 140),
        builder: (context, t, _) => CustomPaint(
          size: const Size(60, 30),
          painter: Pixelated(_TogglePainter(context.skin, t)),
        ),
      ),
    ),
  );
}

class _TogglePainter extends CustomPainter {
  _TogglePainter(this.skin, this.t);
  final UiSkin skin;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.height / 2;
    final on = Color.lerp(null, const Color(0xFFE08A2C), t);
    UiPaint.inset(
      canvas,
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(r)),
      skin,
      glow: on,
    );
    final knob = Offset(r + (size.width - r * 2) * t, r);
    UiPaint.roundButton(canvas, knob, r - 1, skin);
    UiPaint.gem(
      canvas,
      knob,
      r * .42,
      Color.lerp(const Color(0xFF3A3438), skin.glow, t)!,
    );
  }

  @override
  bool shouldRepaint(_TogglePainter old) => old.t != t || old.skin != skin;
}

/// A stepped slider on the pixel grid: a framed well of notches that light
/// up to the knob. Snaps to [divisions] steps (20 when not given).
class PixelSlider extends StatefulWidget {
  const PixelSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.min = 0,
    this.max = 1,
    this.divisions,
  });
  final double value, min, max;
  final int? divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  @override
  State<PixelSlider> createState() => _PixelSliderState();
}

class _PixelSliderState extends State<PixelSlider> {
  static const _height = 30.0;
  int get _steps => widget.divisions ?? 20;
  double _last = double.nan;

  double _fraction(double v) => widget.max == widget.min
      ? 0
      : ((v - widget.min) / (widget.max - widget.min)).clamp(0, 1);

  void _drag(double dx, double width) {
    const r = _height / 2;
    final f = ((dx - r) / math.max(1, width - 2 * r)).clamp(0.0, 1.0);
    final snapped = (f * _steps).round() / _steps;
    final v = widget.min + snapped * (widget.max - widget.min);
    if (v == _last) return;
    _last = v;
    widget.onChanged(v);
  }

  void _end() {
    if (!_last.isNaN) widget.onChangeEnd?.call(_last);
    Sfx.play('click', volume: .35);
    _last = double.nan;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth.isFinite ? box.maxWidth : 200.0;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => _drag(d.localPosition.dx, w),
        onTapUp: (_) => _end(),
        onHorizontalDragStart: (d) => _drag(d.localPosition.dx, w),
        onHorizontalDragUpdate: (d) => _drag(d.localPosition.dx, w),
        onHorizontalDragEnd: (_) => _end(),
        child: CustomPaint(
          size: Size(w, _height),
          painter: Pixelated(
            _SliderPainter(context.skin, _fraction(widget.value), _steps),
          ),
        ),
      );
    },
  );
}

class _SliderPainter extends CustomPainter {
  _SliderPainter(this.skin, this.t, this.steps);
  final UiSkin skin;
  final double t;
  final int steps;

  static const _lit = Color(0xFFE08A2C);

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.height / 2;
    final track = Rect.fromLTRB(r * .4, r - 8, size.width - r * .4, r + 8);
    UiPaint.inset(
      canvas,
      RRect.fromRectAndRadius(track, const Radius.circular(3)),
      skin,
    );
    // Notches: never thinner than three interface pixels.
    final well = track.deflate(6);
    final shown = math.max(
      1,
      math.min(steps, (well.width / (kUiPixel * 3)).floor()),
    );
    final step = well.width / shown;
    final lit = (t * shown).round();
    final paint = Paint();
    for (var i = 0; i < shown; i++) {
      paint.color = i < lit
          ? Color.lerp(_lit, const Color(0xFFFFD27A), i / shown)!
          : const Color(0x33000000);
      canvas.drawRect(
        Rect.fromLTWH(
          well.left + i * step + kUiPixel / 2,
          well.top,
          math.max(kUiPixel, step - kUiPixel),
          well.height,
        ),
        paint,
      );
    }
    final knob = Offset(r + (size.width - 2 * r) * t, r);
    UiPaint.roundButton(canvas, knob, r - 2, skin);
    UiPaint.gem(canvas, knob, r * .4, Color.lerp(skin.glow, _lit, .3)!);
  }

  @override
  bool shouldRepaint(_SliderPainter old) =>
      old.t != t || old.skin != skin || old.steps != steps;
}
