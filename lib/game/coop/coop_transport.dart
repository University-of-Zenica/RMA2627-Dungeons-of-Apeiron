import 'dart:async';

enum CoopRole { host, guest }

/// Most players in one co-op room (the host and two guests).
const kMaxCoopPlayers = 3;

/// Message pipe between the co-op clients (pure Dart, no Firebase).
/// Every client has a slot: 0 is the host, 1 and 2 are guests. Messages are
/// JSON-like maps; received ones carry the sender's slot under `_f`.
abstract class CoopTransport {
  int get slot;

  /// Everything sent by the other players (single-subscription, buffered).
  Stream<Map<String, dynamic>> get messages;

  /// Reliable, ordered event (hit, damage, reward, end). [to] is one slot;
  /// null means every other player.
  void send(Map<String, dynamic> message, {int? to});

  /// Lossy "latest value wins" state (positions, world snapshot).
  void sendState(Map<String, dynamic> message);

  /// Stops sending events to a player who left.
  void dropPeer(int slot);

  Future<void> close();
}

CoopRole roleOf(int slot) => slot == 0 ? CoopRole.host : CoopRole.guest;

/// In-memory transports, used by tests and Local development mode.
class LoopbackTransport implements CoopTransport {
  LoopbackTransport._(this.slot, this._group);

  @override
  final int slot;
  final List<LoopbackTransport> _group;
  final _inbox = StreamController<Map<String, dynamic>>();
  final _dropped = <int>{};
  bool _closed = false;

  /// [count] connected ends with slots 0..count-1.
  static List<LoopbackTransport> group(int count) {
    final all = <LoopbackTransport>[];
    for (var i = 0; i < count; i++) {
      all.add(LoopbackTransport._(i, all));
    }
    return all;
  }

  /// Host and one guest.
  static (LoopbackTransport, LoopbackTransport) pair() {
    final g = group(2);
    return (g[0], g[1]);
  }

  @override
  Stream<Map<String, dynamic>> get messages => _inbox.stream;

  void _deliver(LoopbackTransport peer, Map<String, dynamic> message) {
    if (_closed || peer._closed || peer == this) return;
    peer._inbox.add({...message, '_f': slot});
  }

  @override
  void send(Map<String, dynamic> message, {int? to}) {
    for (final peer in _group) {
      if (_dropped.contains(peer.slot)) continue;
      if (to == null || peer.slot == to) _deliver(peer, message);
    }
  }

  @override
  void sendState(Map<String, dynamic> message) {
    for (final peer in _group) {
      _deliver(peer, message);
    }
  }

  @override
  void dropPeer(int slot) => _dropped.add(slot);

  @override
  Future<void> close() async {
    _closed = true;
    await _inbox.close();
  }
}

int _int(Object? v) => (v as num?)?.toInt() ?? 0;

/// Reliable co-op messaging over a "one record per player" store such as the
/// Realtime Database.
///
/// Every write carries the latest state, the events the others have not
/// acknowledged yet and acknowledgements of their events. Only one write is
/// in flight at a time; anything sent meanwhile is merged into the next one.
/// So a slow network delays updates by about one round trip instead of
/// piling up a queue (which made co-op lag by several seconds).
class BundledTransport implements CoopTransport {
  BundledTransport({
    required this.slot,
    required Iterable<int> peers,
    required Future<void> Function(Map<String, dynamic> record) writer,
  }) : _write = writer,
       _peers = {...peers}..remove(slot);

  @override
  final int slot;
  final Future<void> Function(Map<String, dynamic> record) _write;
  final Set<int> _peers;
  final _in = StreamController<Map<String, dynamic>>();

  /// Unacknowledged events per receiver: [seq, message].
  final _outbox = <int, List<List<Object>>>{};
  final _nextSeq = <int, int>{};

  /// Last event number delivered from each sender.
  final _received = <int, int>{};
  Map<String, dynamic>? _state;
  bool _busy = false;
  bool _dirty = false;
  bool _closed = false;
  Future<void> _lastWrite = Future.value();

  @override
  Stream<Map<String, dynamic>> get messages => _in.stream;

  @override
  void send(Map<String, dynamic> message, {int? to}) {
    if (_closed) return;
    for (final peer in to == null ? _peers : [to]) {
      if (!_peers.contains(peer)) continue;
      final seq = (_nextSeq[peer] ?? 0) + 1;
      _nextSeq[peer] = seq;
      (_outbox[peer] ??= []).add([seq, message]);
    }
    _flush();
  }

  @override
  void sendState(Map<String, dynamic> message) {
    if (_closed) return;
    _state = message;
    _flush();
  }

  @override
  void dropPeer(int slot) {
    _peers.remove(slot);
    _outbox.remove(slot);
  }

  Map<String, dynamic> _record() => {
    'st': ?_state,
    'q': {
      for (final e in _outbox.entries)
        if (e.value.isNotEmpty) 's${e.key}': e.value,
    },
    'a': {for (final e in _received.entries) 's${e.key}': e.value},
  };

  void _flush() {
    if (_busy) {
      _dirty = true;
      return;
    }
    _busy = true;
    _dirty = false;
    _lastWrite = _write(_record()).catchError((Object _) {}).whenComplete(() {
      _busy = false;
      if (_dirty && !_closed) _flush();
    });
  }

  /// A record written by the player in [from].
  void receive(int from, Map<String, dynamic> record) {
    if (_closed || from == slot) return;
    final acks = record['a'];
    if (acks is Map) {
      final upTo = _int(acks['s$slot']);
      _outbox[from]?.removeWhere((e) => (e[0] as int) <= upTo);
    }
    final queues = record['q'];
    final mine = queues is Map ? queues['s$slot'] : null;
    if (mine is List) {
      var last = _received[from] ?? 0;
      for (final entry in mine) {
        if (entry is! List || entry.length < 2) continue;
        final seq = _int(entry[0]);
        if (seq <= last) continue;
        last = seq;
        final m = entry[1];
        if (m is Map) _in.add({...Map<String, dynamic>.from(m), '_f': from});
      }
      if (last != (_received[from] ?? 0)) {
        _received[from] = last;
        // Acknowledge soon, even if nothing else is sent.
        _flush();
      }
    }
    final state = record['st'];
    if (state is Map) {
      _in.add({...Map<String, dynamic>.from(state), '_f': from});
    }
  }

  @override
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    try {
      await _lastWrite;
      // One last write so the final events (such as "bye") go out.
      await _write(_record());
    } catch (_) {}
    await _in.close();
  }
}
