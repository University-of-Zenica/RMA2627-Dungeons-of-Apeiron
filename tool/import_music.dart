// Brings downloaded music into the game, compressed like our own tracks:
//   dart run tool/import_music.dart <folder with the downloads>
// Each file is decoded with Windows' own decoder, mixed to mono, trimmed of
// silence at both ends, levelled to the loudness of the generated music and
// encoded to AAC in assets/audio/music/. A 20 MB WAV becomes about 1.4 MB.
// Credits for every track are in assets/audio/music/CREDITS.md.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

/// Game track name -> downloaded file name.
const tracks = {
  'boss_1': 'battleThemeA.mp3',
  'boss_2': 'battleThemeB.mp3',
  'boss_3': 'Sinister Boss Appears.wav',
  'boss_4': 'bosstheme_WO_low.mp3',
  'boss_5': 'Vehicle - OGA - Col Legno.wav',
  'superboss_1': 'Juhani Junkala - Epic Boss Battle [Seamlessly Looping].wav',
  'superboss_2': 'Ancient Power Of Serpents.mp3',
  'superboss_3': 'Vehicle - OGA - Siberian Intro.wav',
};

/// Loudness of the generated music (RMS), so nothing jumps out.
const targetRms = .13;
const maxPeak = .97;
const rate = 48000;

Future<void> main(List<String> args) async {
  if (args.isEmpty) {
    stderr.writeln('usage: dart run tool/import_music.dart <folder>');
    exitCode = 2;
    return;
  }
  final tmp = Directory('build/music_import')..createSync(recursive: true);
  String win(String p) => File(p).absolute.path.replaceAll('/', r'\');
  for (final MapEntry(key: name, value: file) in tracks.entries) {
    final src = '${args.first}/$file';
    if (!File(src).existsSync()) {
      stderr.writeln('missing $file');
      exitCode = 1;
      continue;
    }
    final decoded = '${tmp.path}/${name}_src.wav';
    await _ps('decode_wav.ps1', ['-In', win(src), '-Out', win(decoded)]);
    final (samples, sr) = _readMono(File(decoded).readAsBytesSync());
    final level = _level(_trim(samples, sr));
    final mono = '${tmp.path}/$name.wav';
    _writeWav(mono, level, sr);
    await _ps('encode_m4a.ps1', [
      '-In',
      win(mono),
      '-Out',
      win('assets/audio/music/$name.m4a'),
      '-Rate',
      '$rate',
    ]);
    final kb = File('assets/audio/music/$name.m4a').lengthSync() ~/ 1024;
    stdout.writeln(
      '$name <- $file  ${(level.length / sr).toStringAsFixed(1)} s, $kb KB',
    );
  }
}

Future<void> _ps(String script, List<String> args) async {
  final r = await Process.run('powershell', [
    '-NoProfile',
    '-ExecutionPolicy',
    'Bypass',
    '-File',
    File('tool/audio/$script').absolute.path,
    ...args,
  ]);
  if (r.exitCode != 0) throw Exception('$script failed: ${r.stderr}');
}

/// The PCM samples of a 16-bit WAV, averaged to mono, and its rate.
(Float64List, int) _readMono(Uint8List bytes) {
  final d = ByteData.sublistView(bytes);
  var at = 12, channels = 2, sr = 48000;
  while (at + 8 <= bytes.length) {
    final id = String.fromCharCodes(bytes.sublist(at, at + 4));
    final size = d.getUint32(at + 4, Endian.little);
    if (id == 'fmt ') {
      channels = d.getUint16(at + 10, Endian.little);
      sr = d.getUint32(at + 12, Endian.little);
      if (d.getUint16(at + 22, Endian.little) != 16) {
        throw Exception('expected 16-bit audio');
      }
    } else if (id == 'data') {
      final frames = size ~/ (2 * channels);
      final out = Float64List(frames);
      for (var i = 0; i < frames; i++) {
        var sum = 0;
        for (var c = 0; c < channels; c++) {
          sum += d.getInt16(at + 8 + (i * channels + c) * 2, Endian.little);
        }
        out[i] = sum / channels / 32768;
      }
      return (out, sr);
    }
    at += 8 + size + (size & 1);
  }
  throw Exception('no audio data');
}

/// Cuts silence from both ends so the loop does not stall.
Float64List _trim(Float64List s, int sr) {
  const floor = .003;
  var a = 0, b = s.length;
  while (a < b && s[a].abs() < floor) {
    a++;
  }
  while (b > a && s[b - 1].abs() < floor) {
    b--;
  }
  return Float64List.sublistView(s, a, b);
}

/// Scales to [targetRms], but never so far that the peaks clip.
Float64List _level(Float64List s) {
  var sq = 0.0, peak = 0.0;
  for (final v in s) {
    sq += v * v;
    peak = math.max(peak, v.abs());
  }
  final rms = math.sqrt(sq / s.length);
  final gain = math.min(targetRms / rms, maxPeak / peak);
  return Float64List.fromList([for (final v in s) v * gain]);
}

void _writeWav(String path, Float64List s, int sr) {
  final b = ByteData(44 + s.length * 2);
  void str(int at, String t) {
    for (var i = 0; i < 4; i++) {
      b.setUint8(at + i, t.codeUnitAt(i));
    }
  }

  str(0, 'RIFF');
  b.setUint32(4, 36 + s.length * 2, Endian.little);
  str(8, 'WAVE');
  str(12, 'fmt ');
  b
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little)
    ..setUint16(22, 1, Endian.little)
    ..setUint32(24, sr, Endian.little)
    ..setUint32(28, sr * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  str(36, 'data');
  b.setUint32(40, s.length * 2, Endian.little);
  for (var i = 0; i < s.length; i++) {
    b.setInt16(
      44 + i * 2,
      (s[i] * 32767).round().clamp(-32768, 32767),
      Endian.little,
    );
  }
  File(path).writeAsBytesSync(b.buffer.asUint8List());
}
