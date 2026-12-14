import 'dart:async';

enum CoopRole { host, guest }

/// Message pipe between the two co-op clients (pure Dart, no Firebase).
/// Messages are JSON-like maps.
abstract class CoopTransport {
  /// Everything sent by the other player (single-subscription, buffered).
  Stream<Map<String, dynamic>> get messages;

  /// Reliable, ordered event (hit, damage, reward, end).
  void send(Map<String, dynamic> message);

  /// Lossy "latest value wins" state (positions, world snapshot).
  void sendState(Map<String, dynamic> message);

  Future<void> close();
}

/// In-memory transport pair, used by tests and Local development mode.
class LoopbackTransport implements CoopTransport {
  LoopbackTransport._(this._inbox);

  final StreamController<Map<String, dynamic>> _inbox;
  LoopbackTransport? _peer;
  bool _closed = false;

  /// Two connected ends: whatever one sends, the other receives.
  static (LoopbackTransport, LoopbackTransport) pair() {
    final a = LoopbackTransport._(StreamController());
    final b = LoopbackTransport._(StreamController());
    a._peer = b;
    b._peer = a;
    return (a, b);
  }

  @override
  Stream<Map<String, dynamic>> get messages => _inbox.stream;

  @override
  void send(Map<String, dynamic> message) {
    final peer = _peer;
    if (_closed || peer == null || peer._closed) return;
    peer._inbox.add(Map<String, dynamic>.from(message));
  }

  @override
  void sendState(Map<String, dynamic> message) => send(message);

  @override
  Future<void> close() async {
    _closed = true;
    await _inbox.close();
  }
}
