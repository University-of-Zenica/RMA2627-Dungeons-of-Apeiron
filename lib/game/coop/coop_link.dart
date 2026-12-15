import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart';

import '../apeiron_game.dart';
import '../combat/bosses.dart';
import '../combat/enemy_types.dart';
import '../components/effects.dart';
import '../components/enemy.dart';
import '../components/projectile.dart';
import 'coop_transport.dart';
import 'remote_player.dart';

/// Host-authoritative 2-player sync (~10 Hz).
///
/// Host: simulates enemies, rooms and loot; streams a world snapshot and its
/// own position; applies the guest's hits and forwards damage to the guest.
/// Guest: mirrors the host's room/enemies, moves and attacks locally and sends
/// its position and hits.
class CoopLink {
  CoopLink({required this.role, required this.transport});

  final CoopRole role;
  final CoopTransport transport;
  static const interval = 0.1;

  late ApeironGame _game;
  StreamSubscription<Map<String, dynamic>>? _sub;
  double _timer = 0;
  bool _closed = false;
  final _ghosts = <GhostProjectile>[];

  bool get isHost => role == CoopRole.host;

  static final _types = {
    for (final t in [
      ...kEnemyTypes,
      ...kMinionTypes,
      ...kBossTypes,
      ...kSuperBossTypes,
    ])
      t.id: t,
  };

  void attach(ApeironGame game) {
    _game = game;
    _sub = transport.messages.listen(_onMessage);
  }

  // ---- outgoing ----

  void update(double dt) {
    if (_closed) return;
    _timer += dt;
    if (_timer < interval) return;
    _timer = 0;
    transport.sendState({'p': _playerState(), if (isHost) 's': _snapshot()});
  }

  Map<String, dynamic> _playerState() {
    final p = _game.player;
    return {
      'x': p.position.x.round(),
      'y': p.position.y.round(),
      'hp': p.hp,
      'mh': p.maxHp,
      'c': p.bodyColor.toARGB32(),
      'dd': p.isDead,
      'r': _game.roomIndex,
      'sd': _game.inSideRoom,
      'sh': _game.inShop,
      'at': _attacks,
      'aa': (math.atan2(p.aim.y, p.aim.x) * 100).round(),
    };
  }

  int _attacks = 0;
  int _seenAttacks = 0;

  /// Counts attacks so the partner can show them.
  void noteAttack() => _attacks++;

  Map<String, dynamic> _snapshot() => {
    'r': _game.roomIndex,
    'sd': _game.inSideRoom,
    'sh': _game.inShop,
    'ph': _game.phase.index,
    'e': [
      for (final e in _game.enemies)
        if (!e.isDead)
          [
            e.netId,
            e.type.id,
            e.x.round(),
            e.y.round(),
            e.hp,
            e.elite.index,
            e.state.index,
            (math.atan2(e.aim.y, e.aim.x) * 100).round(),
          ],
    ],
    'pr': [
      for (final p in _game.world.children.whereType<Projectile>())
        [p.x.round(), p.y.round(), p.kind.index, (p.heading * 100).round()],
    ],
  };

  void sendHit(
    int enemyId,
    int damage, {
    double knock = 0,
    bool heavy = false,
    bool chill = false,
  }) => transport.send({
    't': 'hit',
    'id': enemyId,
    'dmg': damage,
    'k': knock.round(),
    'h': heavy,
    if (chill) 'c': true,
  });

  /// Host: shows a ground warning on the guest's screen too.
  void sendHazard(Vector2 at, double radius, double delay, int hot, int cool) {
    if (!isHost) return;
    transport.send({
      't': 'hz',
      'x': at.x.round(),
      'y': at.y.round(),
      'r': radius.round(),
      'd': (delay * 1000).round(),
      'c1': hot,
      'c2': cool,
    });
  }

  void sendDamage(int raw, HitEffect effect) =>
      transport.send({'t': 'dmg', 'raw': raw, 'fx': effect.index});

  void sendReward(int xp, int gold) =>
      transport.send({'t': 'rw', 'xp': xp, 'gold': gold});

  // ---- incoming ----

  void _onMessage(Map<String, dynamic> m) {
    if (_closed) return;
    final p = m['p'];
    if (p is Map) _onPlayer(p);
    final s = m['s'];
    if (s is Map && !isHost) _applySnapshot(s);
    switch (m['t']) {
      case 'hit' when isHost:
        _game.applyRemoteHit(
          m['id'] as int,
          m['dmg'] as int,
          knock: (m['k'] as num? ?? 0).toDouble(),
          heavy: m['h'] == true,
          chill: m['c'] == true,
        );
      case 'hz' when !isHost:
        _game.world.add(
          Hazard(
            at: Vector2((m['x'] as num).toDouble(), (m['y'] as num).toDouble()),
            radius: (m['r'] as num).toDouble(),
            delay: (m['d'] as num) / 1000,
            damage: 0,
            hot: m['c1'] as int,
            cool: m['c2'] as int,
            mirror: true,
          ),
        );
      case 'dmg' when !isHost:
        _game.player.takeDamage(
          m['raw'] as int,
          effect: HitEffect.values[m['fx'] as int],
        );
      case 'rw' when !isHost:
        _game.gainReward(m['xp'] as int, m['gold'] as int);
      case 'bye':
        _game.remote?.visible = false;
        if (!isHost) _game.onCoopEnd?.call();
    }
  }

  void _onPlayer(Map p) {
    final r = _game.remote;
    if (r == null) return;
    if (p['r'] != _game.roomIndex ||
        p['sd'] != _game.inSideRoom ||
        (p['sh'] == true) != _game.inShop) {
      r.visible = false;
      return;
    }
    r.apply(
      x: (p['x'] as num).toDouble(),
      y: (p['y'] as num).toDouble(),
      hp: p['hp'] as int,
      maxHp: p['mh'] as int,
      color: p['c'] as int,
      dead: p['dd'] == true,
    );
    final attacks = p['at'] as int? ?? 0;
    if (attacks != _seenAttacks) {
      _seenAttacks = attacks;
      _game.fx.slash(
        r.position,
        (p['aa'] as num? ?? 0) / 100,
        46,
        0.9,
        0xFFB8DCFF,
      );
    }
  }

  void _applySnapshot(Map s) {
    final room = s['r'] as int;
    _game
      ..mirrorRoom(room, side: s['sd'] == true, shop: s['sh'] == true)
      ..mirrorPhase(RoomPhase.values[s['ph'] as int]);

    final seen = <int>{};
    final byId = {for (final e in _game.enemies) e.netId: e};
    for (final row in (s['e'] as List).cast<List>()) {
      final id = row[0] as int;
      final type = _types[row[1]];
      if (type == null) continue;
      seen.add(id);
      var e = byId[id];
      if (e == null) {
        e = Enemy(
          type: type,
          start: Vector2(
            (row[2] as num).toDouble(),
            (row[3] as num).toDouble(),
          ),
          difficulty: _game.blueprint.difficulty,
          mirror: true,
          netId: id,
          elite: EliteKind.values[row[5] as int],
        );
        _game.addMirror(e);
      }
      e.netPosition.setValues(
        (row[2] as num).toDouble(),
        (row[3] as num).toDouble(),
      );
      final hp = row[4] as int;
      if (hp < e.hp) e.flash();
      e.hp = hp;
      final state = EnemyState.values[row[6] as int];
      if (state != e.state) e.enter(state);
      final a = (row[7] as num) / 100;
      e.aim.setValues(math.cos(a), math.sin(a));
    }
    for (final e in byId.values) {
      if (seen.contains(e.netId)) continue;
      _game.fx.burst(e.position, e.type.color, count: 14, size: 5);
      _game.removeEnemy(e);
    }

    for (final g in _ghosts) {
      g.removeFromParent();
    }
    _ghosts.clear();
    for (final row in (s['pr'] as List).cast<List>()) {
      final g = GhostProjectile(
        Vector2((row[0] as num).toDouble(), (row[1] as num).toDouble()),
        ShotKind.values[row[2] as int],
        (row[3] as num) / 100,
      );
      _ghosts.add(g);
      _game.world.add(g);
    }
  }

  /// Tells the partner we are leaving and releases the transport.
  Future<void> close() async {
    if (_closed) return;
    transport.send({'t': 'bye'});
    _closed = true;
    await _sub?.cancel();
    await transport.close();
  }
}
