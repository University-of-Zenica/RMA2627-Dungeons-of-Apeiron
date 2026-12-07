import 'package:dungeons_of_apeiron/game/world/test_room.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final room = TestRoom.build();

  test('player is stopped by the outer wall', () {
    final p = room.move(const Offset(60, 200), const Offset(-20, 0), 11);
    expect(p.dx, 60); // wall tile 0 spans x 0..32, so x-11 would overlap
  });

  test('player slides along a wall on the free axis', () {
    final p = room.move(const Offset(60, 200), const Offset(-20, 5), 11);
    expect(p.dx, 60);
    expect(p.dy, 205);
  });

  test('open floor allows free movement', () {
    final p = room.move(const Offset(300, 200), const Offset(10, -10), 11);
    expect(p, const Offset(310, 190));
  });
}
