import 'package:flame_audio/flame_audio.dart';

/// Sound effects (synthesised by us, no third-party audio, in
/// `assets/audio/`). Does nothing until [enable] is called, so unit tests
/// stay silent and never touch the audio plugin.
///
/// Every sound owns a fixed set of preloaded players that are reused.
/// (`FlameAudio.play` creates a native player per call and never frees it,
/// which made the game slower and slower.)
class Sfx {
  Sfx._();

  static const _voices = {
    'swing': 3,
    'hit': 4,
    'kill': 2,
    'hurt': 2,
    'pickup': 2,
    'ability': 1,
    'door': 1,
    'levelup': 1,
    'dodge': 1,
    'shoot': 3,
    'boom': 2,
  };

  /// Set before [enable] to keep the plugin out of art-only test runs.
  static bool muted = false;
  static bool _on = false;
  static bool _ambient = false;
  static final _players = <String, List<AudioPlayer>>{};
  static final _next = <String, int>{};
  static final _lastPlayed = <String, int>{};
  static final _clock = Stopwatch()..start();

  static Future<void> enable() async {
    if (_on || muted) return;
    _on = true;
    for (final MapEntry(key: name, value: count) in _voices.entries) {
      final list = <AudioPlayer>[];
      for (var i = 0; i < count; i++) {
        final p = AudioPlayer()..audioCache = FlameAudio.audioCache;
        await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setReleaseMode(ReleaseMode.stop);
        await p.setSource(AssetSource('$name.wav'));
        list.add(p);
      }
      _players[name] = list;
    }
  }

  static void play(String name, {double volume = 0.6}) {
    final voices = _players[name];
    if (voices == null) return;
    // Several hits on one frame sound like one.
    final now = _clock.elapsedMilliseconds;
    if (now - (_lastPlayed[name] ?? -1000) < 45) return;
    _lastPlayed[name] = now;
    final i = _next[name] = ((_next[name] ?? 0) + 1) % voices.length;
    _restart(voices[i], volume).ignore();
  }

  static Future<void> _restart(AudioPlayer p, double volume) async {
    await p.stop();
    await p.setVolume(volume);
    await p.resume();
  }

  static void startAmbient() {
    if (!_on || _ambient) return;
    _ambient = true;
    FlameAudio.bgm.initialize();
    FlameAudio.bgm.play('ambient.wav', volume: 0.25).ignore();
  }

  static void stopAmbient() {
    if (!_ambient) return;
    _ambient = false;
    FlameAudio.bgm.stop().ignore();
  }
}
