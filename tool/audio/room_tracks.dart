// Five room tracks, each clearly its own piece. Rendered into the game by
// tool/gen_audio.dart through soundtrack in music.dart.
import 'dart:typed_data';

import 'synth.dart';

/// Bass root (MIDI, around octave 2) and the third above it (3 minor,
/// 4 major).
typedef Chord = ({int root, int third});
Chord mi(int root) => (root: root, third: 3);
Chord ma(int root) => (root: root, third: 4);

/// One melody note in a bar: (beat, length in beats, MIDI note).
typedef Note = (double, double, int);

/// Timing helper for one piece.
class Song {
  Song({
    required this.bpm,
    required this.beatsPerBar,
    required this.bars,
    required int seed,
  }) : m = Mix(bars * beatsPerBar * 60 / bpm, tail: 6, seed: seed);

  final double bpm;
  final int beatsPerBar;
  final int bars;
  final Mix m;

  double get beat => 60 / bpm;
  double get barLen => beatsPerBar * beat;
  double at(int bar, double b) => (bar * beatsPerBar + b) * beat;

  /// [t] loosened by up to [amount] seconds, but never before the start:
  /// a note pushed below zero would lose its attack and click on the loop.
  double human(double t, double amount) =>
      t < amount ? t : t + m.jitter(amount);

  /// Plays [lines] (one list of notes per bar) from [firstBar].
  void melody(
    int firstBar,
    List<List<Note>> lines,
    void Function(double t, double dur, int note) play, {
    double legato = .92,
  }) {
    for (var i = 0; i < lines.length; i++) {
      for (final (b, len, note) in lines[i]) {
        play(human(at(firstBar + i, b), .007), len * beat * legato, note);
      }
    }
  }
}

// ===========================================================================
// 1. Ember Halls: E Dorian, 108 BPM. Lute lead over chopped strings and
// folk frame drums. Brisk, the journey begins.

Float64List emberHalls() {
  final s = Song(bpm: 108, beatsPerBar: 4, bars: 32, seed: 101);
  final m = s.m;
  final verse = [
    mi(40),
    ma(38),
    ma(45),
    mi(40),
    ma(43),
    ma(38),
    ma(45),
    mi(47),
  ];
  final bridge = [
    ma(45),
    ma(43),
    mi(40),
    ma(38),
    ma(45),
    ma(43),
    mi(47),
    mi(47),
  ];
  // intro 4, verse 8, bridge 8, verse 8, outro 4
  final chords = [
    mi(40),
    ma(38),
    mi(40),
    mi(47),
    ...verse,
    ...bridge,
    ...verse,
    mi(40),
    ma(38),
    mi(40),
    mi(47),
  ];
  for (var b = 0; b < s.bars; b++) {
    final c = chords[b];
    final intro = b < 4 || b >= 28;
    // Chopped string ostinato in eighths.
    const shape = [0, 12, 7, 12, 0, 12, 7, 15];
    for (var i = 0; i < 8; i++) {
      final iv = shape[i] == 15 ? 12 + c.third : shape[i];
      strings(
        m,
        s.at(b, i * .5),
        c.root + 12 + iv,
        s.beat * .22,
        i.isEven ? .9 : .65,
        attack: .008,
        release: .12,
        cutoff: 1700,
        voices: 2,
        vibrato: 0,
        gain: .17,
        rev: .3,
      );
    }
    // Bass.
    strings(
      m,
      s.at(b, 0),
      c.root,
      s.barLen * .9,
      .8,
      attack: .03,
      release: .4,
      cutoff: 380,
      voices: 2,
      gain: .26,
      rev: .15,
    );
    // Folk drums: frame drum eighths with accents, war drum on 1 and 3.
    if (!intro || b == 3) {
      for (var i = 0; i < 8; i++) {
        final accent = i == 0 || i == 3 || i == 6;
        frameDrum(m, s.human(s.at(b, i * .5), .004), accent ? .5 : .22);
      }
      taiko(m, s.at(b, 0), .38, pitch: 58);
      taiko(m, s.at(b, 2), .26, pitch: 58);
    }
    // Pad only in the bridge, to lift it.
    if (b >= 12 && b < 20) {
      for (final iv in [12, 12 + c.third, 19]) {
        strings(
          m,
          s.at(b, 0),
          c.root + iv,
          s.barLen,
          .5,
          attack: .5,
          cutoff: 1100,
          gain: .07,
          rev: .5,
        );
      }
    }
  }
  const verseLine = <List<Note>>[
    [
      (0, .5, 71),
      (.5, .5, 76),
      (1, .5, 74),
      (1.5, .5, 71),
      (2, 1, 69),
      (3, .5, 67),
      (3.5, .5, 69),
    ],
    [(0, 1, 71), (1, .5, 69), (1.5, .5, 66), (2, 2, 74)],
    [
      (0, .5, 73),
      (.5, .5, 76),
      (1, .5, 73),
      (1.5, .5, 69),
      (2, 1, 71),
      (3, 1, 73),
    ],
    [(0, 1.5, 71), (1.5, .5, 67), (2, 2, 64)],
    [
      (0, .5, 67),
      (.5, .5, 71),
      (1, .5, 74),
      (1.5, .5, 79),
      (2, 1, 78),
      (3, 1, 76),
    ],
    [(0, 1, 74), (1, .5, 76), (1.5, .5, 74), (2, 1, 73), (3, 1, 71)],
    [
      (0, .5, 73),
      (.5, .5, 71),
      (1, .5, 69),
      (1.5, .5, 73),
      (2, 1, 76),
      (3, .5, 78),
      (3.5, .5, 76),
    ],
    [(0, 2, 71), (2, 2, 78)],
  ];
  const bridgeLine = <List<Note>>[
    [(0, 2, 76), (2, 2, 73)],
    [(0, 2, 74), (2, 1, 71), (3, 1, 74)],
    [(0, 3, 71), (3, 1, 67)],
    [(0, 2, 69), (2, 2, 66)],
    [(0, 2, 76), (2, 1, 78), (3, 1, 79)],
    [(0, 2, 78), (2, 2, 74)],
    [(0, 2, 73), (2, 2, 71)],
    [(0, 4, 78)],
  ];
  void lute(double t, double d, int n) =>
      pluck(m, t, n, .95, bright: 1, length: 1.4, rev: .3, pos: .12);
  s.melody(4, verseLine, lute);
  // Bridge: flute sings long notes, the lute echoes them an octave down.
  s.melody(12, bridgeLine, (t, d, n) {
    flute(m, t, n, d, .9);
    pluck(m, t, n - 12, .6, bright: .8, length: 1.6, rev: .35);
  });
  // Last verse: lute with the flute an octave above.
  s.melody(20, verseLine, (t, d, n) {
    lute(t, d, n);
    flute(m, t, n + 12, d, .45);
  });
  for (final bar in [4, 12, 20]) {
    cymbal(m, s.at(bar, 0), .4, swell: true, length: 1.8);
  }
  return m.finish(reverb: .25, room: .78, damp: .35, rms: .13);
}

// ===========================================================================
// 2. Sunken Crypt: C# Phrygian, 70 BPM. A lone low string line over wind,
// tolling bells and distant drums. The darkest one.

Float64List sunkenCrypt() {
  final s = Song(bpm: 70, beatsPerBar: 4, bars: 22, seed: 202);
  final m = s.m;
  final a = [mi(37), ma(38), mi(37), ma(33), mi(42), ma(38), mi(35), mi(37)];
  final b = [ma(33), ma(38), mi(42), ma(38), mi(35), mi(37)];
  // intro 4, A 8, B 6, outro 4
  final chords = [
    mi(37),
    ma(38),
    mi(37),
    mi(37),
    ...a,
    ...b,
    mi(37),
    ma(38),
    mi(37),
    mi(37),
  ];
  wind(m, 0, s.bars * s.barLen + 4, .55, rate: .05);
  for (var i = 0; i < s.bars; i++) {
    final c = chords[i];
    // A deep drone and a dark, closed pad.
    strings(
      m,
      s.at(i, 0),
      c.root - 12 + 12,
      s.barLen,
      .8,
      attack: 1.2,
      release: 2,
      cutoff: 300,
      voices: 3,
      gain: .22,
      rev: .4,
      vibrato: 0,
    );
    for (final iv in [12, 12 + c.third, 19]) {
      strings(
        m,
        s.at(i, 0),
        c.root + iv,
        s.barLen,
        .5,
        attack: 1.5,
        release: 2,
        cutoff: 520,
        gain: .08,
        rev: .6,
      );
    }
    // Tolling bell every other bar, low and far.
    if (i.isEven) bell(m, s.at(i, 0), c.root + 24, .55, length: 8, rev: .7);
    // Drums: a single deep hit, and a quiet answer now and then.
    if (i >= 4 && i < 18) {
      taiko(m, s.at(i, 0), .55, pitch: 38, decay: 3.5, rev: .45);
      if (i.isOdd) taiko(m, s.at(i, 3.5), .25, pitch: 38, decay: 4, rev: .5);
    }
  }
  void cello(double t, double d, int n) => strings(
    m,
    t,
    n,
    d,
    .95,
    attack: .35,
    release: 1.2,
    cutoff: 1300,
    voices: 2,
    detune: .003,
    vibrato: .006,
    gain: .3,
    rev: .5,
  );
  const aLine = <List<Note>>[
    [(0, 2, 56), (2, 2, 57)],
    [(0, 3, 57), (3, 1, 54)],
    [(0, 1, 56), (1, 1, 52), (2, 2, 49)],
    [(0, 4, 52)],
    [(0, 2, 54), (2, 1, 57), (3, 1, 61)],
    [(0, 3, 62), (3, 1, 61)],
    [(0, 2, 59), (2, 2, 57)],
    [(0, 4, 56)],
  ];
  const bLine = <List<Note>>[
    [(0, 2, 64), (2, 2, 69)],
    [(0, 3, 69), (3, 1, 66)],
    [(0, 2, 66), (2, 2, 61)],
    [(0, 2, 62), (2, 2, 66)],
    [(0, 2, 62), (2, 1, 61), (3, 1, 59)],
    [(0, 4, 61)],
  ];
  s.melody(4, aLine, cello, legato: 1);
  s.melody(12, bLine, cello, legato: 1);
  // The B part opens up: a dark choir under the line.
  for (var i = 12; i < 18; i++) {
    final c = chords[i];
    choir(m, s.at(i, 0), c.root + 24, s.barLen, .7, dark: true, gain: .12);
    choir(
      m,
      s.at(i, 0),
      c.root + 24 + c.third,
      s.barLen,
      .5,
      dark: true,
      gain: .1,
    );
  }
  cymbal(m, s.at(12, 0), .3, swell: true, length: 3);
  return m.finish(reverb: .45, room: .9, damp: .45, rms: .12);
}

// ===========================================================================
// 3. Waltz of the Forgotten: G minor, 3/4 at 138 BPM. Flute and a music-box
// bell over a waltzing harp. A haunted ballroom.

Float64List waltz() {
  final s = Song(bpm: 138, beatsPerBar: 3, bars: 56, seed: 303);
  final m = s.m;
  final a = [
    mi(43),
    mi(43),
    mi(36),
    mi(36),
    ma(38),
    ma(38),
    mi(43),
    mi(43),
    ma(39),
    ma(39),
    mi(36),
    mi(36),
    ma(38),
    ma(38),
    mi(43),
    mi(43),
  ];
  final b = [
    ma(34),
    ma(34),
    ma(41),
    ma(41),
    mi(43),
    mi(43),
    ma(38),
    ma(38),
    ma(39),
    ma(39),
    ma(34),
    ma(34),
    mi(36),
    ma(38),
    mi(43),
    mi(43),
  ];
  // intro 4, A 16, B 16, A 16, outro 4
  final chords = [
    mi(43),
    mi(43),
    ma(38),
    ma(38),
    ...a,
    ...b,
    ...a,
    mi(43),
    mi(43),
    ma(38),
    ma(38),
  ];
  for (var i = 0; i < s.bars; i++) {
    final c = chords[i];
    // Oom-pah-pah: a low pluck, then two chord plucks.
    pluck(
      m,
      s.human(s.at(i, 0), .004),
      c.root + 12,
      .85,
      bright: .5,
      length: 1.6,
      rev: .4,
    );
    for (final beat in [1.0, 2.0]) {
      for (final iv in [12 + c.third + 12, 19 + 12]) {
        pluck(
          m,
          s.human(s.at(i, beat), .004),
          c.root + iv,
          .42,
          bright: .6,
          length: 1,
          rev: .4,
        );
      }
    }
    // A soft, slightly sour pad that comes and goes every two bars.
    if (i.isEven) {
      for (final iv in [12, 12 + c.third, 19]) {
        strings(
          m,
          s.at(i, 0),
          c.root + iv,
          s.barLen * 2,
          .45,
          attack: .9,
          release: 1.5,
          cutoff: 900,
          gain: .065,
          rev: .6,
          detune: .011,
        );
      }
    }
  }
  const aLine = <List<Note>>[
    [(0, 2, 74), (2, 1, 70)],
    [(0, 1, 67), (1, 1, 70), (2, 1, 74)],
    [(0, 2, 79), (2, 1, 75)],
    [(0, 3, 72)],
    [(0, 2, 78), (2, 1, 74)],
    [(0, 1, 72), (1, 1, 69), (2, 1, 66)],
    [(0, 2, 67), (2, 1, 70)],
    [(0, 3, 74)],
    [(0, 2, 75), (2, 1, 79)],
    [(0, 1, 82), (1, 1, 79), (2, 1, 75)],
    [(0, 2, 72), (2, 1, 75)],
    [(0, 1, 79), (1, 1, 77), (2, 1, 75)],
    [(0, 2, 74), (2, 1, 78)],
    [(0, 1, 81), (1, 1, 78), (2, 1, 74)],
    [(0, 2, 70), (2, 1, 69)],
    [(0, 3, 67)],
  ];
  const bLine = <List<Note>>[
    [(0, 1, 74), (1, 1, 77), (2, 1, 82)],
    [(0, 3, 81)],
    [(0, 1, 77), (1, 1, 81), (2, 1, 84)],
    [(0, 3, 81)],
    [(0, 1, 79), (1, 1, 82), (2, 1, 86)],
    [(0, 3, 82)],
    [(0, 1, 81), (1, 1, 78), (2, 1, 74)],
    [(0, 3, 78)],
    [(0, 1, 79), (1, 1, 82), (2, 1, 87)],
    [(0, 3, 86)],
    [(0, 1, 82), (1, 1, 77), (2, 1, 74)],
    [(0, 3, 77)],
    [(0, 1, 75), (1, 1, 79), (2, 1, 84)],
    [(0, 1, 81), (1, 1, 78), (2, 1, 74)],
    [(0, 3, 79)],
    [(0, 3, 74)],
  ];
  s.melody(4, aLine, (t, d, n) => flute(m, t, n, d, .95, rev: .55));
  // B: the music box takes the tune; the flute sighs long notes below.
  s.melody(20, bLine, (t, d, n) => bell(m, t, n, .5, length: 4, rev: .55));
  for (var i = 0; i < 16; i += 2) {
    final n = bLine[i + 1].first.$3 - 12;
    flute(m, s.at(21 + i, 0), n, s.barLen * .95, .55);
  }
  // A again: flute, with the music box shadowing it softly.
  s.melody(36, aLine, (t, d, n) {
    flute(m, t, n, d, .95, rev: .55);
    bell(m, t, n + 12, .18, length: 3, rev: .6);
  });
  cymbal(m, s.at(20, 0), .3, swell: true, length: 2);
  cymbal(m, s.at(36, 0), .3, swell: true, length: 2);
  return m.finish(reverb: .38, room: .88, damp: .3, rms: .12);
}

// ===========================================================================
// 4. Iron March: A minor, 116 BPM. Minor-key brass fanfares, snare and war
// drums, low strings hammering eighths. Fortress halls on patrol.

Float64List ironMarch() {
  final s = Song(bpm: 116, beatsPerBar: 4, bars: 32, seed: 404);
  final m = s.m;
  final a = [mi(45), mi(45), ma(41), ma(43), mi(45), mi(45), mi(38), ma(40)];
  final b = [ma(41), ma(43), mi(40), mi(45), mi(38), ma(43), ma(40), ma(40)];
  // intro 4, A 8, B 8, A 8, outro 4
  final chords = [
    mi(45),
    mi(45),
    mi(45),
    ma(40),
    ...a,
    ...b,
    ...a,
    mi(45),
    ma(41),
    ma(40),
    ma(40),
  ];
  for (var i = 0; i < s.bars; i++) {
    final c = chords[i];
    final outro = i >= 28;
    // Low strings hammering the root in eighths.
    for (var k = 0; k < 8; k++) {
      strings(
        m,
        s.at(i, k * .5),
        c.root + (k == 6 ? 7 : 0),
        s.beat * .3,
        k.isEven ? .95 : .7,
        attack: .006,
        release: .1,
        cutoff: 650,
        voices: 3,
        vibrato: 0,
        gain: .24,
        rev: .2,
      );
    }
    // Drums: war drum on 1 and 3, snare on 2 and 4, rolls into new parts.
    taiko(m, s.at(i, 0), .55, pitch: 52);
    taiko(m, s.at(i, 2), .4, pitch: 52);
    snare(m, s.human(s.at(i, 1), .003), .42);
    snare(m, s.human(s.at(i, 3), .003), .42);
    final rollIn = (i + 1) % 8 == 4 || i == 3;
    if (rollIn) {
      for (var k = 0; k < 8; k++) {
        snare(m, s.at(i, 2 + k * .25), .18 + k * .04);
      }
    }
    // Brass stabs on the chord in the B part; a held chord in the outro.
    if (i >= 12 && i < 20) {
      for (final iv in [12, 12 + c.third, 19]) {
        brass(m, s.at(i, 0), c.root + iv, s.beat * .6, .8, gain: .13);
      }
    }
    if (outro) {
      for (final iv in [12, 12 + c.third, 19]) {
        strings(
          m,
          s.at(i, 0),
          c.root + iv,
          s.barLen,
          .5,
          attack: .2,
          cutoff: 1000,
          gain: .08,
        );
      }
    }
  }
  const aLine = <List<Note>>[
    [
      (0, .75, 69),
      (.75, .25, 69),
      (1, 1, 76),
      (2, .75, 72),
      (2.75, .25, 74),
      (3, 1, 76),
    ],
    [(0, 1.5, 81), (1.5, .5, 79), (2, 2, 76)],
    [(0, .75, 77), (.75, .25, 76), (1, 1, 74), (2, 1, 72), (3, 1, 69)],
    [(0, 2, 71), (2, .75, 74), (2.75, .25, 74), (3, 1, 79)],
    [
      (0, .75, 69),
      (.75, .25, 69),
      (1, 1, 76),
      (2, .75, 72),
      (2.75, .25, 74),
      (3, 1, 76),
    ],
    [(0, 1.5, 84), (1.5, .5, 83), (2, 2, 81)],
    [(0, 1, 77), (1, 1, 81), (2, 1, 77), (3, 1, 74)],
    [(0, 2, 80), (2, 1, 76), (3, 1, 71)],
  ];
  const bLine = <List<Note>>[
    [(0, 2, 72), (2, 2, 77)],
    [(0, 2, 74), (2, 2, 79)],
    [(0, 2, 76), (2, 1, 79), (3, 1, 83)],
    [(0, 4, 81)],
    [(0, 2, 77), (2, 2, 74)],
    [(0, 2, 79), (2, 2, 74)],
    [(0, 2, 80), (2, 2, 83)],
    [(0, 4, 76)],
  ];
  void horn(double t, double d, int n) => brass(m, t, n - 12, d, .95);
  s.melody(4, aLine, horn, legato: .85);
  // B: strings sing the line.
  s.melody(
    12,
    bLine,
    (t, d, n) => strings(
      m,
      t,
      n - 12,
      d,
      .9,
      attack: .15,
      release: .6,
      cutoff: 2000,
      voices: 3,
      gain: .2,
    ),
    legato: 1,
  );
  // A again, the horns in two parts (a sixth below).
  s.melody(20, aLine, (t, d, n) {
    horn(t, d, n);
    brass(m, t, n - 21, d, .6, gain: .14);
  }, legato: .85);
  for (final bar in [4, 12, 20]) {
    cymbal(m, s.at(bar, 0), .45);
  }
  return m.finish(reverb: .22, room: .8, damp: .35, rms: .14);
}

// ===========================================================================
// 5. Moonlit Rite: F harmonic minor, 84 BPM, harp in rolling triplets.
// A wordless choir sings the tune, a flute joins later. Shrines and magic.

Float64List moonlitRite() {
  final s = Song(bpm: 84, beatsPerBar: 4, bars: 26, seed: 505);
  final m = s.m;
  final a = [mi(41), ma(37), mi(34), ma(36), mi(41), ma(44), ma(37), ma(36)];
  final b = [ma(37), mi(34), mi(41), ma(36), ma(37), ma(36)];
  // intro 2, A 8, A 8, B 6, outro 2
  final chords = [mi(41), ma(36), ...a, ...a, ...b, mi(41), ma(36)];
  for (var i = 0; i < s.bars; i++) {
    final c = chords[i];
    // Rolling harp triplets, twelve to a bar.
    final shape = [0, 7, 12, 12 + c.third, 19, 12];
    for (var k = 0; k < 12; k++) {
      pluck(
        m,
        s.human(s.at(i, k / 3), .005),
        c.root + 12 + shape[k % 6],
        k % 3 == 0 ? .7 : .45,
        bright: .7,
        length: 2.2,
        rev: .55,
        pos: .25,
      );
    }
    // Long pad and bass.
    strings(
      m,
      s.at(i, 0),
      c.root,
      s.barLen,
      .7,
      attack: .6,
      release: 1.4,
      cutoff: 360,
      voices: 2,
      gain: .22,
      rev: .3,
    );
    for (final iv in [12, 19]) {
      strings(
        m,
        s.at(i, 0),
        c.root + iv,
        s.barLen,
        .45,
        attack: 1,
        release: 1.6,
        cutoff: 700,
        gain: .07,
        rev: .6,
      );
    }
    // Soft hand drums on the triplet pulse.
    if (i >= 2 && i < 24) {
      frameDrum(m, s.at(i, 0), .45, rev: .4);
      frameDrum(m, s.at(i, 2 + 2 / 3), .28, rev: .4);
      frameDrum(m, s.at(i, 3 + 1 / 3), .22, rev: .4);
    }
    if (i % 4 == 0) bell(m, s.at(i, 0), c.root + 36, .35, length: 7, rev: .7);
  }
  const aLine = <List<Note>>[
    [(0, 2, 72), (2, 2, 68)],
    [(0, 3, 73), (3, 1, 72)],
    [(0, 2, 70), (2, 2, 73)],
    [(0, 2, 72), (2, 2, 76)],
    [(0, 2, 77), (2, 2, 72)],
    [(0, 2, 75), (2, 2, 72)],
    [(0, 3, 73), (3, 1, 70)],
    [(0, 2, 76), (2, 2, 72)],
  ];
  const bLine = <List<Note>>[
    [(0, 2, 77), (2, 2, 80)],
    [(0, 2, 77), (2, 2, 73)],
    [(0, 2, 72), (2, 2, 77)],
    [(0, 2, 76), (2, 2, 79)],
    [(0, 2, 80), (2, 1, 77), (3, 1, 73)],
    [(0, 4, 76)],
  ];
  void voices(double t, double d, int n, double v) =>
      choir(m, t, n, d, v, attack: .45, release: 1.2, gain: .2);
  // First time: the choir alone.
  s.melody(2, aLine, (t, d, n) => voices(t, d, n, .9), legato: 1);
  // Second time: the flute takes the tune, the choir hums it below.
  s.melody(10, aLine, (t, d, n) {
    flute(m, t, n + 12, d, .8, rev: .6);
    voices(t, d, n - 12, .5);
  });
  // B: both together, an octave apart.
  s.melody(18, bLine, (t, d, n) {
    voices(t, d, n - 12, .85);
    flute(m, t, n, d, .85, rev: .6);
  }, legato: 1);
  cymbal(m, s.at(18, 0), .3, swell: true, length: 2.5);
  return m.finish(reverb: .42, room: .9, damp: .3, rms: .12);
}
