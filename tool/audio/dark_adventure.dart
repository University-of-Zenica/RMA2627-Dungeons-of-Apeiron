// Dark Adventure: D minor, 96 BPM. Harp, flute and strings over taiko; the
// first track in this style.
import 'dart:typed_data';

import 'synth.dart';

const _bpm = 96.0;
const _beat = 60 / _bpm;

/// A chord: bass root (MIDI, octave 2) and whether it is minor.
typedef Chord = ({int root, bool minor});

const Chord dm = (root: 38, minor: true);
const Chord bb = (root: 34, minor: false);
const Chord f = (root: 41, minor: false);
const Chord c = (root: 36, minor: false);
const Chord gm = (root: 43, minor: true);
const Chord a = (root: 45, minor: false); // harmonic-minor dominant
const Chord eb = (root: 39, minor: false); // dark flat-two colour

/// Melody notes in one bar: (beat, length, MIDI note).
typedef Bar = List<(double, double, int)>;

const _verse = <Bar>[
  [(0, 1.5, 69), (1.5, .5, 74), (2, 1, 76), (3, 1, 77)],
  [(0, 1.5, 76), (1.5, .5, 74), (2, 2, 74)],
  [(0, 1, 72), (1, 1, 69), (2, 1, 72), (3, 1, 77)],
  [(0, 2, 76), (2, 1, 74), (3, 1, 72)],
  [(0, 1.5, 69), (1.5, .5, 74), (2, 1, 76), (3, 1, 77)],
  [(0, 1.5, 79), (1.5, .5, 77), (2, 2, 74)],
  [(0, 1, 70), (1, 1, 74), (2, 1, 79), (3, 1, 77)],
  [(0, 1, 76), (1, 1, 73), (2, 2, 69)],
];

const _bridge = <Bar>[
  [(0, 2, 67), (2, 1, 70), (3, 1, 74)],
  [(0, 2, 77), (2, 1, 76), (3, 1, 74)],
  [(0, 1.5, 74), (1.5, .5, 72), (2, 1, 70), (3, 1, 69)],
  [(0, 3, 69), (3, 1, 72)],
  [(0, 1, 70), (1, 1, 74), (2, 2, 79)],
  [(0, 1, 77), (1, 1, 81), (2, 1, 77), (3, 1, 74)],
  [(0, 2, 75), (2, 1, 74), (3, 1, 70)],
  [(0, 2, 73), (2, 1, 76), (3, 1, 69)],
];

const _verseChords = [dm, bb, f, c, dm, bb, gm, a];
const _bridgeChords = [gm, dm, bb, f, gm, dm, eb, a];
const _introChords = [dm, bb, dm, a];
const _turnChords = [dm, bb, gm, a];

Float64List darkAdventure() {
  // Sections: intro 4, verse 8, verse again 8, bridge 8, turnaround 4.
  final chords = [
    ..._introChords,
    ..._verseChords,
    ..._verseChords,
    ..._bridgeChords,
    ..._turnChords,
  ];
  final bars = chords.length;
  final barLen = 4 * _beat;
  final m = Mix(bars * barLen, tail: 6, seed: 4242);
  double at(int bar, double beat) => (bar * 4 + beat) * _beat;

  for (var b = 0; b < bars; b++) {
    final ch = chords[b];
    final third = ch.minor ? 3 : 4;
    final t0 = at(b, 0);
    final section = b < 4
        ? 'intro'
        : b < 12
        ? 'verse'
        : b < 20
        ? 'verse2'
        : b < 28
        ? 'bridge'
        : 'turn';

    // Bass: a low bowed note, re-struck mid-bar in the busier parts.
    final busy = section != 'intro' && section != 'turn';
    strings(
      m,
      t0,
      ch.root,
      busy ? barLen * .48 : barLen * .95,
      .9,
      attack: .05,
      release: .5,
      cutoff: 420,
      voices: 2,
      gain: .3,
      rev: .2,
    );
    if (busy) {
      strings(
        m,
        at(b, 2),
        ch.root + (b.isEven ? 0 : 7),
        barLen * .45,
        .75,
        attack: .05,
        release: .5,
        cutoff: 420,
        voices: 2,
        gain: .3,
        rev: .2,
      );
    }

    // Pad: the chord, held and dark.
    for (final iv in [12, 12 + third, 19]) {
      strings(
        m,
        t0,
        ch.root + iv,
        barLen,
        .55,
        attack: .6,
        release: 1.2,
        cutoff: section == 'bridge' ? 1300 : 850,
        gain: .09,
        rev: .55,
      );
    }

    // Harp arpeggio in eighths: the heartbeat of the piece.
    final r = ch.root + 12;
    final arp = [0, 7, 12, 12 + third, 19, 12, 7, 12 + third];
    for (var i = 0; i < 8; i++) {
      final accent = i == 0 ? 1.0 : (i.isEven ? .78 : .6);
      pluck(
        m,
        at(b, i * .5) + m.jitter(.006),
        r + arp[i],
        accent * (section == 'intro' ? .55 : .7),
        bright: .55,
        length: 1.8,
        rev: .45,
      );
    }

    // Percussion, light like a distant march.
    if (busy) {
      taiko(m, t0 + m.jitter(.004), .42, pitch: 50);
      taiko(m, at(b, 2.5) + m.jitter(.004), .26, pitch: 50);
      frameDrum(m, at(b, 1) + m.jitter(.005), .4);
      frameDrum(m, at(b, 3) + m.jitter(.005), .4);
      frameDrum(m, at(b, 3.5) + m.jitter(.005), .22);
      if (section == 'bridge') snare(m, at(b, 2) + m.jitter(.004), .16);
    } else if (section == 'turn') {
      taiko(m, t0, .3, pitch: 46);
    }

    // Melody.
    Bar? line;
    if (section == 'verse' || section == 'verse2') line = _verse[(b - 4) % 8];
    if (section == 'bridge') line = _bridge[b - 20];
    if (line != null) {
      for (final (beat, len, note) in line) {
        final t = at(b, beat) + m.jitter(.008);
        final d = len * _beat * .92;
        flute(m, t, note, d, section == 'bridge' ? .85 : .95, rev: .5);
        // Second time round, low strings answer an octave below.
        if (section == 'verse2') {
          strings(
            m,
            t,
            note - 12,
            d,
            .7,
            attack: .12,
            release: .6,
            cutoff: 1800,
            voices: 2,
            gain: .11,
            rev: .5,
          );
        }
      }
    }

    // A wordless choir carries the bridge.
    if (section == 'bridge') {
      for (final iv in [24, 24 + third]) {
        choir(m, t0, ch.root + iv, barLen, .6, dark: true, gain: .1);
      }
    }

    // Bells mark the intro and the turn back.
    if ((section == 'intro' || section == 'turn') && b.isEven) {
      bell(m, t0, ch.root + 36, .5, length: 6);
    }
  }

  // Swells into the verse and into the bridge.
  cymbal(m, at(4, 0), .5, swell: true, length: 2.4);
  cymbal(m, at(4, 0), .35);
  cymbal(m, at(20, 0), .5, swell: true, length: 2.4);
  cymbal(m, at(20, 0), .35);

  return m.finish(reverb: .32, room: .84, damp: .35, rms: .13);
}
