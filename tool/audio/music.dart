// The game's generated music, by file name in assets/audio/music/.
// Boss and superboss tracks are downloaded ones (tool/import_music.dart).
import 'dart:typed_data';

import 'dark_adventure.dart';
import 'gate_theme.dart';
import 'room_tracks.dart';

final soundtrack = <String, Float64List Function()>{
  // Calm rooms, one per ten-room stretch, darkening as you go deeper.
  'room_1': emberHalls,
  'room_2': darkAdventure,
  'room_3': ironMarch,
  'room_4': waltz,
  'room_5': sunkenCrypt,
  // Shrines, treasure rooms and other side rooms.
  'room_side': moonlitRite,
  // The menus.
  'title': gateTheme,
};
