/// Rules that keep co-op invites and guild chat from being used to spam.
///
/// Sender side: one open invite per person, a cooldown after cancelling
/// before the same person can be invited again, and a cap per minute.
/// Receiver side: at most one notification per sender per cooldown, even
/// if a modified client ignores the sender rules.
class InviteGuard {
  InviteGuard({DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final DateTime Function() _now;

  /// Wait after cancelling an invite before inviting that person again.
  static const reinviteCooldown = Duration(seconds: 60);

  /// Invites anyone may send per minute.
  static const perMinute = 5;

  /// Quiet time per sender on the receiving side.
  static const notifyCooldown = Duration(seconds: 60);

  final _cancelledAt = <String, DateTime>{};
  final _sent = <DateTime>[];
  final _notifiedAt = <String, DateTime>{};

  /// Why [toUid] cannot be invited now, or null when it is fine.
  String? canInvite(String toUid) {
    final now = _now();
    final cancelled = _cancelledAt[toUid];
    if (cancelled != null) {
      final wait = reinviteCooldown - now.difference(cancelled);
      if (wait > Duration.zero) {
        return 'Wait ${wait.inSeconds + 1}s before inviting them again.';
      }
    }
    _sent.removeWhere((t) => now.difference(t) >= const Duration(minutes: 1));
    if (_sent.length >= perMinute) {
      return 'Too many invites. Try again in a minute.';
    }
    return null;
  }

  void sent(String toUid) => _sent.add(_now());
  void cancelled(String toUid) => _cancelledAt[toUid] = _now();

  /// Whether an invite from [fromUid] should pop up a notification (it is
  /// always listed either way).
  bool shouldNotify(String fromUid) {
    final now = _now();
    final last = _notifiedAt[fromUid];
    if (last != null && now.difference(last) < notifyCooldown) return false;
    _notifiedAt[fromUid] = now;
    return true;
  }
}

/// Guild chat limits: short messages, not too many in a row.
class ChatGuard {
  ChatGuard({DateTime Function()? clock}) : _now = clock ?? DateTime.now;

  final DateTime Function() _now;

  static const maxLength = 200;
  static const burst = 5;
  static const window = Duration(seconds: 15);
  static const minGap = Duration(milliseconds: 1500);

  final _times = <DateTime>[];

  /// Why [text] cannot be sent now, or null when it is fine.
  String? check(String text) {
    final t = text.trim();
    if (t.isEmpty) return 'Write something first.';
    if (t.length > maxLength) return 'At most $maxLength letters.';
    final now = _now();
    _times.removeWhere((x) => now.difference(x) >= window);
    if (_times.isNotEmpty && now.difference(_times.last) < minGap) {
      return 'Slow down a little.';
    }
    if (_times.length >= burst) return 'Slow down a little.';
    return null;
  }

  void sent() => _times.add(_now());
}
