import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../game/components/hud_layout.dart';

/// Interface size and the in-game controls, kept on the device.
class UiSettings {
  const UiSettings({this.guiScale = 1, this.hud = const HudLayout()});

  /// Size of every menu and dialog, 0.85-1.25.
  final double guiScale;
  final HudLayout hud;

  static const minScale = .85, maxScale = 1.25;

  UiSettings copyWith({double? guiScale, HudLayout? hud}) =>
      UiSettings(guiScale: guiScale ?? this.guiScale, hud: hud ?? this.hud);

  Map<String, Object> toMap() => {'guiScale': guiScale, ...hud.toMap()};

  static UiSettings fromMap(Map<String, Object?> m) {
    final scale = m['guiScale'];
    return UiSettings(
      guiScale: scale is num ? scale.toDouble().clamp(minScale, maxScale) : 1,
      hud: HudLayout.fromMap(m),
    );
  }

  static const _key = 'ui.settings';

  /// Read once at start-up, before the first frame.
  static UiSettings initial = const UiSettings();

  static Future<void> load() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return;
    try {
      initial = fromMap(jsonDecode(raw) as Map<String, Object?>);
    } catch (_) {}
  }
}

class UiSettingsController extends Notifier<UiSettings> {
  @override
  UiSettings build() => UiSettings.initial;

  void set(UiSettings value) {
    state = value;
    SharedPreferences.getInstance()
        .then((p) => p.setString(UiSettings._key, jsonEncode(value.toMap())))
        .ignore();
  }

  void guiScale(double v) => set(state.copyWith(guiScale: v));
  void hud(HudLayout v) => set(state.copyWith(hud: v));
}

final uiSettingsProvider = NotifierProvider<UiSettingsController, UiSettings>(
  UiSettingsController.new,
);
