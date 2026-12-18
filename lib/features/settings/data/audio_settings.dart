import 'package:shared_preferences/shared_preferences.dart';

import '../../../game/art/sfx.dart';

/// Music and sound-effect volumes, kept on the device.
abstract final class AudioSettings {
  static const _musicKey = 'audio.music';
  static const _effectsKey = 'audio.effects';

  /// Loads the saved volumes into the players (call once at start-up).
  static Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    Music.volume = prefs.getDouble(_musicKey) ?? .7;
    Sfx.volume = prefs.getDouble(_effectsKey) ?? 1;
  }

  static Future<void> save({double? music, double? effects}) async {
    if (music != null) Music.volume = music;
    if (effects != null) Sfx.volume = effects;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_musicKey, Music.volume);
    await prefs.setDouble(_effectsKey, Sfx.volume);
  }
}
