// The game's soundtrack, composed in code. Each piece loops seamlessly.
import 'dart:typed_data';

import 'package:dungeons_of_apeiron/game/generation/seeded_random.dart';

import 'synth.dart';

/// One melody note: start and length in beats, pitch as a scale degree.
typedef Tone = ({double beat, double len, int degree});

const _cells4 = [
  [1.0, 1.0, 2.0],
  [1.5, .5, 1.0, 1.0],
  [2.0, 1.0, 1.0],
  [.5, .5, 1.0, 2.0],
  [3.0, 1.0],
  [1.0, .5, .5, 2.0],
  [2.0, 2.0],
];
const _cells3 = [
  [2.0, 1.0],
  [1.0, 1.0, 1.0],
  [1.5, .5, 1.0],
  [3.0],
  [1.0, 2.0],
];

/// A [bars]-bar phrase that walks the scale and lands on chord tones at
/// the start of each bar; the last bar rests on the chord's root.
List<Tone> phrase(
  SeededRandom r, {
  required int bars,
  required int beatsPerBar,
  required List<int> chords,
  int low = -2,
  int high = 9,
}) {
  final cells = beatsPerBar == 3 ? _cells3 : _cells4;
  final out = <Tone>[];
  var deg = chords.first + 2 * r.nextInt(2);
  const steps = [-2, -1, -1, -1, 0, 1, 1, 1, 2, 3, -3];
  for (var bar = 0; bar < bars; bar++) {
    final chord = chords[bar % chords.length];
    final last = bar == bars - 1;
    final cell = last
        ? [beatsPerBar.toDouble()]
        : cells[r.nextInt(cells.length)];
    var beat = bar * beatsPerBar.toDouble();
    for (var i = 0; i < cell.length; i++) {
      if (i == 0) {
        // Snap to the nearest chord tone.
        final tones = [
          for (final o in [-7, 0, 7])
            for (final s in [0, 2, 4]) chord + s + o,
        ];
        tones.sort((a, b) => (a - deg).abs().compareTo((b - deg).abs()));
        deg = last ? _nearest(chord, deg) : tones.first;
      } else {
        deg += steps[r.nextInt(steps.length)];
      }
      deg = deg.clamp(low, high);
      // Now and then a rest instead of a note, for breath.
      if (i > 0 && r.chance(.1)) {
        beat += cell[i];
        continue;
      }
      out.add((beat: beat, len: cell[i], degree: deg));
      beat += cell[i];
    }
  }
  return out;
}

int _nearest(int root, int deg) {
  var best = root;
  for (final o in [-14, -7, 0, 7, 14]) {
    if ((root + o - deg).abs() < (best - deg).abs()) best = root + o;
  }
  return best;
}

/// Calm, ominous exploration music.
class RoomPiece {
  const RoomPiece({
    required this.seed,
    required this.scale,
    required this.bpm,
    required this.progression,
    this.beatsPerBar = 4,
    this.lead = 'flute',
    this.bells = false,
    this.choirs = false,
    this.drums = false,
    this.arp = const [0, 1, 2, 3, 2, 1, 0, 1],
  });
  final int seed;
  final Scale scale;
  final double bpm;
  final List<int> progression;
  final int beatsPerBar;
  final String lead;
  final bool bells, choirs, drums;
  final List<int> arp;

  Float64List render() {
    const bars = 24;
    final spb = 60 / bpm;
    final barLen = spb * beatsPerBar;
    final seconds = bars * barLen;
    final m = Mix(seconds, tail: 6, seed: seed);
    final r = SeededRandom(seed * 31 + 7);
    int chordAt(int bar) => progression[(bar ~/ 2) % progression.length];
    final root = scale.root;

    wind(m, 0, seconds + 5, .22);
    // A low drone, renewed every eight bars with long overlaps.
    for (var b = 0; b < bars; b += 8) {
      for (final n in [root - 12, root - 5]) {
        strings(
          m,
          b * barLen,
          n,
          8 * barLen + 1.5,
          .9,
          attack: 3,
          release: 4,
          cutoff: 520,
          gain: .12,
          rev: .35,
        );
      }
    }
    // Chord pad.
    for (var b = 0; b < bars; b += 2) {
      for (final n in scale.triad(chordAt(b))) {
        strings(
          m,
          b * barLen + m.jitter(.03),
          n,
          2 * barLen,
          .8,
          attack: 1.4,
          release: 2.2,
          cutoff: 950,
          gain: .055,
          rev: .6,
        );
      }
      if (choirs && b >= 16) {
        for (final n in scale.triad(chordAt(b))) {
          choir(m, b * barLen, n, 2 * barLen, .8, dark: true, gain: .07);
        }
      }
    }
    // Lute: sparse in the first section, flowing after.
    for (var b = 0; b < bars; b++) {
      final tones = scale.triad(chordAt(b));
      final ext = [tones[0], tones[1], tones[2], tones[0] + 12, tones[1] + 12];
      final t0 = b * barLen;
      if (b < 8) {
        pluck(
          m,
          t0 + m.jitter(.01),
          tones[0] - 12,
          .5 + m.jitter(.05),
          bright: .5,
        );
        if (b.isOdd) {
          pluck(
            m,
            t0 + 2 * spb + m.jitter(.01),
            tones[2] - 12,
            .35,
            bright: .4,
          );
        }
        continue;
      }
      final steps = beatsPerBar * 2;
      for (var s = 0; s < steps; s++) {
        if (r.chance(.12) && s != 0) continue;
        final note = ext[arp[s % arp.length] % ext.length];
        final accent = s == 0 ? .62 : (s.isEven ? .45 : .34);
        pluck(
          m,
          t0 + s * spb / 2 + m.jitter(.012),
          note,
          accent + m.jitter(.06),
          bright: .65,
        );
      }
    }
    // The tune: A A' over the middle, B A over the end.
    final chords = [for (var b = 0; b < 4; b++) chordAt(b)];
    final a = phrase(r, bars: 4, beatsPerBar: beatsPerBar, chords: chords);
    final bPart = phrase(r, bars: 4, beatsPerBar: beatsPerBar, chords: chords);
    void play(List<Tone> tones, int bar) {
      for (final t in tones) {
        final at = (bar * beatsPerBar + t.beat) * spb + m.jitter(.012);
        final note = scale.note(t.degree) + 12;
        final dur = t.len * spb * .92;
        final vel = .75 + m.jitter(.08);
        if (lead == 'flute') {
          flute(m, at, note, dur, vel);
        } else {
          strings(
            m,
            at,
            note,
            dur,
            vel * .9,
            attack: .09,
            release: .35,
            cutoff: 2300,
            voices: 1,
            vibrato: .006,
            gain: .19,
            rev: .45,
          );
        }
      }
    }

    play(a, 8);
    play(a, 12);
    play(bPart, 16);
    play(a, 20);
    if (bells) {
      for (final b in [0, 8, 16, 20]) {
        bell(m, b * barLen + .02, root - 12, .8);
      }
    }
    if (drums) {
      for (var b = 8; b < bars; b++) {
        final t0 = b * barLen;
        frameDrum(m, t0 + m.jitter(.008), b < 16 ? .5 : .75);
        if (b >= 16) {
          frameDrum(m, t0 + (beatsPerBar - 1.5) * spb + m.jitter(.008), .45);
          if (r.chance(.4)) frameDrum(m, t0 + (beatsPerBar - .5) * spb, .3);
        }
      }
    }
    return m.finish(reverb: .38, room: .9, damp: .35, rms: .11);
  }
}

/// Boss fights: drums, driving strings and brass.
class BossPiece {
  const BossPiece({
    required this.seed,
    required this.scale,
    required this.bpm,
    required this.progression,
    this.ostinato = const [0, 0, 7, 0, 8, 0, 7, 5],
  });
  final int seed;
  final Scale scale;
  final double bpm;
  final List<int> progression;
  final List<int> ostinato;

  Float64List render() {
    const bars = 24;
    final spb = 60 / bpm;
    final barLen = spb * 4;
    final seconds = bars * barLen;
    final m = Mix(seconds, tail: 5, seed: seed);
    final r = SeededRandom(seed * 17 + 3);
    int chordAt(int bar) => progression[(bar ~/ 2) % progression.length];

    for (var b = 0; b < bars; b++) {
      final t0 = b * barLen;
      final chord = scale.triad(chordAt(b));
      final section = b ~/ 8;
      // Drums.
      if (b % 8 == 0) {
        taiko(m, t0, 1, pitch: 44);
        cymbal(m, t0, .8);
      }
      final pattern = section == 0
          ? const [(0.0, .9), (1.5, .45), (2.0, .75), (3.0, .7), (3.5, .45)]
          : const [
              (0.0, 1.0),
              (.75, .4),
              (1.5, .6),
              (2.0, .85),
              (2.75, .4),
              (3.0, .75),
              (3.5, .6),
            ];
      for (final (beat, vel) in pattern) {
        taiko(m, t0 + beat * spb + m.jitter(.006), vel + m.jitter(.05));
      }
      if (b % 8 == 7) {
        for (var s = 0; s < 8; s++) {
          snare(m, t0 + (2 + s * .25) * spb, .35 + s * .07);
        }
        cymbal(m, t0 + barLen, .6, swell: true, length: barLen / 2);
      }
      // Ostinato in the low strings.
      for (var s = 0; s < 8; s++) {
        final note = chord[0] - 12 + ostinato[s];
        strings(
          m,
          t0 + s * spb / 2,
          note,
          spb * .42,
          s == 0 ? 1 : .8,
          attack: .008,
          release: .1,
          cutoff: 1500,
          gain: .2,
          voices: 2,
          rev: .2,
          vibrato: 0,
        );
      }
      // Pedal note.
      if (b.isEven) {
        strings(
          m,
          t0,
          chord[0] - 24,
          2 * barLen,
          .9,
          attack: .3,
          release: .6,
          cutoff: 380,
          gain: .16,
          rev: .2,
        );
      }
      // Brass stabs on chord changes in the opening, choir after.
      if (b.isEven && section == 0) {
        for (final n in chord) {
          brass(m, t0, n, spb * 1.4, .85, gain: .13);
        }
      }
      if (b.isEven && section > 0) {
        for (final n in chord) {
          choir(m, t0, n, 2 * barLen, .9, gain: .09, attack: .4);
        }
      }
    }
    final chords = [for (var b = 0; b < 4; b++) chordAt(b)];
    final a = phrase(
      r,
      bars: 4,
      beatsPerBar: 4,
      chords: chords,
      low: 0,
      high: 9,
    );
    final c = phrase(
      r,
      bars: 4,
      beatsPerBar: 4,
      chords: chords,
      low: 0,
      high: 9,
    );
    void play(List<Tone> tones, int bar, {bool doubled = false}) {
      for (final t in tones) {
        final at = (bar * 4 + t.beat) * spb + m.jitter(.006);
        final note = scale.note(t.degree) + 12;
        final dur = t.len * spb * .88;
        brass(m, at, note, dur, .8 + m.jitter(.05));
        if (doubled) brass(m, at, note - 12, dur, .7, gain: .15);
      }
    }

    play(a, 8);
    play(a, 12);
    play(c, 16, doubled: true);
    play(a, 20, doubled: true);
    return m.finish(reverb: .26, room: .8, damp: .4, rms: .15);
  }
}

/// Superbosses: faster, heavier, a dark choir and bells.
class SuperPiece {
  const SuperPiece({
    required this.seed,
    required this.scale,
    required this.bpm,
    required this.progression,
  });
  final int seed;
  final Scale scale;
  final double bpm;
  final List<int> progression;

  Float64List render() {
    const bars = 32;
    final spb = 60 / bpm;
    final barLen = spb * 4;
    final seconds = bars * barLen;
    final m = Mix(seconds, tail: 5, seed: seed);
    final r = SeededRandom(seed * 13 + 5);
    int chordAt(int bar) => progression[(bar ~/ 2) % progression.length];
    final root = scale.root;

    for (var b = 0; b < bars; b++) {
      final t0 = b * barLen;
      final chord = scale.triad(chordAt(b));
      final section = b ~/ 8;
      if (b % 4 == 0) {
        taiko(m, t0, 1.1, pitch: 40);
        cymbal(m, t0, section == 0 ? .6 : 1);
      }
      if (b % 8 == 7) {
        cymbal(m, t0 + barLen, .8, swell: true, length: barLen);
        for (var s = 0; s < 16; s++) {
          snare(m, t0 + s * spb / 4, .25 + s * .04);
        }
      }
      // Eighth-note war drums with deep hits on 1 and 3.
      for (var s = 0; s < 8; s++) {
        final strong = s == 0 || s == 4;
        if (section == 0 && !strong && s.isOdd) continue;
        taiko(
          m,
          t0 + s * spb / 2 + m.jitter(.005),
          (strong ? .95 : .5) + m.jitter(.06),
          pitch: strong ? 46 : 62,
        );
      }
      if (section >= 2) {
        snare(m, t0 + spb, .7);
        snare(m, t0 + 3 * spb, .75);
      }
      // Sixteenth-note bass.
      for (var s = 0; s < 16; s++) {
        final up = s % 4 == 3 ? 1 : 0;
        strings(
          m,
          t0 + s * spb / 4,
          chord[0] - 24 + 12 * up,
          spb * .2,
          s % 4 == 0 ? 1 : .75,
          attack: .005,
          release: .06,
          cutoff: 900,
          gain: .22,
          voices: 2,
          rev: .12,
          vibrato: 0,
        );
      }
      // Dark choir throughout, a bell tolling in the opening.
      if (b.isEven) {
        for (final n in chord) {
          choir(
            m,
            t0,
            n,
            2 * barLen,
            section == 0 ? .75 : 1,
            gain: .11,
            attack: .35,
            dark: section < 2,
          );
        }
        choir(m, t0, chord[0] - 12, 2 * barLen, .9, gain: .08, dark: true);
      }
      if (section == 0) bell(m, t0, root - 24, .9, length: 5);
      // Tremolo high strings in the third section.
      if (section == 2) {
        for (var s = 0; s < 16; s++) {
          strings(
            m,
            t0 + s * spb / 4,
            chord[2] + 12,
            spb * .2,
            .6,
            attack: .004,
            release: .05,
            cutoff: 3200,
            gain: .06,
            voices: 2,
            rev: .4,
            vibrato: 0,
          );
        }
      }
    }
    final chords = [for (var b = 0; b < 4; b++) chordAt(b)];
    final a = phrase(
      r,
      bars: 4,
      beatsPerBar: 4,
      chords: chords,
      low: 0,
      high: 10,
    );
    final b2 = phrase(
      r,
      bars: 4,
      beatsPerBar: 4,
      chords: chords,
      low: 2,
      high: 11,
    );
    void play(List<Tone> tones, int bar) {
      for (final t in tones) {
        final at = (bar * 4 + t.beat) * spb + m.jitter(.005);
        final note = scale.note(t.degree) + 12;
        final dur = t.len * spb * .86;
        brass(m, at, note, dur, .9, gain: .19);
        brass(m, at, note - 12, dur, .8, gain: .16);
      }
    }

    play(a, 8);
    play(a, 12);
    play(b2, 24);
    play(a, 28);
    // Stabs off the beat in the third section.
    for (var b = 16; b < 24; b++) {
      final chord = scale.triad(chordAt(b));
      for (final beat in [1.5, 3.5]) {
        for (final n in chord) {
          brass(m, (b * 4 + beat) * spb, n, spb * .4, .9, gain: .1);
        }
      }
    }
    return m.finish(reverb: .24, room: .82, damp: .45, rms: .17);
  }
}

/// Everything the game plays, by file name.
final soundtrack = <String, Float64List Function()>{
  'room_1': () => const RoomPiece(
    seed: 101,
    scale: Scale(50, dorian), // D dorian
    bpm: 66,
    progression: [0, 5, 6, 0],
    lead: 'flute',
  ).render(),
  'room_2': () => const RoomPiece(
    seed: 202,
    scale: Scale(52, phrygian), // E phrygian
    bpm: 58,
    beatsPerBar: 3,
    progression: [0, 1, 5, 0],
    lead: 'fiddle',
    bells: true,
    choirs: true,
    arp: [0, 2, 1, 3, 2, 1],
  ).render(),
  'room_3': () => const RoomPiece(
    seed: 303,
    scale: Scale(45, aeolian), // A aeolian
    bpm: 74,
    progression: [0, 6, 5, 4],
    lead: 'flute',
    drums: true,
    arp: [0, 2, 1, 2, 3, 2, 1, 2],
  ).render(),
  'room_4': () => const RoomPiece(
    seed: 404,
    scale: Scale(49, aeolian), // C# aeolian
    bpm: 54,
    progression: [0, 3, 5, 4],
    lead: 'fiddle',
    bells: true,
    choirs: true,
    arp: [0, 1, 2, 4, 2, 1, 0, 2],
  ).render(),
  // The menus: slow and solemn, a long breath before the descent.
  'title': () => const RoomPiece(
    seed: 909,
    scale: Scale(50, aeolian), // D aeolian
    bpm: 60,
    progression: [0, 5, 3, 4],
    lead: 'fiddle',
    bells: true,
    choirs: true,
    drums: true,
    arp: [0, 2, 4, 2, 1, 2, 3, 2],
  ).render(),
  'boss_1': () => const BossPiece(
    seed: 11,
    scale: Scale(50, harmonicMinor), // D
    bpm: 122,
    progression: [0, 5, 3, 4],
  ).render(),
  'boss_2': () => const BossPiece(
    seed: 22,
    scale: Scale(52, harmonicMinor), // E
    bpm: 128,
    progression: [0, 3, 5, 4],
    ostinato: [0, 7, 0, 8, 0, 7, 3, 2],
  ).render(),
  'boss_3': () => const BossPiece(
    seed: 33,
    scale: Scale(48, harmonicMinor), // C
    bpm: 134,
    progression: [0, 5, 1, 4],
    ostinato: [0, 0, 3, 0, 5, 3, 7, 5],
  ).render(),
  'superboss_1': () => const SuperPiece(
    seed: 71,
    scale: Scale(52, phrygian), // E phrygian
    bpm: 148,
    progression: [0, 1, 0, 6],
  ).render(),
  'superboss_2': () => const SuperPiece(
    seed: 72,
    scale: Scale(50, harmonicMinor), // D
    bpm: 156,
    progression: [0, 5, 1, 4],
  ).render(),
};
