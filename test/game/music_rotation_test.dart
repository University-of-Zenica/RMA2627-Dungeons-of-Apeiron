import 'dart:io';

import 'package:dungeons_of_apeiron/game/art/sfx.dart';
import 'package:dungeons_of_apeiron/game/generation/dungeon_generator.dart';
import 'package:dungeons_of_apeiron/game/generation/room_blueprint.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  List<String> tracksFor(RoomPurpose purpose, String Function(int) pick) => [
    for (var i = 0; i < 500; i++)
      if (DungeonGenerator.purposeFor(i) == purpose) pick(i),
  ];

  test('bosses use all five themes in turn', () {
    final bosses = tracksFor(RoomPurpose.boss, Music.bossTrack);
    expect(bosses.take(6), [
      'boss_1',
      'boss_2',
      'boss_3',
      'boss_4',
      'boss_5',
      'boss_1',
    ]);
    expect(bosses.toSet().length, 5);
  });

  test('superbosses rotate through three themes', () {
    final supers = tracksFor(RoomPurpose.superboss, Music.superTrack);
    expect(supers.take(4), [
      'superboss_1',
      'superboss_2',
      'superboss_3',
      'superboss_1',
    ]);
  });

  test('calm themes change every ten rooms', () {
    expect(
      [for (var b = 0; b < 6; b++) Music.roomTrack(b * 10)],
      ['room_1', 'room_2', 'room_3', 'room_4', 'room_5', 'room_1'],
    );
  });

  test('every track the game can ask for exists', () {
    final names = {
      Music.titleTrack,
      Music.sideTrack,
      for (var i = 0; i < 500; i++) ...[
        Music.roomTrack(i),
        Music.bossTrack(i),
        Music.superTrack(i),
      ],
    };
    for (final n in names) {
      expect(File('assets/audio/music/$n.m4a').existsSync(), isTrue, reason: n);
    }
  });
}
