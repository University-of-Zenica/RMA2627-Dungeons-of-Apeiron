import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../game/art/sfx.dart';
import '../../../ui/widgets.dart';
import '../data/audio_settings.dart';
import '../data/ui_settings.dart';
import 'layout_editor.dart';

/// Sound, interface and controls; opened from the main menu and in the
/// dungeon.
Future<void> showSettings(BuildContext context, {bool inRun = false}) =>
    showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .6),
      builder: (ctx) => ApeironDialog(
        title: 'Settings',
        maxWidth: 500,
        onClose: () => Navigator.of(ctx).pop(),
        child: _Settings(inRun: inRun),
      ),
    );

enum _Tab { sound, interface, controls }

class _Settings extends ConsumerStatefulWidget {
  const _Settings({required this.inRun});
  final bool inRun;

  @override
  ConsumerState<_Settings> createState() => _SettingsState();
}

class _SettingsState extends ConsumerState<_Settings> {
  var _tab = _Tab.sound;
  double _music = Music.volume;
  double _effects = Sfx.volume;

  @override
  Widget build(BuildContext context) {
    final ui = ref.watch(uiSettingsProvider);
    final ctl = ref.read(uiSettingsProvider.notifier);
    final hud = ui.hud;
    final rows = switch (_tab) {
      _Tab.sound => [
        _SliderRow(
          icon: UiIcon.lute,
          label: 'Music',
          value: _music,
          onChanged: (v) {
            setState(() => _music = v);
            AudioSettings.save(music: v).ignore();
          },
        ),
        _SliderRow(
          icon: UiIcon.horn,
          label: 'Sound effects',
          value: _effects,
          onChanged: (v) {
            setState(() => _effects = v);
            AudioSettings.save(effects: v).ignore();
          },
          // Let the player hear the new loudness.
          onChangeEnd: (_) => Sfx.play('coin', volume: .7),
        ),
      ],
      _Tab.interface => [
        _SliderRow(
          icon: UiIcon.scroll,
          label: 'Menu size',
          value: ui.guiScale,
          min: UiSettings.minScale,
          max: UiSettings.maxScale,
          divisions: 8,
          // Applied when the finger lets go, so the slider does not run
          // away from under it.
          live: false,
          onChanged: ctl.guiScale,
        ),
      ],
      _Tab.controls => [
        _SliderRow(
          icon: UiIcon.sword,
          label: 'Button size',
          value: hud.buttonScale,
          min: .8,
          max: 1.4,
          divisions: 6,
          onChanged: (v) => ctl.hud(hud.copyWith(buttonScale: v)),
        ),
        _ToggleRow(
          icon: UiIcon.person,
          label: 'Left-handed',
          hint: 'Buttons left, stick right',
          value: hud.leftHanded,
          onChanged: (v) => ctl.hud(hud.copyWith(leftHanded: v)),
        ),
        _ToggleRow(
          icon: UiIcon.bolt,
          label: 'Screen shake',
          value: hud.shake,
          onChanged: (v) => ctl.hud(hud.copyWith(shake: v)),
        ),
        _ToggleRow(
          icon: UiIcon.heart,
          label: 'Vibration',
          hint: 'When your hero is hit',
          value: hud.vibration,
          onChanged: (v) => ctl.hud(hud.copyWith(vibration: v)),
        ),
        PlankButton(
          label: 'Arrange buttons',
          icon: UiIcon.gear,
          onPressed: () => showLayoutEditor(context),
        ),
        if (widget.inRun)
          Text(
            'Control changes apply from your next run.',
            textAlign: TextAlign.center,
            style: UiText.dim(context.skin),
          ),
      ],
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PlankTabs<_Tab>(
          values: _Tab.values,
          labels: const ['Sound', 'Interface', 'Controls'],
          icons: const [UiIcon.lute, UiIcon.scroll, UiIcon.swords],
          selected: _tab,
          height: 36,
          onChanged: (t) => setState(() => _tab = t),
        ),
        const SizedBox(height: 10),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final r in rows) ...[r, const SizedBox(height: 8)],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _SliderRow extends StatefulWidget {
  const _SliderRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.live = true,
  });
  final UiIcon icon;
  final String label;
  final double value;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;
  final double min, max;
  final int? divisions;

  /// Report every move, or only the final value.
  final bool live;

  @override
  State<_SliderRow> createState() => _SliderRowState();
}

class _SliderRowState extends State<_SliderRow> {
  double? _dragging;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final value = _dragging ?? widget.value;
    return InsetBox(
      padding: const EdgeInsets.fromLTRB(12, 6, 14, 6),
      child: Row(
        children: [
          UiIconView(widget.icon, size: 34),
          const SizedBox(width: 10),
          SizedBox(
            width: 116,
            child: Text(
              widget.label,
              style: UiText.body(s, size: 14, weight: FontWeight.w700),
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 8,
                activeTrackColor: s.trim,
                inactiveTrackColor: Colors.black.withValues(alpha: .55),
                thumbColor: s.trimLight,
                overlayColor: s.trim.withValues(alpha: .18),
                showValueIndicator: ShowValueIndicator.never,
                tickMarkShape: SliderTickMarkShape.noTickMark,
                thumbShape: const RoundSliderThumbShape(
                  enabledThumbRadius: 11,
                  elevation: 4,
                ),
              ),
              child: Slider(
                value: value.clamp(widget.min, widget.max),
                min: widget.min,
                max: widget.max,
                divisions: widget.divisions,
                onChanged: (v) {
                  if (widget.live) {
                    widget.onChanged(v);
                  } else {
                    setState(() => _dragging = v);
                  }
                },
                onChangeEnd: (v) {
                  if (!widget.live) {
                    setState(() => _dragging = null);
                    widget.onChanged(v);
                  }
                  widget.onChangeEnd?.call(v);
                },
              ),
            ),
          ),
          SizedBox(
            width: 48,
            child: Text(
              '${(value * 100).round()}%',
              textAlign: TextAlign.right,
              style: UiText.gold(s, size: 14),
            ),
          ),
        ],
      ),
    );
  }
}

class _ToggleRow extends StatelessWidget {
  const _ToggleRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
  });
  final UiIcon icon;
  final String label;
  final String? hint;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return InsetBox(
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 4),
      child: Row(
        children: [
          UiIconView(icon, size: 30),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: UiText.body(s, size: 14, weight: FontWeight.w700),
                ),
                if (hint != null) Text(hint!, style: UiText.dim(s)),
              ],
            ),
          ),
          PixelToggle(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
