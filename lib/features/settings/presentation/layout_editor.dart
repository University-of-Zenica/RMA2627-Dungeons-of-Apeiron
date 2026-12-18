import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../game/components/hud_art.dart';
import '../../../game/components/hud_layout.dart';
import '../../../ui/gui_scale.dart';
import '../../../ui/widgets.dart';
import '../data/ui_settings.dart';

/// Full-screen editor: drag the action buttons where the thumb wants them.
Future<void> showLayoutEditor(BuildContext context) =>
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: true,
        pageBuilder: (_, _, _) => const _LayoutEditor(),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );

class _LayoutEditor extends ConsumerStatefulWidget {
  const _LayoutEditor();

  @override
  ConsumerState<_LayoutEditor> createState() => _LayoutEditorState();
}

class _LayoutEditorState extends ConsumerState<_LayoutEditor> {
  late HudLayout _hud = ref.read(uiSettingsProvider).hud;

  static const _colors = {
    HudControl.attack: Color(0xFF8E2F2F),
    HudControl.ability: Color(0xFF3A5A8E),
    HudControl.dodge: Color(0xFF3F6B4A),
  };
  static const _icons = {
    HudControl.attack: UiIcon.sword,
    HudControl.ability: UiIcon.fire,
    HudControl.dodge: UiIcon.boot,
  };

  void _save() {
    ref.read(uiSettingsProvider.notifier).hud(_hud);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final scale = ref.watch(uiSettingsProvider.select((u) => u.guiScale));
    // Measured in the dungeon's own pixels, like the real buttons.
    return GuiUnscaled(
      scale: scale,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: LayoutBuilder(
          builder: (context, box) {
            final size = box.biggest;
            final left = _hud.leftHanded;
            Offset toScreen(Offset fromCorner) => Offset(
              left ? fromCorner.dx : size.width - fromCorner.dx,
              size.height - fromCorner.dy,
            );
            Offset fromScreen(Offset p) =>
                Offset(left ? p.dx : size.width - p.dx, size.height - p.dy);
            return Stack(
              children: [
                const Positioned.fill(child: ApeironBackdrop()),
                // Where the stick waits, for reference.
                Positioned(
                  left: left ? null : 44,
                  right: left ? 44 : null,
                  bottom: 30,
                  child: Opacity(
                    opacity: .45,
                    child: Container(
                      width: 116,
                      height: 116,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withValues(alpha: .4),
                        border: Border.all(color: s.trim, width: 4),
                      ),
                      alignment: Alignment.center,
                      child: Text('Stick', style: UiText.gold(s, size: 14)),
                    ),
                  ),
                ),
                for (final c in HudControl.values)
                  _Draggable(
                    centre: toScreen(_hud.centreOf(c)),
                    radius: _hud.radiusOf(c),
                    color: _colors[c]!,
                    icon: _icons[c]!,
                    label: c.label,
                    onMoved: (p) {
                      final r = _hud.radiusOf(c);
                      final clamped = Offset(
                        p.dx.clamp(r, size.width - r),
                        p.dy.clamp(r + 60, size.height - r),
                      );
                      setState(
                        () => _hud = _hud.copyWith(
                          positions: {
                            ..._hud.positions,
                            c: fromScreen(clamped),
                          },
                        ),
                      );
                    },
                  ),
                SafeArea(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Wrap(
                        spacing: 10,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          const Plaque('Drag the buttons', height: 32),
                          PlankButton(
                            label: 'Reset',
                            icon: UiIcon.back,
                            height: 40,
                            onPressed: () => setState(
                              () => _hud = _hud.copyWith(positions: const {}),
                            ),
                          ),
                          PlankButton(
                            label: 'Cancel',
                            icon: UiIcon.close,
                            height: 40,
                            onPressed: () => Navigator.of(context).pop(),
                          ),
                          PlankButton(
                            label: 'Save',
                            icon: UiIcon.check,
                            primary: true,
                            height: 40,
                            onPressed: _save,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Draggable extends StatelessWidget {
  const _Draggable({
    required this.centre,
    required this.radius,
    required this.color,
    required this.icon,
    required this.label,
    required this.onMoved,
  });
  final Offset centre;
  final double radius;
  final Color color;
  final UiIcon icon;
  final String label;
  final ValueChanged<Offset> onMoved;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return Positioned(
      left: centre.dx - radius,
      top: centre.dy - radius,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (d) => onMoved(centre + d.delta),
        child: SizedBox.square(
          dimension: radius * 2,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size.square(radius * 2),
                painter: _OrbPainter(s, color),
              ),
              UiIconView(icon, size: radius * .95),
              Positioned(
                bottom: -18,
                child: Text(label, style: UiText.gold(s, size: 12)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.skin, this.color);
  final UiSkin skin;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) =>
      HudArt.drawOrb(canvas, size, skin, color);

  @override
  bool shouldRepaint(_OrbPainter old) => old.skin != skin || old.color != color;
}
