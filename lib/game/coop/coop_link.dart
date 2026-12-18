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

int _i(Object? v) => (v as num?)?.toInt() ?? 0;
double _d(Object? v) => (v as num?)?.toDouble() ?? 0;
List<Object?> _list(Object? v) => v is List ? v : const [];

/// Host-authoritative co-op sync for up to three players (~10 Hz).
///
/// Host (slot 0): simulates enemies, rooms and loot; streams a world
/// snapshot and its own position; applies the guests' hits and forwards
/// damage to whoever was hit. Guests: mirror the host's room and enemies,
/// move and attack locally and send their position and hits.
class CoopLink {
  CoopLink({required this.transport, this.name = ''});

  final CoopTransport transport;

  /// This player's hero name, shown above their head on the other screens.
  final String name;
  static const interval = 0.1;

  /// A partner silent for this long has left (closed app, lost connection).
  static const timeout = 15.0;

  late ApeironGame _game;
  StreamSubscription<Map<String, dynamic>>? _sub;
  double _timer = 0;
  double _clock = 0;
  bool _closed = false;
  final _ghosts = <GhostProjectile>[];
  final _heard = <int, double>{};
  final _left = <int>{};
  final _seenAttacks = <int, int>{};
  int _attacks = 0;

  int get slot => transport.slot;
  bool get isHost => slot == 0;
  CoopRole get role => roleOf(slot);

  /// Slots of the partners who left the session.
  Set<int> get leftSlots => _left;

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
    _clock += dt;
    for (final e in _heard.entries.toList()) {
      if (_clock - e.value > timeout) _partnerLeft(e.key);
    }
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
      'cl': _game.characterClass.name,
      'n': name,
    };
  }

  /// Counts attacks so the partners can show them.
  void noteAttack() => _attacks++;

  Map<String, dynamic> _snapshot() => {
    'r': _game.roomIndex,
    'sd': _game.inSideRoom,
    'sh': _game.inShop,
    'ph': _game.phase.index,
    'ps': _game.partySize,
    'lf': [..._left],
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
  }, to: 0);

  /// Host: shows a ground warning on the guests' screens too.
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

  /// Host: a monster hit the partner in [slot].
  void sendDamage(int slot, int raw, HitEffect effect) =>
      transport.send({'t': 'dmg', 'raw': raw, 'fx': effect.index}, to: slot);

  /// Host: kill XP and bonus gold, shared by everyone.
  void sendReward(int xp, int gold) =>
      transport.send({'t': 'rw', 'xp': xp, 'gold': gold});

  /// Host: loot on the floor. [id] is set for items only one player may take.
  void sendDrop(Map<String, dynamic> drop) =>
      transport.send({'t': 'drop', ...drop});

  /// Host: who got the shared item [id].
  void sendTaken(String id, int by) =>
      transport.send({'t': 'taken', 'id': id, 'by': by});

  /// Guest: asks the host for the shared item [id].
  void sendClaim(String id) => transport.send({'t': 'claim', 'id': id}, to: 0);

  /// Guest: walked into the side-room portal.
  void sendPortal() => transport.send({'t': 'portal'}, to: 0);

  /// Host: a superboss fell, fallen heroes rise.
  /// A skill or class move was used: partners show it too.
  void sendSkill(int k, Vector2 at, Vector2 aim, {int trait = 0}) =>
      transport.send({
        't': 'sk',
        'k': k,
        'x': at.x.round(),
        'y': at.y.round(),
        'ax': (aim.x * 100).round(),
        'ay': (aim.y * 100).round(),
        if (trait != 0) 'tr': trait,
      });

  /// Guest: a skill status for a monster (the host runs monsters).
  void sendStatus(int enemyId, int status, double seconds) => transport.send({
    't': 'st',
    'id': enemyId,
    's': status,
    'd': (seconds * 10).round(),
  }, to: 0);

  void sendRevive() => transport.send({'t': 'revive'});

  /// Host: every hero has fallen.
  void sendPartyWiped() => transport.send({'t': 'over'});

  // ---- incoming ----

  void _onMessage(Map<String, dynamic> m) {
    if (_closed) return;
    final from = _i(m['_f']);
    if (_left.contains(from)) return;
    _heard[from] = _clock;
    final p = m['p'];
    if (p is Map) _onPlayer(from, p);
    final s = m['s'];
    if (s is Map && !isHost && from == 0) _applySnapshot(s);
    switch (m['t']) {
      case 'hit' when isHost:
        _game.applyRemoteHit(
          from,
          _i(m['id']),
          _i(m['dmg']),
          knock: _d(m['k']),
          heavy: m['h'] == true,
          chill: m['c'] == true,
        );
      case 'sk':
        _game.onRemoteSkill(
          from,
          _i(m['k']),
          Vector2(_d(m['x']), _d(m['y'])),
          Vector2(_d(m['ax']) / 100, _d(m['ay']) / 100),
          _i(m['tr']),
        );
      case 'st' when isHost:
        _game.applyRemoteStatus(from, _i(m['id']), _i(m['s']), _d(m['d']) / 10);
      case 'claim' when isHost:
        _game.onClaim(from, '${m['id']}');
      case 'portal' when isHost:
        _game.onRemotePortal();
      case 'hz' when !isHost:
        _game.world.add(
          Hazard(
            at: Vector2(_d(m['x']), _d(m['y'])),
            radius: _d(m['r']),
            delay: _i(m['d']) / 1000,
            damage: 0,
            hot: _i(m['c1']),
            cool: _i(m['c2']),
            mirror: true,
          ),
        );
      case 'dmg' when !isHost:
        _game.player.takeDamage(
          _i(m['raw']),
          effect: HitEffect.values[_i(m['fx'])],
        );
      case 'rw' when !isHost:
        _game.gainReward(_i(m['xp']), _i(m['gold']));
      case 'drop' when !isHost:
        _game.mirrorDrop(m);
      case 'taken' when !isHost:
        _game.onTaken('${m['id']}', _i(m['by']));
      case 'revive' when !isHost:
        _game.revive();
      case 'over' when !isHost:
        _game.onPartyWiped?.call();
      case 'bye':
        _partnerLeft(from);
    }
  }

  void _partnerLeft(int from) {
    if (_left.contains(from)) return;
    _left.add(from);
    _heard.remove(from);
    transport.dropPeer(from);
    _game.partnerLeft(from);
    if (from == 0 && !isHost) _game.onCoopEnd?.call();
  }

  void _onPlayer(int from, Map p) {
    final r = _game.remoteFor(from);
    if (_i(p['r']) != _game.roomIndex ||
        (p['sd'] == true) != _game.inSideRoom ||
        (p['sh'] == true) != _game.inShop) {
      r.visible = false;
      return;
    }
    r.apply(
      x: _d(p['x']),
      y: _d(p['y']),
      hp: _i(p['hp']),
      maxHp: math.max(1, _i(p['mh'])),
      color: _i(p['c']),
      dead: p['dd'] == true,
      heroClass: p['cl'] as String?,
      name: p['n'] as String?,
    );
    final attacks = _i(p['at']);
    if (attacks != (_seenAttacks[from] ?? 0)) {
      _seenAttacks[from] = attacks;
      _game.fx.slash(r.position, _i(p['aa']) / 100, 46, 0.9, 0xFFB8DCFF);
    }
  }

  void _applySnapshot(Map s) {
    // The host gave up on us (we were away too long): the session is over.
    if (_list(s['lf']).any((v) => _i(v) == slot)) {
      _partnerLeft(0);
      return;
    }
    _game
      ..hostPartySize = math.max(1, _i(s['ps']))
      ..mirrorRoom(_i(s['r']), side: s['sd'] == true, shop: s['sh'] == true)
      ..mirrorPhase(RoomPhase.values[_i(s['ph'])]);

    final seen = <int>{};
    final byId = {for (final e in _game.enemies) e.netId: e};
    for (final raw in _list(s['e'])) {
      if (raw is! List || raw.length < 8) continue;
      final row = raw;
      final id = _i(row[0]);
      final type = _types[row[1]];
      if (type == null) continue;
      seen.add(id);
      var e = byId[id];
      if (e == null) {
        e = Enemy(
          type: type,
          start: Vector2(_d(row[2]), _d(row[3])),
          difficulty: _game.blueprint.difficulty,
          partyScale: _game.partyScale,
          mirror: true,
          netId: id,
          elite: EliteKind.values[_i(row[5])],
        );
        _game.addMirror(e);
      }
      e.netPosition.setValues(_d(row[2]), _d(row[3]));
      final hp = _i(row[4]);
      if (hp < e.hp) e.flash();
      e.hp = hp;
      final state = EnemyState.values[_i(row[6])];
      if (state != e.state) e.enter(state);
      final a = _i(row[7]) / 100;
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
    for (final raw in _list(s['pr'])) {
      if (raw is! List || raw.length < 4) continue;
      final g = GhostProjectile(
        Vector2(_d(raw[0]), _d(raw[1])),
        ShotKind.values[_i(raw[2])],
        _i(raw[3]) / 100,
      );
      _ghosts.add(g);
      _game.world.add(g);
    }
  }

  /// Tells the partners we are leaving and releases the transport.
  Future<void> close() async {
    if (_closed) return;
    transport.send({'t': 'bye'});
    _closed = true;
    await _sub?.cancel();
    await transport.close();
  }
}
