import 'dart:math' as math;

import '../../features/character/domain/character_class.dart';
import 'attack_style.dart';
import 'gear.dart';
import 'skills.dart';

// Skill tree data (docs/WEAPON_TREES.md, docs/ROOTS.md). Pure data: the game
// reads it, the skill tree screen shows and sells it.

/// The six nodes of every weapon tree.
enum TreeSlot {
  trunk('t', 20),
  attack1('a1', 40),
  skill1('s1', 40),
  attack2('a2', 80),
  skill2('s2', 80),
  crown('c', 150);

  const TreeSlot(this.key, this.cost);

  /// Short id used in saves.
  final String key;

  /// Price in Aperon.
  final int cost;

  /// Nodes that must be bought first.
  List<TreeSlot> get parents => switch (this) {
    trunk => const [],
    attack1 || skill1 => const [TreeSlot.trunk],
    attack2 => const [TreeSlot.attack1],
    skill2 => const [TreeSlot.skill1],
    crown => const [TreeSlot.attack2, TreeSlot.skill2],
  };

  static TreeSlot? byKey(String k) {
    for (final s in values) {
      if (s.key == k) return s;
    }
    return null;
  }
}

/// Effects of weapon nodes that live in the game rather than in the combo.
enum Perk {
  crit,
  openWounds,
  desperation,
  daze,
  tenderize,
  frenzy,
  caughtEdge,
  aftershock,
  spread,
  quickdraw,
}

/// Changes a combo back towards the basic weapon.
typedef StyleStrip = AttackStyle Function(AttackStyle s);

enum _On { all, hits, finisher }

AttackStyle _each(AttackStyle s, _On on, ComboStep Function(ComboStep c) f) {
  final last = s.combo.length - 1;
  return s.copyWith(
    combo: [
      for (final (i, c) in s.combo.indexed)
        on == _On.all || (on == _On.finisher) == (i == last) ? f(c) : c,
    ],
  );
}

/// The finisher hits like the other steps and no longer staggers.
AttackStyle _plainFinisher(AttackStyle s) {
  if (s.combo.length < 2) return s;
  final hits = s.combo.sublist(0, s.combo.length - 1);
  final p = hits.fold(0.0, (a, c) => a + c.power) / hits.length;
  return _each(
    s,
    _On.finisher,
    (c) => c.copyWith(power: p, heavy: false, knock: math.min(c.knock, 120)),
  );
}

AttackStyle _dropFinisher(AttackStyle s) => s.combo.length < 2
    ? s
    : s.copyWith(combo: s.combo.sublist(0, s.combo.length - 1));

AttackStyle _noTrait(AttackStyle s) => s.copyWith(trait: WeaponTrait.none);

StyleStrip _noHeal([_On on = _On.finisher]) =>
    (s) => _each(s, on, (c) => c.copyWith(heal: 0));
StyleStrip _knock(double cap, [_On on = _On.all]) =>
    (s) => _each(s, on, (c) => c.copyWith(knock: math.min(c.knock, cap)));
StyleStrip _noPierce([_On on = _On.all]) =>
    (s) => _each(s, on, (c) => c.copyWith(pierce: 0));
StyleStrip _blast(double f, [_On on = _On.finisher]) =>
    (s) => _each(s, on, (c) => c.copyWith(blast: c.blast * f));
StyleStrip _arc(double cap, [_On on = _On.all]) =>
    (s) => _each(s, on, (c) => c.copyWith(halfArc: math.min(c.halfArc, cap)));
StyleStrip _reach(double cap, [_On on = _On.all]) =>
    (s) => _each(s, on, (c) => c.copyWith(reach: math.min(c.reach, cap)));
StyleStrip _lunge(double cap, [_On on = _On.all]) =>
    (s) => _each(s, on, (c) => c.copyWith(lunge: math.min(c.lunge, cap)));
StyleStrip _shots(int cap, [_On on = _On.all]) =>
    (s) => _each(s, on, (c) => c.copyWith(shots: math.min(c.shots, cap)));
StyleStrip _slower(double f) =>
    (s) => _each(s, _On.all, (c) => c.copyWith(cooldown: c.cooldown * f));
StyleStrip _range(double cap) =>
    (s) => s.copyWith(aimRange: math.min(s.aimRange, cap));

/// One node: its name and what it does.
class TreeNode {
  const TreeNode(this.name, this.description);
  final String name;
  final String description;
}

/// The tree of one weapon.
class WeaponTree {
  WeaponTree(
    this.weaponId,
    this.basic,
    List<TreeNode> nodes, {
    this.strips = const {},
    this.perks = const {},
  }) : nodes = {for (final (i, n) in nodes.indexed) _order[i]: n};

  static const _order = [
    TreeSlot.trunk,
    TreeSlot.attack1,
    TreeSlot.attack2,
    TreeSlot.skill1,
    TreeSlot.skill2,
    TreeSlot.crown,
  ];

  final String weaponId;

  /// What the weapon does with no upgrades.
  final String basic;
  final Map<TreeSlot, TreeNode> nodes;

  /// Applied to the combo while the node is not bought.
  final Map<TreeSlot, List<StyleStrip>> strips;
  final Map<TreeSlot, Perk> perks;

  /// The weapon's combo with only [has] nodes bought.
  AttackStyle style(AttackStyle full, bool Function(TreeSlot s) has) {
    var s = full;
    for (final slot in TreeSlot.values.reversed) {
      if (has(slot)) continue;
      for (final f in strips[slot] ?? const <StyleStrip>[]) {
        s = f(s);
      }
    }
    return s;
  }
}

const _f = _On.finisher, _h = _On.hits;

WeaponTree _tree(
  String id,
  String basic,
  List<(String, String)> nodes, {
  Map<TreeSlot, List<StyleStrip>> strips = const {},
  Map<TreeSlot, Perk> perks = const {},
}) => WeaponTree(
  id,
  basic,
  [for (final (n, d) in nodes) TreeNode(n, d)],
  strips: strips,
  perks: perks,
);

const _t = TreeSlot.trunk, _a1 = TreeSlot.attack1, _a2 = TreeSlot.attack2;
const _c = TreeSlot.crown;

/// Every weapon's tree, by weapon id. Node order in each list: trunk,
/// attack I, attack II, skill I, skill II, crown.
final kWeaponTrees = <String, WeaponTree>{
  for (final t in <WeaponTree>[
    // ---- Warrior ----
    _tree(
      'w_knight',
      '3 equal hits, no healing. Whirlwind spins once.',
      [
        ('Heavy Finisher', 'The 3rd hit deals double damage.'),
        ('Second Wind', 'The finisher heals 3 HP.'),
        ('Follow-through', 'The finisher hits a wider arc.'),
        ('Twin Spin', 'Whirlwind spins twice.'),
        ('Tempest', 'Whirlwind spins three times and reaches further.'),
        ('Knight\'s Resolve', 'Whirlwind heals 2 HP for every enemy hit.'),
      ],
      strips: {
        _t: [_plainFinisher],
        _a1: [_noHeal()],
        _a2: [_arc(1, _f)],
      },
    ),
    _tree(
      'w_machete',
      '3 fast, short hits, no finisher. Reaping Cut is a wide slash.',
      [
        ('Fourth Cut', 'The combo gets a 4th hit, a heavier finisher.'),
        ('Long Blade', '+15% reach.'),
        ('Outrider\'s Breath', 'The finisher heals 2 HP.'),
        ('Open Veins', 'Reaping Cut leaves enemies bleeding.'),
        ('Reap', 'A kill within 3 s readies Reaping Cut again.'),
        ('Frenzy', 'Each hit in an unbroken combo is 5% faster.'),
      ],
      strips: {
        _t: [_dropFinisher],
        _a1: [_reach(45)],
        _a2: [_noHeal()],
      },
      perks: {_c: Perk.frenzy},
    ),
    _tree(
      'w_waraxe',
      '2 slow chops, normal arc, no knockback. The thrown axe does not '
          'come back.',
      [
        ('Heavy Head', 'Chops knock enemies back.'),
        ('Broad Sweep', 'Wider arc on the first chop.'),
        ('Splitting Blow', 'The finisher\'s arc and knockback grow a lot.'),
        ('Boomerang', 'The axe comes back, cutting on the way too.'),
        ('Long Throw', '+40% throw range.'),
        ('Caught Edge', 'Catching the axe makes your next chop deal double.'),
      ],
      strips: {
        _t: [_knock(60)],
        _a1: [_arc(1, _h)],
        _a2: [_arc(1.2, _f), _knock(220, _f)],
      },
      perks: {_c: Perk.caughtEdge},
    ),
    _tree(
      'w_saw',
      'Plain 3-hit combo. Gnash grinds for 1 s.',
      [
        ('Serrated', 'Hits leave wounds that keep burning.'),
        ('Mend', 'The finisher heals 3 HP.'),
        ('Open Wounds', 'Burning enemies take +15% from your hits.'),
        ('Long Grind', 'Gnash lasts 2 s.'),
        ('Bite Down', 'Enemies being ground are slowed.'),
        ('Saw Teeth', 'Gnash sets everything it touches burning.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_noHeal()],
      },
      perks: {_a2: Perk.openWounds},
    ),
    _tree(
      'w_duel',
      '3 long, narrow thrusts with no lunge. Riposte counters for 2x.',
      [
        ('Lunge', 'Thrusts carry you forward.'),
        ('Keen Point', '+10% critical chance.'),
        ('Long Reach', 'The finisher reaches farther and lunges harder.'),
        ('Punish', 'The counter deals 4x damage.'),
        ('Still Moment', 'Time slows during the counter.'),
        (
          'Perfect Parry',
          'A Riposte readies your class move and makes the next hit '
              'critical.',
        ),
      ],
      strips: {
        _t: [_lunge(0)],
        _a2: [_reach(84, _f), _lunge(190, _f)],
      },
      perks: {_a1: Perk.crit},
    ),
    _tree(
      'w_oath',
      'Plain 3-hit combo. Blood Pact: pay a fifth of your health for +30% '
          'damage for 4 s.',
      [
        ('Thirst', 'Every hit heals you a little.'),
        ('Reach', 'Longer reach on all hits.'),
        ('Desperation', 'Healing from hits doubles below half health.'),
        ('Deeper Pact', '+50% damage for 6 s.'),
        ('Blood Drinker', 'Every hit during Blood Pact heals you.'),
        ('Oathkeeper', 'A kill during Blood Pact gives back the health paid.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_reach(52)],
      },
      perks: {_a2: Perk.desperation},
    ),
    _tree(
      'w_sun',
      '3 broad swings, normal finisher, no burning. Solar Verdict leaps '
          'and slams.',
      [
        ('Sunfire', 'Hits set enemies burning.'),
        ('Radiant Finisher', 'The finisher hits everything around you.'),
        ('Judgement', 'The finisher knocks back hard and lunges.'),
        ('Ring of Fire', 'The slam sets enemies burning.'),
        ('Blinding Light', 'Enemies in the middle are blinded.'),
        ('Zenith', 'The leap leaves a trail of fire.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_arc(1.7, _f)],
        _a2: [_knock(200, _f), _lunge(0, _f)],
      },
    ),
    // ---- Tank ----
    _tree(
      't_hammer',
      '2 heavy swings, no lunge, normal finisher. Shield Wall is short.',
      [
        ('Ground Slam', 'The finisher hits everything around you.'),
        ('Charge', 'Swings carry you forward.'),
        ('Stagger', 'Swings knock enemies back.'),
        ('Mirror Shield', 'The shield lasts twice as long.'),
        ('Shockwave', 'Raising the shield throws enemies back.'),
        ('Bulwark', 'Shield Wall heals you 10% of your health.'),
      ],
      strips: {
        _t: [_arc(1.7, _f)],
        _a1: [_lunge(0)],
        _a2: [_knock(100)],
      },
    ),
    _tree(
      't_mace',
      '3 quick hits, normal finisher. Toll stops nearby enemies for a moment.',
      [
        ('Peal', 'The finisher hits a wide arc.'),
        ('Light Grip', 'Attacks 10% faster.'),
        ('Ringing Blow', 'The finisher dazes enemies for 0.5 s.'),
        ('Summons', 'Enemies attack only you for 4 s.'),
        ('Iron Nerve', 'You take half damage while they do.'),
        ('Death Knell', 'Enemies under Toll take more damage.'),
      ],
      strips: {
        _t: [_arc(1, _f)],
        _a1: [_slower(1.1)],
      },
      perks: {_a2: Perk.daze},
    ),
    _tree(
      't_cudgel',
      '2 swings, little knockback, no burning. Bury holds enemies for 0.75 s.',
      [
        ('Spiked Head', 'Hits leave wounds that keep burning.'),
        ('Heave', 'Swings knock enemies back.'),
        ('Wide Grave', 'The finisher hits a much wider arc.'),
        ('Six Feet', 'Enemies stay stuck for 1.5 s.'),
        ('Mass Grave', 'Wider area in front.'),
        ('Grave Dirt', 'Buried enemies start burning.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_knock(80)],
        _a2: [_arc(1.2, _f)],
      },
    ),
    _tree(
      't_maul',
      '3 hits, small knockback. The anvil falls and is gone.',
      [
        ('Dead Weight', 'Hits knock enemies far back.'),
        ('Full Circle', 'The finisher hits everything around you.'),
        ('Send Off', 'The finisher\'s knockback grows a lot.'),
        ('Standing Anvil', 'The anvil stays for 5 s and stops shots.'),
        ('Heavier Iron', 'The anvil deals much more damage.'),
        ('Crushing Weight', 'The anvil stuns everything it lands near.'),
      ],
      strips: {
        _t: [_knock(120)],
        _a1: [_arc(1.7, _f)],
        _a2: [_knock(420, _f)],
      },
    ),
    _tree(
      't_cleaver',
      'Plain 3-hit combo. Devour is a heavy grab, no healing.',
      [
        ('Feed', 'Every hit heals you a little.'),
        ('Wide Chop', 'The finisher hits a wide arc.'),
        ('Tenderize', 'Each hit on the same enemy deals 5% more, up to 25%.'),
        ('Crush', 'Devour hits twice as hard.'),
        ('Gorge', 'Devour heals you.'),
        ('Sated', 'A Devour kill makes you take half damage for 3 s.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_arc(1.2, _f)],
      },
      perks: {_a2: Perk.tenderize},
    ),
    _tree(
      't_moon',
      '2 half-circle swings. Moonswing spins for 1.5 s.',
      [
        ('Full Moon', 'The finisher is a full circle.'),
        ('Twin Moons', 'Every swing is a full circle.'),
        ('Tide', 'Swings knock back and carry you forward a little.'),
        ('Long Night', 'Moonswing lasts 3 s.'),
        ('Gravity', 'Moonswing drags small enemies in.'),
        ('Eclipse', 'Take half damage while spinning.'),
      ],
      strips: {
        _t: [_arc(1.57, _f)],
        _a1: [_arc(1.57, _h)],
        _a2: [_knock(120), _lunge(0)],
      },
    ),
    _tree(
      't_world',
      '2 slams, normal arc, no slow. Fault Line is a damaging crack.',
      [
        ('Frost Quake', 'Hits slow enemies.'),
        ('Epicentre', 'The finisher hits all around you, with longer reach.'),
        ('Upheaval', 'The finisher\'s knockback grows a lot.'),
        ('Heave', 'The crack throws enemies up and freezes them.'),
        ('Open Ground', 'The crack stays dangerous for 4 s.'),
        ('Aftershock', 'A smaller quake follows each finisher 1 s later.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_arc(1.7, _f), _reach(76, _f)],
        _a2: [_knock(420, _f)],
      },
      perks: {_c: Perk.aftershock},
    ),
    // ---- Archer ----
    _tree(
      'a_bow',
      'Plain arrows, no piercing, no knockback. Multishot looses 3 arrows.',
      [
        ('Heavy Third', 'Every 3rd arrow is heavy and deals double damage.'),
        ('Broadhead', 'The heavy arrow knocks enemies back.'),
        ('Bodkin', 'The heavy arrow pierces 3 enemies.'),
        ('Wider Fan', 'Multishot looses 5 arrows.'),
        ('Heavy Volley', 'Multishot arrows pierce and knock back.'),
        ('Quickdraw', 'After Multishot the next 3 arrows fly 30% faster.'),
      ],
      strips: {
        _t: [_plainFinisher],
        _a1: [_knock(70, _f)],
        _a2: [_noPierce(_f)],
      },
      perks: {_c: Perk.quickdraw},
    ),
    _tree(
      'a_short',
      '3 rapid arrows at short range, no heavy arrow. Pinning Shot slows.',
      [
        ('Fourth Arrow', 'The combo gets a heavy 4th arrow.'),
        ('Through-shot', 'The heavy arrow pierces 2 enemies.'),
        ('Stopping Power', 'The heavy arrow knocks back.'),
        ('Pin', 'The enemy is nailed in place for 2 s.'),
        ('Easy Prey', 'Pinned enemies take more damage.'),
        ('Snare Line', 'Pinning Shot pierces and pins up to 3 enemies.'),
      ],
      strips: {
        _t: [_dropFinisher],
        _a1: [_noPierce(_f)],
        _a2: [_knock(40, _f)],
      },
    ),
    _tree(
      'a_long',
      '2 slow shots at normal range, no piercing. Deadeye hits the first '
          'enemy.',
      [
        ('Long Range', 'Much longer range.'),
        ('Bodkin', 'Shots pierce 2 enemies, the finisher 5.'),
        ('War Arrow', 'The finisher knocks back hard.'),
        ('Line Shot', 'Deadeye goes through everything in a line.'),
        ('Quick Aim', 'Half the draw time.'),
        ('Headhunter', 'Deadeye marks every enemy it hits.'),
      ],
      strips: {
        _t: [_range(260)],
        _a1: [_noPierce()],
        _a2: [_knock(160, _f)],
      },
    ),
    _tree(
      'a_twin',
      '2 arrows at once on every shot. Arrow Rain lasts 1 s.',
      [
        ('Triple Finisher', 'The finisher looses 3 arrows.'),
        ('Piercing Finisher', 'Finisher arrows pierce 1 enemy.'),
        ('Punch', 'Finisher arrows knock back.'),
        ('Downpour', 'Arrow Rain lasts 2 s.'),
        ('Wide Sky', 'Larger rain area.'),
        ('Pinned Down', 'Enemies in Arrow Rain are slowed.'),
      ],
      strips: {
        _t: [_shots(2, _f)],
        _a1: [_noPierce(_f)],
        _a2: [_knock(70, _f)],
      },
    ),
    _tree(
      'a_ember',
      'Plain arrows. Phoenix Arrow explodes, nothing more.',
      [
        ('Ember Tips', 'Arrows set enemies burning.'),
        ('Flare', 'The finisher explodes.'),
        ('Blast Wave', 'The finisher\'s explosion knocks back.'),
        ('Scorched Earth', 'Phoenix Arrow leaves fire on the floor.'),
        ('Inferno', 'Bigger explosion.'),
        ('Rebirth', 'The fire on the floor burns twice as hard.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_blast(0, _f)],
        _a2: [_knock(70, _f)],
      },
    ),
    _tree(
      'a_frost',
      'Plain arrows. Winter Snare slows the first enemy on it.',
      [
        ('Frostbite', 'Arrows slow enemies.'),
        ('Icicle', 'Arrows pierce 1 enemy, the finisher 6.'),
        ('Glacier Shot', 'The finisher knocks back.'),
        ('Deep Freeze', 'The trap freezes enemies solid.'),
        ('Shatter', 'The trap hurts everything near it.'),
        ('Twin Snares', 'Set two traps at once.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_noPierce()],
        _a2: [_knock(70, _f)],
      },
    ),
    _tree(
      'a_storm',
      'Single arrows, the finisher 3. Thunderhead lasts 3 s.',
      [
        ('Static', 'Arrows jump to a nearby enemy.'),
        ('Double Nock', 'Normal shots loose 2 arrows.'),
        ('Storm Volley', 'The finisher looses 5 arrows that pierce 2.'),
        ('Long Storm', 'Thunderhead lasts 5 s.'),
        ('Wide Storm', 'The cloud strikes from farther away.'),
        ('Eye of the Storm', 'The cloud strikes two enemies at once.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_shots(1, _h)],
        _a2: [_shots(3, _f), _noPierce(_f)],
      },
    ),
    // ---- Mage ----
    _tree(
      'm_staff',
      '3 plain bolts. Fireball has a small explosion.',
      [
        ('Volatile Finisher', 'The 3rd bolt explodes.'),
        ('Force', 'The exploding bolt knocks back.'),
        ('Big Bang', 'Bigger explosion.'),
        ('Greater Fireball', 'A bigger Fireball explosion.'),
        ('Swift Flame', 'Fireball flies faster.'),
        ('Kindling', 'Fireball sets enemies burning.'),
      ],
      strips: {
        _t: [_blast(0, _f), _plainFinisher],
        _a1: [_knock(70, _f)],
        _a2: [_blast(.7, _f)],
      },
    ),
    _tree(
      'm_wand',
      '3 quick small bolts. 3 wisps.',
      [
        ('Spark', 'The combo gets a 4th bolt that explodes.'),
        ('Push', 'Bolts knock back slightly.'),
        ('Long Flight', 'Bolts fly farther.'),
        ('Swarm', '5 wisps.'),
        ('Lingering Wisps', 'Wisps last longer.'),
        ('Mana Wisps', 'Wisp hits give back MP.'),
      ],
      strips: {
        _t: [_dropFinisher],
        _a1: [_knock(10)],
        _a2: [_range(200)],
      },
    ),
    _tree(
      'm_ember',
      'Plain bolts, only the finisher bursts. Wall of Flame is short.',
      [
        ('Embers', 'Bolts set enemies burning.'),
        ('Burst', 'Every bolt bursts into flames.'),
        ('Pyre', 'The finisher\'s blast is bigger and knocks back.'),
        ('Firebreak', 'The wall stretches across the room.'),
        ('Slow Burn', 'The wall lasts longer.'),
        ('Spread', 'Enemies dying while burning explode.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_blast(0, _h)],
        _a2: [_blast(.7, _f), _knock(100, _f)],
      },
      perks: {_c: Perk.spread},
    ),
    _tree(
      'm_frost',
      'Plain bolts, no piercing. Glacial Prison freezes for 1.5 s.',
      [
        ('Chill', 'Bolts slow enemies.'),
        ('Icicles', 'Bolts pierce 2 enemies.'),
        ('Frost Nova', 'The finisher explodes.'),
        ('Long Winter', 'The freeze lasts 3 s.'),
        ('Shatter', 'Your next hit breaks the ice, hurting all near it.'),
        ('Permafrost', 'Shattering leaves ground that slows.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_noPierce(_h)],
        _a2: [_blast(0, _f)],
      },
    ),
    _tree(
      'm_twin',
      '2 bolts per cast, the finisher too. The illusion only draws enemies.',
      [
        ('Third Eye', 'The finisher casts 3 bolts.'),
        ('Charged Pair', 'Finisher bolts explode.'),
        ('Repel', 'Finisher bolts knock back.'),
        ('Echo', 'The illusion casts at enemies.'),
        ('Lasting Image', 'The illusion lasts 5 s.'),
        ('Shatter', 'The illusion explodes when it ends.'),
      ],
      strips: {
        _t: [_shots(2, _f)],
        _a1: [_blast(0, _f)],
        _a2: [_knock(70, _f)],
      },
    ),
    _tree(
      'm_storm',
      'Plain bolts. A small, quick orb.',
      [
        ('Arc', 'Bolts jump between enemies.'),
        ('Thunderclap', 'The finisher explodes.'),
        ('Jolt', 'The finisher knocks back.'),
        ('Wide Field', 'The orb zaps from farther away.'),
        ('Slow Drift', 'The orb drifts slower and lasts longer.'),
        ('Overcharge', 'The orb explodes at the end.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_blast(0, _f)],
        _a2: [_knock(70, _f)],
      },
    ),
    _tree(
      'm_star',
      'Plain bolts, a small finisher blast. A small star falls.',
      [
        ('Starfire', 'Hits set enemies burning.'),
        ('Stardust', 'Every bolt bursts.'),
        ('Supernova', 'A huge finisher blast that knocks back.'),
        ('Heavy Star', 'Much more Starfall damage.'),
        ('Swift Fall', 'Half the delay before it lands.'),
        ('Meteor Shower', 'Three small stars fall around the big one.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_blast(0, _h)],
        _a2: [_blast(.5, _f), _knock(120, _f)],
      },
    ),
    // ---- Healer ----
    _tree(
      'h_staff',
      '3 plain bolts. Healing Aura heals only you.',
      [
        ('Radiant Finisher', 'The 3rd bolt explodes.'),
        ('Mercy', 'The finisher heals 2 HP per enemy hit.'),
        ('Repel', 'The finisher knocks back.'),
        ('Push', 'Healing Aura pushes enemies away.'),
        ('Shared Light', 'A stronger heal that also reaches partners.'),
        ('Purify', 'Healing Aura removes poison and slow.'),
      ],
      strips: {
        _t: [_blast(0, _f), _plainFinisher],
        _a1: [_noHeal()],
        _a2: [_knock(80, _f)],
      },
    ),
    _tree(
      'h_crook',
      '3 fast bolts. Incense only slows.',
      [
        ('Fourth Prayer', 'The combo gets a 4th bolt that explodes.'),
        ('Blessing', 'The finisher heals.'),
        ('Rebuke', 'The finisher knocks back.'),
        ('Confusion', 'Enemies in the cloud attack each other.'),
        ('Thick Smoke', 'The cloud is bigger and lasts longer.'),
        ('Myrrh', 'Heroes in the cloud regain health.'),
      ],
      strips: {
        _t: [_dropFinisher],
        _a1: [_noHeal()],
        _a2: [_knock(50, _f)],
      },
    ),
    _tree(
      'h_lantern',
      'Plain bolts. The lantern\'s light heals heroes.',
      [
        ('Flash', 'Every bolt bursts into light.'),
        ('Warmth', 'The finisher heals.'),
        ('Beacon', 'A bigger finisher blast.'),
        ('Exposed', 'Enemies in the light take more damage.'),
        ('Long Wick', 'The lantern lasts longer and shines wider.'),
        ('Glare', 'Enemies in the light are blinded.'),
      ],
      strips: {
        _t: [_blast(0, _h)],
        _a1: [_noHeal()],
        _a2: [_blast(.6, _f)],
      },
    ),
    _tree(
      'h_thorn',
      'Plain bolts. Overgrowth only slows.',
      [
        ('Thorns', 'Bolts leave wounds that keep burning.'),
        ('Bramble', 'Bolts pierce 1 enemy.'),
        ('Sap', 'The finisher heals 3 HP.'),
        ('Grasp', 'Enemies in the ring are held fast.'),
        ('Briar', 'Held enemies bleed.'),
        ('Wild Growth', 'The ring is half again as wide.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_noPierce(_h)],
        _a2: [_noHeal()],
      },
    ),
    _tree(
      'h_dawn',
      'Plain bolts. The chime cleanses heroes nearby.',
      [
        ('Morning Bell', 'Every hit heals you a little.'),
        ('Peal', 'The finisher heals 4 HP.'),
        ('Clangour', 'The finisher explodes and knocks back.'),
        ('Sanctuary', 'Heroes are untouchable for a moment.'),
        ('Wake', 'Raises a fallen partner beside you.'),
        ('Hallowed Ground', 'The chime pushes enemies away.'),
      ],
      strips: {
        _t: [_noTrait, _noHeal(_h)],
        _a1: [_noHeal()],
        _a2: [_blast(0, _f), _knock(80, _f)],
      },
    ),
    _tree(
      'h_mercy',
      'Plain bolts. Last Rites is a heavy blow.',
      [
        ('Stillness', 'Bolts slow enemies.'),
        ('Piercing Cold', 'Bolts pierce 2 enemies.'),
        ('Solace', 'The finisher heals 4 HP.'),
        ('Last Rites', 'Enemies below a quarter of their health die at once.'),
        ('Offering', 'Those enemies leave a heart.'),
        ('Final Mercy', 'The threshold rises to a third of their health.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_noPierce(_h)],
        _a2: [_noHeal()],
      },
    ),
    _tree(
      'h_saint',
      'Single bolts, the finisher 2. One saint-light for 5 s.',
      [
        ('Halo', 'Bolts jump between enemies.'),
        ('Chorus', 'Normal casts fire 2 bolts, the finisher 3.'),
        ('Grace', 'The finisher heals 3 HP.'),
        ('Trinity', 'Three saint-lights.'),
        ('Hymn', 'The lights last 8 s and heal heroes they pass.'),
        ('Benediction', 'The lights also remove poison and slow.'),
      ],
      strips: {
        _t: [_noTrait],
        _a1: [_shots(1, _h), _shots(2, _f)],
        _a2: [_noHeal()],
      },
    ),
  ])
    t.weaponId: t,
};

WeaponTree? treeOf(String weaponId) => kWeaponTrees[weaponId];

// ---- roots -----------------------------------------------------------------

enum RootKind {
  hp('Health'),
  defense('Defence'),
  mana('Mana'),
  special('Special');

  const RootKind(this.label);
  final String label;
}

/// Nodes in each root before the repeatable one.
const kRootDepth = 5;

/// Aperon for the next level of a root at [level].
int rootCost(int level) => level < kRootDepth
    ? const [25, 50, 100, 150, 200][level]
    : 250 + 50 * (level - kRootDepth);

int _repeats(int level) => math.max(0, level - kRootDepth);

double _sum(int level, List<double> steps) {
  var v = 0.0;
  for (var i = 0; i < math.min(level, steps.length); i++) {
    v += steps[i];
  }
  return v;
}

/// What the stat roots give at a level.
abstract final class RootBonus {
  static double hp(int l) =>
      _sum(l, const [.05, .05, 0, .1, .1]) + _repeats(l) * .01;
  static double defense(int l) =>
      _sum(l, const [.05, .05, 0, .1, .1]) + _repeats(l) * .01;
  static double maxMp(int l) =>
      _sum(l, const [.1, 0, 0, .15, 0]) + _repeats(l) * .01;
  static double mpRegen(int l) =>
      _sum(l, const [0, .15, 0, 0, .25]) + _repeats(l) * .01;

  /// The key node (third) is bought.
  static bool key(int l) => l >= 3;
}

/// Name and text of the root nodes of [kind] for [c]; the last entry is the
/// repeatable node.
List<TreeNode> rootNodes(RootKind kind, CharacterClass c) => switch (kind) {
  RootKind.hp => const [
    TreeNode('Vitality I', '+5% max health.'),
    TreeNode('Vitality II', '+5% max health.'),
    TreeNode(
      'Second Wind',
      'Once per room, a blow that would kill you leaves you at 1 HP.',
    ),
    TreeNode('Vitality III', '+10% max health.'),
    TreeNode('Vitality IV', '+10% max health.'),
    TreeNode('Deep Roots', '+1% max health each time. Can be bought again.'),
  ],
  RootKind.defense => const [
    TreeNode('Barkskin I', '+5% defence.'),
    TreeNode('Barkskin II', '+5% defence.'),
    TreeNode(
      'Steadfast',
      'You can no longer be dragged, and slows on you last half as long.',
    ),
    TreeNode('Barkskin III', '+10% defence.'),
    TreeNode('Barkskin IV', '+10% defence.'),
    TreeNode('Old Oak', '+1% defence each time. Can be bought again.'),
  ],
  RootKind.mana => const [
    TreeNode('Flow I', '+10% max MP.'),
    TreeNode('Spring', '+15% MP regeneration.'),
    TreeNode('Wellspring', 'Clearing a room refills a third of your MP.'),
    TreeNode('Flow II', '+15% max MP.'),
    TreeNode('Torrent', '+25% MP regeneration.'),
    TreeNode(
      'Underground River',
      '+1% max MP and regeneration each time. Can be bought again.',
    ),
  ],
  RootKind.special => _specialNodes(c),
};

List<TreeNode> _specialNodes(CharacterClass c) => switch (c) {
  CharacterClass.archer => const [
    TreeNode('Light Feet', 'Tumble cooldown -20%.'),
    TreeNode('Long Stride', '+40% tumble distance.'),
    TreeNode('Kick-off', 'A damage burst where you land.'),
    TreeNode('Wide Burst', '+40% burst size.'),
    TreeNode('Sharp Burst', '+50% burst damage.'),
    TreeNode('Wind Runner', '-1% cooldown, +2% burst damage each time.'),
  ],
  CharacterClass.warrior => const [
    TreeNode('Momentum', 'Charge cooldown -20%.'),
    TreeNode('Long Charge', '+30% charge distance.'),
    TreeNode('Battering Ram', 'Enemies you hit take damage.'),
    TreeNode('Stagger', 'Enemies you hit are stunned for 0.6 s.'),
    TreeNode('Ram Damage', '+50% charge damage.'),
    TreeNode('Juggernaut', '-1% cooldown, +2% charge damage each time.'),
  ],
  CharacterClass.tank => const [
    TreeNode('Thick Shield', 'Bulwark blocks all damage instead of half.'),
    TreeNode('Hold the Line', 'The shield stays up for 1 s.'),
    TreeNode(
      'Shield Bash',
      'Enemies that hit the shield are thrown off and stunned for 0.5 s.',
    ),
    TreeNode('Ringing Blow', 'The stun lasts 1 s.'),
    TreeNode('Deflect', 'Arrows and other shots fly back at their shooter.'),
    TreeNode('Fortress', '+2% shield time, +1% stun time each time.'),
  ],
  CharacterClass.mage => const [
    TreeNode('Far Step', '+40% teleport distance.'),
    TreeNode('Quick Step', 'Blink cooldown -25%.'),
    TreeNode(
      'Phase Step',
      'Teleport through pillars, props, pits and liquids in the room.',
    ),
    TreeNode('Arcane Burst', 'A burst of magic where you stood.'),
    TreeNode('Afterimage', 'An illusion stays where you stood for 1 s.'),
    TreeNode('Long Stride', '+2% distance, -1% cooldown each time.'),
  ],
  CharacterClass.healer => const [
    TreeNode('Drift', '+40% wisp distance.'),
    TreeNode('Quickening', 'Wisp Form cooldown -20%.'),
    TreeNode('Mending Light', 'Heal a little where you reappear.'),
    TreeNode(
      'Shared Light',
      'A stronger heal, which also reaches partners near you.',
    ),
    TreeNode('Purify', 'Reappearing removes poison and slow.'),
    TreeNode('Lantern Heart', '+2% heal, -1% cooldown each time.'),
  ],
};

/// What a hero's class move does at a Special root [level]. Every value at
/// level 5 matches how the move worked before roots existed.
class MoveTuning {
  const MoveTuning(this.move, this.level);
  final ClassMove move;
  final int level;

  bool at(int n) => level >= n;
  int get _rep => _repeats(level);

  /// Seconds before the move can be used again.
  double get cooldown {
    final rep = 1 - .01 * _rep;
    return switch (move) {
      ClassMove.tumble => 1.25 * (at(1) ? .8 : 1) * rep,
      ClassMove.charge => 3.0 * (at(1) ? .8 : 1) * rep,
      ClassMove.bulwark => 3.0,
      ClassMove.blink => 8 / 3 * (at(2) ? .75 : 1) * rep,
      ClassMove.wispForm => 2.75 * (at(2) ? .8 : 1) * rep,
    };
  }

  /// Dash time (tumble, charge, wisp) or shield time (bulwark), seconds.
  double get time => switch (move) {
    ClassMove.tumble => at(2) ? .24 : .17,
    ClassMove.charge => at(2) ? .3 : .23,
    ClassMove.bulwark => (at(2) ? 1.0 : .6) * (1 + .02 * _rep),
    ClassMove.blink => 0,
    ClassMove.wispForm => at(1) ? .6 : .43,
  };

  /// Blink distance.
  double get distance => (at(1) ? 95.0 : 68.0) * (1 + .02 * _rep);

  /// Archer's landing burst / warrior's charge damage.
  bool get strikes => switch (move) {
    ClassMove.tumble || ClassMove.charge => at(3),
    _ => false,
  };
  double get burstRadius => at(4) ? 70 : 50;
  double get power => switch (move) {
    ClassMove.tumble => (at(5) ? 1.5 : 1) * (1 + .02 * _rep),
    ClassMove.charge => .8 * (at(5) ? 1 : 2 / 3) * (1 + .02 * _rep),
    _ => 1,
  };

  /// Warrior: enemies hit are stunned.
  bool get stuns => move == ClassMove.charge && at(4);

  /// Tank.
  bool get blocksAll => at(1);
  bool get bashes => at(3);
  double get bashStun => (at(4) ? 1.0 : .5) * (1 + .01 * _rep);
  bool get reflects => at(5);

  /// Mage.
  bool get phases => move == ClassMove.blink && at(3);
  bool get leavesBurst => move == ClassMove.blink && at(4);
  bool get afterimage => move == ClassMove.blink && at(5);

  /// Healer: share of max health healed where the wisp lands.
  double get heal => !at(3) ? 0 : (at(4) ? .06 : .04) * (1 + .02 * _rep);
  bool get healsPartners => move == ClassMove.wispForm && at(4);
  bool get purifies => move == ClassMove.wispForm && at(5);
}

// ---- what a hero bought ------------------------------------------------------

/// Bought weapon nodes and root levels of one hero.
class HeroUpgrades {
  const HeroUpgrades({
    this.nodes = const {},
    this.roots = const {},
    this.complete = false,
  });

  /// Every weapon node bought and the class move at its full strength: how
  /// the game played before trees existed (tests use it).
  static const all = HeroUpgrades(complete: true);

  /// `weaponId:slot` of every bought weapon node.
  final Set<String> nodes;

  /// Level of each root, by [RootKind.name].
  final Map<String, int> roots;
  final bool complete;

  static String _id(String weaponId, TreeSlot s) => '$weaponId:${s.key}';

  bool has(String weaponId, TreeSlot s) =>
      complete || nodes.contains(_id(weaponId, s));

  /// The node is not bought yet but everything below it is.
  bool canBuy(String weaponId, TreeSlot s) =>
      !has(weaponId, s) && s.parents.every((p) => has(weaponId, p));

  /// Stat roots stay at 0 in [complete]; the class move is at level 5.
  int root(RootKind k) =>
      complete ? (k == RootKind.special ? kRootDepth : 0) : roots[k.name] ?? 0;

  HeroUpgrades withNode(String weaponId, TreeSlot s) =>
      HeroUpgrades(nodes: {...nodes, _id(weaponId, s)}, roots: roots);

  HeroUpgrades withRoot(RootKind k) =>
      HeroUpgrades(nodes: nodes, roots: {...roots, k.name: root(k) + 1});

  /// Nodes bought on one weapon.
  int countOn(String weaponId) =>
      TreeSlot.values.where((s) => has(weaponId, s)).length;

  Map<String, dynamic> toMap() => {
    'nodes': nodes.toList()..sort(),
    'roots': roots,
  };

  static HeroUpgrades fromMap(Object? m) {
    if (m is! Map) return const HeroUpgrades();
    final nodes = m['nodes'];
    final roots = m['roots'];
    return HeroUpgrades(
      nodes: {
        if (nodes is List)
          for (final n in nodes)
            if (n is String) n,
      },
      roots: {
        if (roots is Map)
          for (final e in roots.entries)
            if (e.key is String && e.value is num)
              e.key as String: (e.value as num).toInt(),
      },
    );
  }
}

/// The equipped weapon of a run, as its tree makes it.
class WeaponBuild {
  WeaponBuild(this.weapon, this.upgrades);

  final GearItem weapon;
  final HeroUpgrades upgrades;

  late final WeaponTree? tree = treeOf(weapon.id);

  bool has(TreeSlot s) => tree == null || upgrades.has(weapon.id, s);

  bool perk(Perk p) {
    final t = tree;
    if (t == null) return false;
    for (final e in t.perks.entries) {
      if (e.value == p) return upgrades.has(weapon.id, e.key);
    }
    return false;
  }

  late final AttackStyle style =
      tree?.style(weapon.style!, has) ?? weapon.style!;

  /// Weapon stats without the parts its tree still holds back.
  GearStats get stats {
    final s = weapon.stats;
    final t = tree;
    if (t == null || perk(Perk.crit) || !t.perks.containsValue(Perk.crit)) {
      return s;
    }
    return GearStats(
      reduction: s.reduction,
      damage: s.damage,
      hp: s.hp,
      mp: s.mp,
      speed: s.speed,
      attackSpeed: s.attackSpeed,
      cooldown: s.cooldown,
      mpRegen: s.mpRegen,
      thorns: s.thorns,
      dodge: s.dodge,
      gold: s.gold,
      potency: s.potency,
      killHeal: s.killHeal,
      secondChance: s.secondChance,
    );
  }
}
