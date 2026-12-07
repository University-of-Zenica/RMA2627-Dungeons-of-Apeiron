/// Deterministic PRNG (mulberry32). Same seed → same sequence on every device.
/// All generation code must use this instead of `dart:math` `Random()`.
class SeededRandom {
  SeededRandom(int seed) : _state = seed & _mask;

  /// Derives an independent stream from [seed] and any number of [parts]
  /// (e.g. room index, purpose), so rooms never depend on generation order.
  factory SeededRandom.derived(int seed, List<int> parts) {
    var h = (seed & _mask) ^ 0x9E3779B9;
    for (final p in parts) {
      h = ((h ^ (p & _mask)) * 0x01000193) & _mask;
      h = (h ^ (h >> 15)) & _mask;
    }
    return SeededRandom(h);
  }

  static const _mask = 0xFFFFFFFF;
  int _state;

  int _next32() {
    _state = (_state + 0x6D2B79F5) & _mask;
    var t = _state;
    t = ((t ^ (t >> 15)) * (t | 1)) & _mask;
    t ^= (t + (((t ^ (t >> 7)) * (t | 61)) & _mask)) & _mask;
    return (t ^ (t >> 14)) & _mask;
  }

  /// Integer in `[0, max)`.
  int nextInt(int max) {
    assert(max > 0);
    return _next32() % max;
  }

  /// Double in `[0, 1)`.
  double nextDouble() => _next32() / 4294967296.0;

  bool chance(double probability) => nextDouble() < probability;

  T pick<T>(List<T> items) => items[nextInt(items.length)];

  /// Returns a shuffled copy (Fisher–Yates).
  List<T> shuffled<T>(Iterable<T> items) {
    final list = items.toList();
    for (var i = list.length - 1; i > 0; i--) {
      final j = nextInt(i + 1);
      final tmp = list[i];
      list[i] = list[j];
      list[j] = tmp;
    }
    return list;
  }
}
