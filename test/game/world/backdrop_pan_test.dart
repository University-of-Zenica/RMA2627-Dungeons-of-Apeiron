import 'package:dungeons_of_apeiron/ui/dungeon_backdrop.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the menu backdrop pans at an even speed and rests at the ends', () {
    const spare = 450.0;
    expect(DungeonScenePainter.panAt(0, spare), 0);
    // No crawl near the turns: equal steps everywhere along the way.
    final step =
        DungeonScenePainter.panAt(5, spare) -
        DungeonScenePainter.panAt(4.9, spare);
    for (var t = 4.9; t < 50; t += 3.3) {
      final d =
          DungeonScenePainter.panAt(t + .1, spare) -
          DungeonScenePainter.panAt(t, spare);
      expect(d, closeTo(step, 1e-9));
    }
    final travel = spare / 9;
    expect(DungeonScenePainter.panAt(4 + travel + 1, spare), 1);
    expect(
      DungeonScenePainter.panAt(2 * (4 + travel), spare),
      closeTo(0, 1e-9),
    );
    expect(DungeonScenePainter.panAt(10, 0), 0);
  });
}
