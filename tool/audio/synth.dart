// A small offline synthesizer for the game's music and sound effects.
// Everything is generated from code and a seed: no samples, no third-party
// audio. Run `dart run tool/gen_audio.dart` to rebuild the files.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dungeons_of_apeiron/game/generation/seeded_random.dart';

/// Sample rate of whatever is being rendered right now.
int sr = 32000;

double mtof(num note) => 440 * math.pow(2, (note - 69) / 12).toDouble();

final Float64List _table = () {
  final t = Float64List(4097);
  for (var i = 0; i <= 4096; i++) {
    t[i] = math.sin(2 * math.pi * i / 4096);
  }
  return t;
}();

/// Sine of [phase] given in cycles, from a table.
double fsin(double phase) {
  final p = phase - phase.floorToDouble();
  final x = p * 4096;
  final i = x.toInt();
  return _table[i] + (_table[i + 1] - _table[i]) * (x - i);
}

double _blep(double t, double dt) {
  if (t < dt) {
    t /= dt;
    return t + t - t * t - 1;
  }
  if (t > 1 - dt) {
    t = (t - 1) / dt;
    return t * t + t + t + 1;
  }
  return 0;
}

/// Zero-delay state-variable low-pass filter.
class Svf {
  Svf(double cutoff, {double q = .7}) : _k = 1 / q {
    set(cutoff);
  }
  final double _k;
  double _a1 = 0, _a2 = 0, _a3 = 0, _ic1 = 0, _ic2 = 0;
  double band = 0;

  void set(double cutoff) {
    final fc = cutoff.clamp(20.0, sr * .45);
    final g = math.tan(math.pi * fc / sr);
    _a1 = 1 / (1 + g * (g + _k));
    _a2 = g * _a1;
    _a3 = g * _a2;
  }

  double low(double v0) {
    final v3 = v0 - _ic2;
    final v1 = _a1 * _ic1 + _a2 * v3;
    final v2 = _ic2 + _a2 * _ic1 + _a3 * v3;
    _ic1 = 2 * v1 - _ic1;
    _ic2 = 2 * v2 - _ic2;
    band = v1;
    return v2;
  }
}

/// A buffer that notes are mixed into, with a reverb send.
class Mix {
  Mix(this.seconds, {this.tail = 5, int seed = 1})
    : dry = Float64List(((seconds + tail) * sr).ceil()),
      send = Float64List(((seconds + tail) * sr).ceil()),
      rng = SeededRandom(seed);

  final double seconds;
  final double tail;
  final Float64List dry;
  final Float64List send;
  final SeededRandom rng;

  int get length => dry.length;

  double noise() => rng.nextDouble() * 2 - 1;

  /// A little human looseness for timing and strength.
  double jitter(double amount) => (rng.nextDouble() * 2 - 1) * amount;

  void put(int i, double v, double rev) {
    if (i < 0 || i >= dry.length) return;
    dry[i] += v;
    send[i] += v * rev;
  }

  /// Reverb, optional seamless looping (the tail wraps onto the start),
  /// then loudness to [rms] with a soft limiter.
  Float64List finish({
    double reverb = .3,
    double room = .86,
    double damp = .3,
    bool loop = true,
    double rms = .12,
    double ceiling = .95,
  }) {
    final wet = freeverb(send, room: room, damp: damp);
    final all = Float64List(dry.length);
    for (var i = 0; i < all.length; i++) {
      all[i] = dry[i] + wet[i] * reverb;
    }
    final n = loop ? (seconds * sr).round() : all.length;
    final out = Float64List(n);
    for (var i = 0; i < n; i++) {
      out[i] = all[i];
    }
    if (loop) {
      for (var i = n; i < all.length; i++) {
        out[(i - n) % n] += all[i];
      }
    }
    // Gentle DC removal.
    var dc = 0.0;
    for (var i = 0; i < n; i++) {
      dc += (out[i] - dc) * .0005;
      out[i] -= dc;
    }
    var sum = 0.0;
    for (final v in out) {
      sum += v * v;
    }
    final now = math.sqrt(sum / math.max(1, n));
    final gain = now > 0 ? rms / now : 1.0;
    for (var i = 0; i < n; i++) {
      final v = out[i] * gain;
      out[i] = ceiling * _tanh(v / ceiling);
    }
    if (!loop) {
      // One-shots: drop the silent tail, then fade the last few ms.
      var end = n;
      while (end > 1 && out[end - 1].abs() < .002) {
        end--;
      }
      end = math.min(n, end + (sr * .02).round());
      final f = math.min(end, (sr * .02).round());
      for (var i = 0; i < f; i++) {
        out[end - 1 - i] *= i / f;
      }
      return Float64List.sublistView(out, 0, end);
    }
    return out;
  }
}

double _tanh(double x) {
  if (x > 4) return 1;
  if (x < -4) return -1;
  final e = math.exp(2 * x);
  return (e - 1) / (e + 1);
}

/// Mono Freeverb (Jezar's comb + all-pass design).
Float64List freeverb(Float64List x, {double room = .84, double damp = .25}) {
  final scale = sr / 44100;
  const combs = [1116, 1188, 1277, 1356, 1422, 1491, 1557, 1617];
  const passes = [556, 441, 341, 225];
  final out = Float64List(x.length);
  final feedback = room * .28 + .7;
  for (final len in combs) {
    final buf = Float64List((len * scale).round());
    var idx = 0;
    var store = 0.0;
    for (var i = 0; i < x.length; i++) {
      final y = buf[idx];
      store = y * (1 - damp) + store * damp;
      buf[idx] = x[i] * .015 + store * feedback;
      if (++idx >= buf.length) idx = 0;
      out[i] += y;
    }
  }
  for (final len in passes) {
    final buf = Float64List((len * scale).round());
    var idx = 0;
    for (var i = 0; i < out.length; i++) {
      final b = buf[idx];
      final input = out[i];
      buf[idx] = input + b * .5;
      out[i] = b - input;
      if (++idx >= buf.length) idx = 0;
    }
  }
  return out;
}

double adsr(double t, double dur, double a, double d, double s, double r) {
  if (t < 0) return 0;
  double level;
  if (t < a) {
    level = t / a;
  } else if (t < a + d) {
    level = 1 - (1 - s) * (t - a) / d;
  } else {
    level = s;
  }
  if (t > dur) {
    final k = 1 - (t - dur) / r;
    if (k <= 0) return 0;
    // Release from wherever the note was.
    final held = dur < a
        ? dur / a
        : (dur < a + d ? 1 - (1 - s) * (dur - a) / d : s);
    return held * k * k;
  }
  return level;
}

// ---------------------------------------------------------------------------
// Instruments. Times in seconds, pitches as MIDI notes, vel in 0..1.

/// Plucked string (lute / harp): decaying harmonics, brighter when hit hard.
void pluck(
  Mix m,
  double t,
  num note,
  double vel, {
  double bright = 1,
  double rev = .35,
  double length = 3,
  double pos = .18,
}) {
  final f = mtof(note);
  final h = math.max(1, math.min(16, (sr * .42 / f).floor()));
  final amp = Float64List(h), mul = Float64List(h), env = Float64List(h);
  final ph = Float64List(h), inc = Float64List(h);
  final pitchScale = math.pow(f / 220, .45).toDouble();
  for (var k = 1; k <= h; k++) {
    final shape = (math.sin(math.pi * k * pos)).abs();
    amp[k - 1] = vel * shape / math.pow(k, 1.1 + (1 - bright) * .6);
    final decay = (.9 + .55 * k * (1.3 - bright * .5)) * pitchScale;
    mul[k - 1] = math.exp(-decay / sr);
    env[k - 1] = 1;
    inc[k - 1] = k * f * math.sqrt(1 + .00012 * k * k) / sr;
  }
  final start = (t * sr).round();
  final n = (length * sr).round();
  final attack = sr * .003;
  final nf = Svf(2600 + 2000 * bright);
  for (var i = 0; i < n; i++) {
    var v = 0.0;
    for (var k = 0; k < h; k++) {
      v += amp[k] * env[k] * fsin(ph[k]);
      ph[k] += inc[k];
      env[k] *= mul[k];
    }
    if (i < attack) v *= i / attack;
    // The pick's scrape.
    if (i < sr * .012) {
      v += nf.low(m.noise()) * vel * .12 * (1 - i / (sr * .012));
    }
    if (i > n - sr * .05) v *= (n - i) / (sr * .05);
    m.put(start + i, v * .35, rev);
  }
}

/// Bronze bell: inharmonic partials with long decay.
void bell(
  Mix m,
  double t,
  num note,
  double vel, {
  double rev = .5,
  double length = 7,
}) {
  final f = mtof(note);
  const ratios = [.5, 1.0, 1.19, 1.56, 2.0, 2.51, 2.66, 3.01, 4.1];
  const amps = [.5, 1.0, .5, .35, .45, .25, .2, .18, .1];
  const decays = [.25, .45, .6, .8, .9, 1.4, 1.6, 2.0, 3.0];
  final start = (t * sr).round();
  final n = (length * sr).round();
  for (var k = 0; k < ratios.length; k++) {
    final fk = f * ratios[k];
    if (fk > sr * .45) continue;
    final mul = math.exp(-decays[k] * (f / 300) * .8 / sr);
    var env = vel * amps[k] * .22;
    var ph = 0.0;
    final inc = fk / sr;
    for (var i = 0; i < n; i++) {
      final a = i < sr * .002 ? i / (sr * .002) : 1;
      m.put(start + i, env * a * fsin(ph), rev);
      ph += inc;
      env *= mul;
    }
  }
}

/// Bowed strings / organ-like pad: detuned band-limited saws, low-passed.
void strings(
  Mix m,
  double t,
  num note,
  double dur,
  double vel, {
  double attack = .8,
  double release = 1.6,
  double cutoff = 1200,
  double rev = .45,
  double vibrato = .0035,
  int voices = 3,
  double detune = .006,
  double gain = .16,
}) {
  final f = mtof(note);
  final start = (t * sr).round();
  final n = ((dur + release) * sr).round();
  final filter = Svf(cutoff, q: .8);
  final ph = List<double>.generate(voices, (i) => m.rng.nextDouble());
  final vibPhase = m.rng.nextDouble();
  for (var i = 0; i < n; i++) {
    final time = i / sr;
    final vib =
        1 + vibrato * fsin(vibPhase + time * 5.2) * math.min(1.0, time / .6);
    var v = 0.0;
    for (var j = 0; j < voices; j++) {
      final spread = voices == 1 ? 0 : (j / (voices - 1) - .5) * 2;
      final dt = f * vib * (1 + spread * detune) / sr;
      final p = ph[j];
      v += 2 * p - 1 - _blep(p, dt);
      var np = p + dt;
      if (np >= 1) np -= 1;
      ph[j] = np;
    }
    v = filter.low(v / voices);
    final e = adsr(time, dur, attack, .3, .85, release);
    m.put(start + i, v * e * vel * gain, rev);
  }
}

/// Brass: saws whose filter opens on the attack.
void brass(
  Mix m,
  double t,
  num note,
  double dur,
  double vel, {
  double rev = .35,
  double gain = .2,
}) {
  final f = mtof(note);
  final start = (t * sr).round();
  final n = ((dur + .35) * sr).round();
  final filter = Svf(f * 2, q: 1.1);
  final ph = [0.0, .33, .66];
  const det = [-.004, 0.0, .005];
  for (var i = 0; i < n; i++) {
    final time = i / sr;
    if (i % 16 == 0) {
      final open = time < .07
          ? time / .07
          : math.max(.45, 1 - (time - .07) * .7);
      filter.set(f * (1.4 + (2.5 + 6 * vel) * open));
    }
    var v = 0.0;
    for (var j = 0; j < 3; j++) {
      final dt = f * (1 + det[j]) / sr;
      final p = ph[j];
      v += 2 * p - 1 - _blep(p, dt);
      var np = p + dt;
      if (np >= 1) np -= 1;
      ph[j] = np;
    }
    v = filter.low(v / 3);
    final e = adsr(time, dur, .035, .2, .75, .3);
    m.put(start + i, v * e * vel * gain, rev);
  }
}

/// Wordless choir on "ah": harmonics shaped by vowel formants.
void choir(
  Mix m,
  double t,
  num note,
  double dur,
  double vel, {
  double attack = .7,
  double release = 1.8,
  double rev = .6,
  double gain = .13,
  bool dark = false,
}) {
  final f = mtof(note);
  final formants = dark
      ? const [(500.0, 120.0, 1.0), (850.0, 110.0, .55), (2500.0, 200.0, .12)]
      : const [(700.0, 130.0, 1.0), (1150.0, 120.0, .6), (2700.0, 220.0, .15)];
  final h = math.min(40, (math.min(4200, sr * .42) / f).floor());
  final amps = Float64List(h);
  for (var k = 1; k <= h; k++) {
    var a = .08 / k;
    for (final (fc, bw, g) in formants) {
      final d = (k * f - fc) / bw;
      a += g * math.exp(-d * d * .5);
    }
    amps[k - 1] = a / math.sqrt(k);
  }
  final start = (t * sr).round();
  final n = ((dur + release) * sr).round();
  // Three singers, slightly apart.
  for (var s = 0; s < 3; s++) {
    final det = 1 + (s - 1) * .0045;
    final vibRate = 4.6 + s * .35;
    final vibPh = m.rng.nextDouble();
    final ph = Float64List(h);
    var phase = 0.0;
    for (var i = 0; i < n; i++) {
      final time = i / sr;
      final vib =
          1 + .005 * fsin(vibPh + time * vibRate) * math.min(1.0, time / .8);
      phase += f * det * vib / sr;
      var v = 0.0;
      for (var k = 0; k < h; k++) {
        v += amps[k] * fsin(phase * (k + 1) + ph[k]);
      }
      final e = adsr(time, dur, attack, .4, .9, release);
      m.put(start + i, v * e * vel * gain / 3, rev);
    }
  }
}

/// Wooden flute / recorder with breath.
void flute(
  Mix m,
  double t,
  num note,
  double dur,
  double vel, {
  double rev = .45,
}) {
  final f = mtof(note);
  final start = (t * sr).round();
  final n = ((dur + .25) * sr).round();
  final breath = Svf(f * 2.5, q: 2);
  var ph = 0.0;
  final vibPh = m.rng.nextDouble();
  for (var i = 0; i < n; i++) {
    final time = i / sr;
    final vib =
        1 +
        .006 *
            fsin(vibPh + time * 5) *
            math.min(1.0, math.max(0.0, time - .2) / .4);
    ph += f * vib / sr;
    var v = fsin(ph) + .22 * fsin(ph * 2 + .1) + .07 * fsin(ph * 3 + .3);
    breath.low(m.noise());
    v += breath.band * .5;
    final e = adsr(time, dur, .06, .15, .8, .22);
    m.put(start + i, v * e * vel * .12, rev);
  }
}

/// Big war drum.
void taiko(
  Mix m,
  double t,
  double vel, {
  double pitch = 55,
  double rev = .25,
  double decay = 5.5,
}) {
  final start = (t * sr).round();
  final n = (1.4 * sr).round();
  final thump = Svf(500);
  var ph = 0.0;
  for (var i = 0; i < n; i++) {
    final time = i / sr;
    final f = pitch * (1 + 1.4 * math.exp(-time * 28));
    ph += f / sr;
    var v = fsin(ph) * math.exp(-time * decay);
    v += thump.low(m.noise()) * 1.6 * math.exp(-time * 38);
    v = _tanh(v * 1.4);
    m.put(start + i, v * vel * .5, rev);
  }
}

/// Hand frame drum, softer and higher.
void frameDrum(Mix m, double t, double vel, {double rev = .3}) =>
    taiko(m, t, vel * .55, pitch: 96, rev: rev, decay: 11);

/// Snare-like rattle.
void snare(Mix m, double t, double vel, {double rev = .3}) {
  final start = (t * sr).round();
  final n = (.45 * sr).round();
  final band = Svf(2200, q: .9);
  var ph = 0.0;
  for (var i = 0; i < n; i++) {
    final time = i / sr;
    ph += 185 / sr;
    band.low(m.noise());
    var v = band.band * 1.4 * math.exp(-time * 16);
    v += fsin(ph) * .6 * math.exp(-time * 30);
    m.put(start + i, v * vel * .4, rev);
  }
}

/// Cymbal crash, or a reversed swell leading into [t] when [swell].
void cymbal(
  Mix m,
  double t,
  double vel, {
  bool swell = false,
  double length = 2.4,
}) {
  final n = (length * sr).round();
  final start = ((swell ? t - length : t) * sr).round();
  final low = Svf(5000);
  final low2 = Svf(9000);
  for (var i = 0; i < n; i++) {
    final time = i / sr;
    final x = m.noise();
    final hp = low2.low(x) - low.low(x);
    final e = swell
        ? math.pow(time / length, 2.2).toDouble()
        : math.exp(-time * 2.1);
    m.put(start + i, hp * e * vel * .22, .5);
  }
}

/// A slow, breathing wind for empty halls.
void wind(Mix m, double from, double to, double vel, {double rate = .07}) {
  final start = (from * sr).round();
  final n = ((to - from) * sr).round();
  final filter = Svf(400, q: 1.6);
  final p0 = m.rng.nextDouble();
  for (var i = 0; i < n; i++) {
    final time = i / sr;
    if (i % 32 == 0) {
      filter.set(
        320 + 260 * fsin(p0 + time * rate) + 120 * fsin(time * rate * 2.7),
      );
    }
    filter.low(m.noise());
    final swell = .55 + .45 * fsin(p0 * 3 + time * rate * 1.3);
    m.put(start + i, filter.band * swell * vel * .5, .4);
  }
}

/// Band-passed noise burst (stone, dust, scrapes).
void grit(
  Mix m,
  double at,
  double len,
  double centre,
  double vel, {
  double q = 1.5,
  double decay = 40,
  double rev = .2,
}) {
  final f = Svf(centre, q: q);
  final s = (at * sr).round();
  for (var i = 0; i < len * sr; i++) {
    final t = i / sr;
    f.low(m.noise());
    m.put(s + i, f.band * vel * math.exp(-t * decay), rev);
  }
}

/// A short low thump (body of a knock).
void thump(Mix m, double at, double pitch, double vel, {double decay = 45}) {
  final s = (at * sr).round();
  var ph = 0.0;
  for (var i = 0; i < .15 * sr; i++) {
    final t = i / sr;
    ph += pitch * (1 + .6 * math.exp(-t * 60)) / sr;
    m.put(s + i, fsin(ph) * vel * math.exp(-t * decay), .1);
  }
}

/// A stone slab grinding: noise swept through a resonant filter.
void grind(Mix m, double at, double len, double vel) {
  final f = Svf(200, q: 2.5);
  final s = (at * sr).round();
  for (var i = 0; i < len * sr; i++) {
    final t = i / sr;
    if (i % 32 == 0) {
      f.set(140 + 260 * (t / len) + 60 * fsin(t * 13) + 40 * fsin(t * 29));
    }
    f.low(m.noise());
    // Uneven, juddering movement.
    final judder = .65 + .35 * fsin(t * 17 + .3 * fsin(t * 5));
    final env = math.min(1.0, t / .08) * math.min(1.0, (len - t) / .15);
    m.put(s + i, f.band * 3 * judder * env * vel, .35);
  }
}

// ---------------------------------------------------------------------------
// Harmony.

const dorian = [0, 2, 3, 5, 7, 9, 10];
const aeolian = [0, 2, 3, 5, 7, 8, 10];
const phrygian = [0, 1, 3, 5, 7, 8, 10];
const harmonicMinor = [0, 2, 3, 5, 7, 8, 11];

class Scale {
  const Scale(this.root, this.mode);
  final int root;
  final List<int> mode;

  /// MIDI note of scale [degree] (may be negative or above 7).
  int note(int degree) {
    final oct = (degree / 7).floor();
    final d = degree - oct * 7;
    return root + 12 * oct + mode[d];
  }

  List<int> triad(int degree) => [
    note(degree),
    note(degree + 2),
    note(degree + 4),
  ];
}

// ---------------------------------------------------------------------------
// Files.

void writeWav(String path, Float64List samples) {
  final n = samples.length;
  final b = BytesBuilder();
  void u32(int v) =>
      b.add([v & 255, (v >> 8) & 255, (v >> 16) & 255, (v >> 24) & 255]);
  void u16(int v) => b.add([v & 255, (v >> 8) & 255]);
  b.add('RIFF'.codeUnits);
  u32(36 + n * 2);
  b.add('WAVEfmt '.codeUnits);
  u32(16);
  u16(1);
  u16(1);
  u32(sr);
  u32(sr * 2);
  u16(2);
  u16(16);
  b.add('data'.codeUnits);
  u32(n * 2);
  final pcm = Int16List(n);
  for (var i = 0; i < n; i++) {
    pcm[i] = (samples[i].clamp(-1.0, 1.0) * 32767).round();
  }
  b.add(pcm.buffer.asUint8List());
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(b.takeBytes());
}
