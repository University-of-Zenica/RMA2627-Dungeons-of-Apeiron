// Rebuilds the game's generated audio:
//   dart run tool/gen_audio.dart [names...]
// Effects go to assets/audio/*.wav, music to assets/audio/music/*.m4a
// (encoded with Windows' built-in AAC encoder; the WAVs stay in build/).
import 'dart:io';

import 'audio/effects.dart';
import 'audio/music.dart';
import 'audio/synth.dart';

Future<void> main(List<String> args) async {
  bool wanted(String name) => args.isEmpty || args.contains(name);

  sr = 22050;
  for (final MapEntry(key: name, value: make) in effects.entries) {
    if (!wanted(name)) continue;
    writeWav('assets/audio/$name.wav', make());
    stdout.writeln('effect $name');
  }

  sr = 32000;
  final script = File('tool/audio/encode_m4a.ps1').absolute.path;
  for (final MapEntry(key: name, value: make) in soundtrack.entries) {
    if (!wanted(name)) continue;
    final clock = Stopwatch()..start();
    final wav = File('build/audio/$name.wav').absolute.path
        .replaceAll('/', r'\');
    writeWav(wav, make());
    final out = File('assets/audio/music/$name.m4a').absolute.path
        .replaceAll('/', r'\');
    Directory(File(out).parent.path).createSync(recursive: true);
    final r = await Process.run('powershell', [
      '-NoProfile',
      '-ExecutionPolicy',
      'Bypass',
      '-File',
      script,
      '-In',
      wav,
      '-Out',
      out,
    ]);
    if (r.exitCode != 0) {
      stderr.writeln('encoding $name failed: ${r.stderr}');
      exitCode = 1;
    }
    stdout.writeln('music $name (${clock.elapsed.inSeconds}s)');
  }
}
