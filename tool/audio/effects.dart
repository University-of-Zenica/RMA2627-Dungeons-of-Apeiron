// New one-shot sound effects (the older ones are kept as they are).
import 'dart:math' as math;
import 'dart:typed_data';

import 'synth.dart';

Mix _shot(double seconds, int seed) => Mix(seconds, tail: 1.2, seed: seed);

Float64List _done(Mix m, {double rms = .16, double reverb = .2}) =>
    m.finish(loop: false, rms: rms, reverb: reverb, room: .7, damp: .4);

/// Effects as they were judged in build/audio_samples/sfx (longer tail,
/// bigger room).
Mix _heard(double seconds, int seed) => Mix(seconds, tail: 1.5, seed: seed);

Float64List _heardDone(Mix m, {double rms = .15, double reverb = .25}) =>
    m.finish(loop: false, rms: rms, reverb: reverb, room: .82, damp: .4);

/// Every new effect, by file name.
final effects = <String, Float64List Function()>{
  // A pebble tapped on a flagstone: dry, low, a hint of hall.
  'click': () {
    final m = Mix(.15, tail: 1.5, seed: 21);
    thump(m, 0, 150, .7, decay: 70);
    grit(m, 0, .05, 1100, 1.6, q: 2.2, decay: 95, rev: .25);
    return m.finish(loop: false, rms: .05, reverb: .18, room: .82, damp: .4);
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
  // Level up: a low horn call rising to D major on a war drum.
  'levelup': () {
    final m = _heard(1.8, 51);
    brass(m, 0, 45, .12, .8, gain: .3);
    brass(m, .14, 50, .12, .85, gain: .3);
    for (final (n, v) in [(54, .95), (50, .75), (45, .65), (38, .6)]) {
      brass(m, .28, n, .75, v, gain: .24);
    }
    taiko(m, .28, .9, pitch: 46);
    taiko(m, 0, .35, pitch: 46);
    return _heardDone(m, rms: .16, reverb: .35);
  }, // Back from the dead: low voices turn a minor chord major on a drum.
  'revive': () {
    final m = _heard(2.2, 53);
    for (final n in [50, 53, 57]) {
      choir(m, 0, n, .38, .6, dark: true, attack: .12, release: .25, gain: .14);
    }
    taiko(m, .4, 1, pitch: 44);
    for (final n in [50, 54, 57, 62]) {
      choir(m, .4, n, 1, .8, dark: true, attack: .08, release: .9, gain: .14);
    }
    strings(m, 0, 38, 1.5, .8, attack: .2, release: .8, cutoff: 450, gain: .22);
    pluck(m, .4, 50, .8, bright: .4, length: 1.5);
    return _heardDone(m, rms: .15, reverb: .45);
  }, // Death denied (phoenix): two drum strikes and one deep horn.
  'deathdenied': () {
    final m = _heard(2.2, 52);
    taiko(m, 0, .8, pitch: 42);
    taiko(m, .22, 1, pitch: 42);
    brass(m, .22, 50, 1.1, .95, gain: .3);
    brass(m, .22, 38, 1.1, .7, gain: .22);
    for (final n in [50, 54, 57]) {
      choir(m, .2, n, 1.1, .7, dark: true, attack: .15, release: .8, gain: .14);
    }
    strings(m, .2, 38, 1.2, .8, attack: .1, release: .8, cutoff: 500, gain: .2);
    return _heardDone(m, rms: .16, reverb: .4);
  }, // "The way is open": two war drums and a low choir breathing out.
  'cleared': () {
    final m = _heard(2.2, 63);
    taiko(m, 0, .9, pitch: 44);
    taiko(m, .3, 1, pitch: 38, decay: 4);
    for (final n in [45, 50, 57]) {
      choir(m, .3, n, .9, .7, dark: true, attack: .2, release: 1, gain: .13);
    }
    return _heardDone(m, rms: .15, reverb: .45);
  }, // The way is open and a side stairwell glows: a gong and a dark chord.
  'runes': () {
    final m = _heard(2.6, 61);
    bell(m, 0, 38, .8, length: 2.6, rev: .5);
    for (final (at, n) in [(.1, 38), (.25, 45), (.4, 50), (.55, 53)]) {
      strings(
        m,
        at,
        n,
        1.3 - at,
        .7,
        attack: .3,
        release: 1,
        cutoff: 900,
        gain: .14,
        rev: .5,
      );
    }
    choir(m, .5, 50, .9, .6, dark: true, attack: .4, release: 1, gain: .12);
    choir(m, .5, 57, .9, .5, dark: true, attack: .4, release: 1, gain: .1);
    return _heardDone(m, rms: .14, reverb: .5);
  },
};
