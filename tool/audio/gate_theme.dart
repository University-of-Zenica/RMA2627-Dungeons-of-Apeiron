// The Gate Theme: a menu theme built on one hero motif (A-D-E-F, E-C-D)
// that starts on a lone lute and grows into a full anthem, then falls back
// to the lute so the loop joins up. Kept in the low and middle range.
// The menus' theme (title.m4a).
import 'dart:typed_data';

import 'room_tracks.dart' show Chord, Note, Song, ma, mi;
import 'synth.dart';

/// The motif, two bars.
const motif = <List<Note>>[
  [(0, 1, 57), (1, 1, 62), (2, .5, 64), (2.5, 1.5, 65)],
  [(0, 1, 64), (1, 1, 60), (2, 2, 62)],
];

/// The motif carried on into an eight-bar tune.
const tune = <List<Note>>[
  ...motif,
  [(0, 1, 62), (1, 1, 65), (2, .5, 67), (2.5, 1.5, 69)],
  [(0, 2, 67), (2, 1, 65), (3, 1, 64)],
  [(0, 1, 62), (1, 1, 65), (2, 2, 70)],
  [(0, 2, 69), (2, 1, 67), (3, 1, 65)],
  [(0, 1, 67), (1, 1, 62), (2, 1, 65), (3, 1, 67)],
  [(0, 3, 64), (3, 1, 61)],
];

/// A darker middle: the low horns lead.
const bridge = <List<Note>>[
  [(0, 2, 62), (2, 2, 65)],
  [(0, 2, 67), (2, 2, 62)],
  [(0, 3, 65), (3, 1, 64)],
  [(0, 4, 61)],
  [(0, 2, 62), (2, 1, 65), (3, 1, 70)],
  [(0, 2, 67), (2, 2, 64)],
  [(0, 2, 65), (2, 2, 62)],
  [(0, 4, 64)],
];

Float64List gateTheme() {
  final s = Song(bpm: 92, beatsPerBar: 4, bars: 34, seed: 707);
  final m = s.m;
  final tuneChords = [
    mi(38),
    ma(36),
    mi(38),
    mi(38),
    ma(34),
    ma(41),
    mi(43),
    ma(45),
  ];
  final bridgeChords = [
    ma(34),
    mi(43),
    mi(38),
    ma(45),
    ma(34),
    ma(36),
    mi(38),
    ma(45),
  ];
  // intro 4 | tune 8 (lute) | tune 8 (anthem) | bridge 8 | finale 4 | out 2
  final chords = <Chord>[
    mi(38),
    ma(36),
    mi(38),
    ma(36),
    ...tuneChords,
    ...tuneChords,
    ...bridgeChords,
    mi(38),
    ma(36),
    mi(38),
    ma(45),
    mi(38),
    ma(36),
  ];
  const intro = 0, verse = 4, anthem = 12, middle = 20, finale = 28;
  const outro = 32;

  wind(m, 0, s.bars * s.barLen + 4, .35, rate: .05);

  for (var i = 0; i < s.bars; i++) {
    final c = chords[i];
    final t0 = s.at(i, 0);
    final big = i >= anthem && i < outro;
    // A low drone under everything.
    strings(
      m,
      t0,
      c.root,
      s.barLen,
      i < verse || i >= outro ? .55 : .85,
      attack: .4,
      release: 1,
      cutoff: 420,
      voices: 2,
      gain: .24,
      rev: .3,
    );
    // Dark pad from the tune on.
    if (i >= verse - 2) {
      for (final iv in [12, 12 + c.third, 19]) {
        strings(
          m,
          t0,
          c.root + iv,
          s.barLen,
          big ? .6 : .45,
          attack: .7,
          release: 1.2,
          cutoff: big ? 1000 : 700,
          gain: .08,
          rev: .55,
        );
      }
    }
    // Low harp in eighths, the walking heartbeat.
    if (i >= verse && i < outro) {
      final shape = [0, 7, 12, 12 + c.third, 19, 12, 7, 12 + c.third];
      for (var k = 0; k < 8; k++) {
        pluck(
          m,
          s.human(s.at(i, k * .5), .005),
          c.root + 12 + shape[k],
          k == 0 ? .65 : .45,
          bright: .45,
          length: 1.6,
          rev: .4,
        );
      }
    }
    // Drums: a quiet frame drum in the tune, a war march in the anthem.
    if (i >= verse && i < anthem) {
      frameDrum(m, s.at(i, 0), .35);
      frameDrum(m, s.at(i, 2), .25);
    }
    if (big) {
      taiko(m, t0, .6, pitch: 46);
      taiko(m, s.at(i, 2), .42, pitch: 46);
      frameDrum(m, s.at(i, 1), .35);
      frameDrum(m, s.at(i, 3), .35);
      frameDrum(m, s.at(i, 3.5), .2);
      if (i >= middle) snare(m, s.at(i, 3), .14);
    }
    // A deep gong to open each part.
    if (i == intro || i == verse || i == anthem || i == middle || i == finale) {
      bell(m, t0, 38, .55, length: 6, rev: .6);
    }
  }

  void lute(double t, double d, int n, double v) =>
      pluck(m, t, n, v, bright: .7, length: 2.2, rev: .45, pos: .14);
  void cello(double t, double d, int n, double v) => strings(
    m,
    t,
    n,
    d,
    v,
    attack: .12,
    release: .7,
    cutoff: 1500,
    voices: 2,
    detune: .003,
    vibrato: .005,
    gain: .22,
    rev: .5,
  );
  void voices(double t, double d, int n, double v) =>
      choir(m, t, n, d, v, dark: true, attack: .2, release: .9, gain: .2);
  void horns(double t, double d, int n, double v) =>
      brass(m, t, n, d, v, gain: .24, rev: .4);

  // Intro: the motif alone on a lute, then again over the strings.
  s.melody(intro, motif, (t, d, n) => lute(t, d, n, .85));
  s.melody(intro + 2, motif, (t, d, n) => lute(t, d, n, .8));
  // The tune: lute, with a cello answering an octave below.
  s.melody(verse, tune, (t, d, n) {
    lute(t, d, n, .9);
    cello(t, d, n - 12, .55);
  });
  // The anthem: low choir sings it, horns double it an octave down,
  // the cello carries it on top.
  s.melody(anthem, tune, (t, d, n) {
    voices(t, d, n - 12, .9);
    horns(t, d, n - 12, .7);
    cello(t, d, n, .7);
  }, legato: .96);
  // Bridge: the horns lead, the choir holds the chords.
  s.melody(middle, bridge, (t, d, n) {
    horns(t, d, n - 12, .9);
    cello(t, d, n - 12, .5);
  }, legato: .9);
  for (var i = middle; i < finale; i++) {
    final c = chords[i];
    voices(s.at(i, 0), s.barLen, c.root + 12, .55);
    voices(s.at(i, 0), s.barLen, c.root + 12 + c.third, .45);
  }
  // Finale: the motif twice with everything.
  for (final at in [finale, finale + 2]) {
    s.melody(at, motif, (t, d, n) {
      voices(t, d, n - 12, 1);
      horns(t, d, n - 12, .85);
      cello(t, d, n, .8);
      lute(t, d, n, .7);
    }, legato: .96);
  }
  // Out: the lute alone again, leading back to the start.
  s.melody(outro, motif, (t, d, n) => lute(t, d, n, .75));

  // Swells into the anthem and the finale (soft, low).
  for (final bar in [anthem, finale]) {
    cymbal(m, s.at(bar, 0), .25, swell: true, length: 2.5);
  }

  return m.finish(reverb: .36, room: .88, damp: .45, rms: .13);
}
