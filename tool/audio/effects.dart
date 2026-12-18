// New one-shot sound effects (the older ones are kept as they are).
import 'dart:math' as math;
import 'dart:typed_data';

import 'synth.dart';

Mix _shot(double seconds, int seed) => Mix(seconds, tail: 1.2, seed: seed);

Float64List _done(Mix m, {double rms = .16, double reverb = .2}) =>
    m.finish(loop: false, rms: rms, reverb: reverb, room: .7, damp: .4);

/// Every new effect, by file name.
final effects = <String, Float64List Function()>{
  // A wooden knock for menu buttons.
  'click': () {
    final m = _shot(.12, 1);
    final body = Svf(900, q: 3);
    for (var i = 0; i < (.08 * sr); i++) {
      final t = i / sr;
      body.low(m.noise());
      final tone = fsin(t * 420) * math.exp(-t * 70);
      m.put(i, (body.band * 2.2 + tone) * math.exp(-t * 60), .05);
    }
    return _done(m, rms: .12, reverb: .05);
  },
  // Coins changing hands.
  'coin': () {
    final m = _shot(.5, 2);
    bell(m, 0, 93, .7, length: .5, rev: .2);
    bell(m, .07, 100, .8, length: .6, rev: .2);
    return _done(m, rms: .12);
  },
  // A purchase: coins and a warm chord.
  'buy': () {
    final m = _shot(1.2, 3);
    bell(m, 0, 88, .6, length: .6, rev: .2);
    bell(m, .06, 95, .7, length: .7, rev: .2);
    for (final n in [62, 66, 69, 74]) {
      pluck(m, .1 + (n - 62) * .006, n, .6, bright: .8, length: 1.4);
    }
    return _done(m, rms: .13);
  },
  // Not possible: a dull double thud.
  'denied': () {
    final m = _shot(.35, 4);
    for (final at in [0.0, .12]) {
      final s = (at * sr).round();
      for (var i = 0; i < .12 * sr; i++) {
        final t = i / sr;
        final v = fsin(t * 110) + .5 * fsin(t * 165);
        m.put(s + i, v * math.exp(-t * 26) * .6, .05);
      }
    }
    return _done(m, rms: .13, reverb: .05);
  },
  // Drinking a potion: bubbles rising.
  'potion': () {
    final m = _shot(.7, 5);
    for (var b = 0; b < 7; b++) {
      final at = b * .075 + m.jitter(.015);
      final s = (at * sr).round();
      final base = 380 + b * 70 + m.jitter(40);
      var ph = 0.0;
      for (var i = 0; i < .06 * sr; i++) {
        final t = i / sr;
        ph += base * (1 + t * 9) / sr;
        m.put(s + i, fsin(ph) * math.sin(math.pi * t / .06) * .5, .2);
      }
    }
    return _done(m, rms: .12);
  },
  // Healing light: a rising shimmer.
  'heal': () {
    final m = _shot(1.4, 6);
    final notes = [72, 76, 79, 84, 88];
    for (var i = 0; i < notes.length; i++) {
      bell(m, i * .08, notes[i], .5, length: 1.2, rev: .5);
    }
    choir(m, 0, 72, .7, .6, attack: .15, release: .6, gain: .12);
    return _done(m, rms: .12, reverb: .45);
  },
  // A boss makes its entrance: a growl from the dark.
  'roar': () {
    final m = _shot(2.2, 7);
    final growl = Svf(500, q: 1.5);
    var ph = 0.0;
    for (var i = 0; i < 2 * sr; i++) {
      final t = i / sr;
      final e = math.min(1.0, t / .25) * math.exp(-math.max(0.0, t - .8) * 2.2);
      final f = 70 + 25 * math.sin(t * 2.3) + 12 * fsin(t * 31);
      ph += f / sr;
      final saw = 2 * (ph - ph.floorToDouble()) - 1;
      growl.set(380 + 500 * e + 150 * fsin(t * 7));
      final v = growl.low(saw * .8 + m.noise() * .6);
      m.put(i, (v * 2.2).clamp(-1.0, 1.0) * e, .35);
    }
    taiko(m, 0, 1, pitch: 38);
    return _done(m, rms: .2, reverb: .35);
  },
  // A boss falls: deep blast, a falling moan, a bell.
  'bossdie': () {
    final m = _shot(3.5, 8);
    taiko(m, 0, 1.2, pitch: 34);
    cymbal(m, 0, .9);
    var ph = 0.0;
    final f1 = Svf(600, q: 1.2);
    for (var i = 0; i < 1.6 * sr; i++) {
      final t = i / sr;
      ph += (140 * math.exp(-t * 1.2) + 30) / sr;
      final saw = 2 * (ph - ph.floorToDouble()) - 1;
      m.put(i, f1.low(saw) * math.exp(-t * 1.8) * .7, .4);
    }
    bell(m, .35, 40, 1, length: 3);
    return _done(m, rms: .2, reverb: .4);
  },
  // The hero falls.
  'death': () {
    final m = _shot(2.6, 9);
    final notes = [62, 61, 58, 50];
    for (var i = 0; i < notes.length; i++) {
      strings(
        m,
        i * .32,
        notes[i],
        i == 3 ? 1.2 : .3,
        .9,
        attack: .03,
        release: .8,
        cutoff: 1400,
        gain: .3,
        voices: 2,
      );
    }
    taiko(m, .96, .8, pitch: 42);
    return _done(m, rms: .17, reverb: .4);
  },
  // Room cleared: a short horn call.
  'cleared': () {
    final m = _shot(1.6, 10);
    brass(m, 0, 62, .16, .8, gain: .3);
    brass(m, .18, 62, .12, .7, gain: .3);
    brass(m, .32, 69, .7, .9, gain: .3);
    brass(m, .32, 57, .7, .7, gain: .2);
    return _done(m, rms: .16, reverb: .35);
  },
  // A shard of Aperon: crystal chimes.
  'aperon': () {
    final m = _shot(1.4, 11);
    for (final (at, n) in [(0.0, 84), (.06, 91), (.12, 96), (.2, 103)]) {
      bell(m, at, n, .55, length: 1.2, rev: .6);
    }
    return _done(m, rms: .11, reverb: .5);
  },
  // Gear put on: a metal clank.
  'equip': () {
    final m = _shot(.6, 12);
    bell(m, 0, 70, .5, length: .5, rev: .1);
    bell(m, .045, 77, .4, length: .4, rev: .1);
    final f = Svf(3000, q: 1);
    for (var i = 0; i < .05 * sr; i++) {
      f.low(m.noise());
      m.put(i, f.band * math.exp(-i / sr * 80), .05);
    }
    return _done(m, rms: .13, reverb: .1);
  },
};
