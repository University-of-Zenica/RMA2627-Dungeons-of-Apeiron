import 'dart:async';

import 'package:flame_audio/flame_audio.dart';

/// Sound effects (synthesised by us with `tool/gen_audio.dart`, no
/// third-party audio, in `assets/audio/`). Does nothing until [enable] is
/// called, so unit tests stay silent and never touch the audio plugin.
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
    'click': 2,
    'coin': 2,
    'buy': 1,
    'denied': 1,
    'potion': 1,
    'heal': 1,
    'roar': 1,
    'bossdie': 1,
    'death': 1,
    'cleared': 1,
    'runes': 1,
    'revive': 1,
    'deathdenied': 1,
    'aperon': 1,
    'equip': 1,
  };

  /// Set before [enable] to keep the plugin out of art-only test runs.
  static bool muted = false;

  /// Effects loudness from the settings, 0-1.
  static double volume = 1;

  static bool _on = false;
  static bool get enabled => _on;
  static Future<void>? _loading;
  static final _players = <String, List<AudioPlayer>>{};
  static final _next = <String, int>{};
  static final _lastPlayed = <String, int>{};
  static final _clock = Stopwatch()..start();

  /// Loads the players once; later calls return at once (sounds that are
  /// not ready yet are simply skipped).
  static Future<void> enable() {
    if (_loading != null) return Future.value();
    return _loading = _load();
  }

  static Future<void> _load() async {
    if (muted) return;
    _on = true;
    // By default every player asks Android for full audio focus, so each
    // effect took it from the music player, which the system then stopped
    // for good. Our own sounds share the output instead.
    final shared = AudioContextConfig(
      focus: AudioContextConfigFocus.mixWithOthers,
    ).build();
    await AudioPlayer.global.setAudioContext(shared);
    for (final MapEntry(key: name, value: count) in _voices.entries) {
      final list = <AudioPlayer>[];
      for (var i = 0; i < count; i++) {
        final p = AudioPlayer()..audioCache = FlameAudio.audioCache;
        await p.setAudioContext(shared);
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
    if (voices == null || Sfx.volume <= 0) return;
    // Several hits on one frame sound like one.
    final now = _clock.elapsedMilliseconds;
    if (now - (_lastPlayed[name] ?? -1000) < 45) return;
    _lastPlayed[name] = now;
    final i = _next[name] = ((_next[name] ?? 0) + 1) % voices.length;
    _restart(voices[i], volume * Sfx.volume).ignore();
  }

  static Future<void> _restart(AudioPlayer p, double volume) async {
    await p.stop();
    await p.setVolume(volume);
    await p.resume();
  }
}

/// Looping background music (`assets/audio/music/`), faded between tracks.
/// Silent until [Sfx.enable] has run.
class Music {
  Music._();

  /// Music loudness from the settings, 0-1.
  static double _volume = .7;
  static double get volume => _volume;
  static set volume(double v) {
    _volume = v;
    if (_fade == null) _player?.setVolume(_level * v).ignore();
  }

  static const _mix = .55;
  static AudioPlayer? _player;
  static String? _track;
  static Timer? _fade;
  static double _level = 0;

  /// The menus' theme.
  static const titleTrack = 'title';

  static bool _paused = false;

  /// The app went to the background.
  static void pause() {
    if (_paused) return;
    _paused = true;
    _player?.pause().ignore();
  }

  /// The app is back.
  static void resume() {
    if (!_paused) return;
    _paused = false;
    if (_track != null) _player?.resume().ignore();
  }

  static const _rooms = 5, _bosses = 5, _supers = 3;

  /// Side rooms (shrines, treasure, challenges) all share one calm theme.
  static const sideTrack = 'room_side';

  /// Calm rooms: a new theme every ten rooms.
  static String roomTrack(int roomIndex) =>
      'room_${(roomIndex ~/ 10) % _rooms + 1}';

  /// Bosses fall in rooms 10, 20, 30, 40, 60...: every fifth one is a
  /// superboss, so count only the bosses to use every theme in turn.
  static String bossTrack(int roomIndex) {
    final bundle = roomIndex ~/ 10;
    return 'boss_${(bundle - (bundle + 1) ~/ 5) % _bosses + 1}';
  }

  /// Superbosses, every 50th room.
  static String superTrack(int roomIndex) =>
      'superboss_${((roomIndex ~/ 10 + 1) ~/ 5 - 1) % _supers + 1}';

  /// Fades over to [track] (does nothing if it is already playing).
  static void play(String track) {
    if (!Sfx.enabled || track == _track) return;
    _track = track;
    _swap(track).ignore();
  }

  static Future<void> _swap(String track) async {
    final p = _player ??= AudioPlayer()..audioCache = FlameAudio.audioCache;
    await p.setAudioContext(
      AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build(),
    );
    if (_level > 0) await _fadeTo(0, 700);
    if (_track != track) return;
    await p.stop();
    await p.setReleaseMode(ReleaseMode.loop);
    await p.setVolume(0);
    await p.play(AssetSource('music/$track.m4a'));
    if (_paused) await p.pause();
    await _fadeTo(_mix, 1600);
  }

  static Completer<void>? _fading;

  static Future<void> _fadeTo(double to, int ms) {
    _fade?.cancel();
    // A newer fade takes over: release whoever waited on the old one.
    if (_fading != null && !_fading!.isCompleted) _fading!.complete();
    final done = _fading = Completer<void>();
    final from = _level;
    const step = 50;
    var t = 0;
    _fade = Timer.periodic(const Duration(milliseconds: step), (timer) {
      t += step;
      final k = (t / ms).clamp(0.0, 1.0);
      _level = from + (to - from) * k;
      _player?.setVolume(_level * _volume).ignore();
      if (k >= 1) {
        timer.cancel();
        _fade = null;
        done.complete();
      }
    });
    return done.future;
  }

  /// Fades the music out (leaving the dungeon).
  static void stop() {
    if (_track == null) return;
    _track = null;
    _fadeTo(0, 600).then((_) {
      if (_track == null) _player?.stop().ignore();
    }).ignore();
  }
}
