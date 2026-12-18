import '../../features/character/domain/character_class.dart';
import 'attack_style.dart';

enum GearSlot {
  weapon('Weapon'),
  armor('Armor'),
  trinket('Trinket');

  const GearSlot(this.label);
  final String label;
}

/// Bonuses of worn gear. Shares are fractions (0.1 = 10%).
class GearStats {
  const GearStats({
    this.reduction = 0,
    this.damage = 0,
    this.hp = 0,
    this.mp = 0,
    this.speed = 0,
    this.attackSpeed = 0,
    this.crit = 0,
    this.cooldown = 0,
    this.mpRegen = 0,
    this.thorns = 0,
    this.dodge = 0,
    this.gold = 0,
    this.potency = 0,
    this.killHeal = 0,
    this.secondChance = 0,
  });

  /// No build may shrug off more than this share of damage.
  static const maxReduction = 0.6;

  final double reduction;
  final double damage;
  final int hp;
  final int mp;
  final double speed;
  final double attackSpeed;
  final double crit;

  /// Shorter ability cooldown.
  final double cooldown;
  final double mpRegen;

  /// Damage multiplier of the counter-strike when the hero is hit.
  final double thorns;

  /// Shorter dodge recharge.
  final double dodge;
  final double gold;

  /// Stronger utility items.
  final double potency;

  /// Share of max health restored per kill.
  final double killHeal;

  /// Lethal hits survived per run.
  final int secondChance;

  GearStats operator +(GearStats o) => GearStats(
    reduction: (reduction + o.reduction).clamp(0, maxReduction),
    damage: damage + o.damage,
    hp: hp + o.hp,
    mp: mp + o.mp,
    speed: speed + o.speed,
    attackSpeed: attackSpeed + o.attackSpeed,
    crit: crit + o.crit,
    cooldown: (cooldown + o.cooldown).clamp(0, 0.5),
    mpRegen: mpRegen + o.mpRegen,
    thorns: thorns + o.thorns,
    dodge: (dodge + o.dodge).clamp(0, 0.6),
    gold: gold + o.gold,
    potency: potency + o.potency,
    killHeal: killHeal + o.killHeal,
    secondChance: secondChance + o.secondChance,
  );

  /// One line per bonus, for the shop and hero screens.
  List<String> get lines {
    String pc(double v) {
      final p = v * 100;
      return '${p.toStringAsFixed((p - p.round()).abs() < 0.05 ? 0 : 1)}%';
    }

    String signed(double v) => v < 0 ? '-${pc(-v)}' : '+${pc(v)}';
    return [
      if (reduction > 0) '-${pc(reduction)} damage taken',
      if (damage != 0) '${signed(damage)} damage',
      if (hp != 0) '+$hp health',
      if (mp != 0) '+$mp mana',
      if (speed != 0) '${signed(speed)} move speed',
      if (attackSpeed != 0) '${signed(attackSpeed)} attack speed',
      if (crit > 0) '+${pc(crit)} critical chance',
      if (cooldown > 0) '-${pc(cooldown)} skill cooldown',
      if (mpRegen > 0) '+${pc(mpRegen)} mana regeneration',
      if (thorns > 0) 'When hit, strikes back for ${pc(thorns)} damage',
      if (dodge > 0) '-${pc(dodge)} dodge recharge',
      if (gold > 0) '+${pc(gold)} gold found',
      if (potency > 0) '+${pc(potency)} utility item strength',
      if (killHeal > 0) 'Heals ${pc(killHeal)} per kill',
      if (secondChance > 0) 'Survive one lethal hit per run',
    ];
  }
}

/// Something bought with Aperon before a run and worn for the whole run.
class GearItem {
  const GearItem(
    this.id,
    this.name,
    this.slot, {
    this.owner,
    required this.price,
    required this.reachRoom,
    this.stats = const GearStats(),
    this.style,
    this.note = '',
    this.color = 0xFF9A9A9A,
  });

  final String id;
  final String name;
  final GearSlot slot;

  /// Class that can use it; null = everyone.
  final CharacterClass? owner;

  /// Price in Aperon.
  final int price;

  /// The hero must have reached this room once (0 = no requirement).
  final int reachRoom;
  final GearStats stats;

  /// Weapons only.
  final AttackStyle? style;
  final String note;

  /// Icon colour.
  final int color;

  bool fits(CharacterClass c) => owner == null || owner == c;
}

// ---- weapons ----

ComboStep _hit(
  double power,
  double cooldown, {
  double reach = 58,
  double arc = 1,
  double knock = 120,
  double lunge = 110,
}) => ComboStep(
  power: power,
  cooldown: cooldown,
  reach: reach,
  halfArc: arc,
  knock: knock,
  lunge: lunge,
);

ComboStep _end(
  double power,
  double cooldown, {
  double reach = 68,
  double arc = 1.7,
  double knock = 300,
  double lunge = 180,
  int heal = 0,
}) => ComboStep(
  power: power,
  cooldown: cooldown,
  reach: reach,
  halfArc: arc,
  knock: knock,
  lunge: lunge,
  heal: heal,
  heavy: true,
);

ComboStep _shot(
  double power,
  double cooldown, {
  double knock = 70,
  double blast = 0,
  int pierce = 0,
  int shots = 1,
  int heal = 0,
  bool heavy = false,
}) => ComboStep(
  power: power,
  cooldown: cooldown,
  knock: knock,
  blast: blast,
  pierce: pierce,
  shots: shots,
  heal: heal,
  heavy: heavy,
);

GearItem _weapon(
  CharacterClass owner,
  String id,
  String name,
  int price,
  int room,
  String sprite,
  List<ComboStep> combo,
  String note, {
  WeaponTrait trait = WeaponTrait.none,
  int? recolor,
  double? range,
  GearStats stats = const GearStats(),
}) {
  final (shot, aim) = switch (owner) {
    CharacterClass.archer => (HeroShotKind.arrow, 260.0),
    CharacterClass.mage => (HeroShotKind.arcane, 240.0),
    CharacterClass.healer => (HeroShotKind.holy, 220.0),
    _ => (null, 110.0),
  };
  return GearItem(
    id,
    name,
    GearSlot.weapon,
    owner: owner,
    price: price,
    reachRoom: room,
    stats: stats,
    note: note,
    style: AttackStyle(
      weapon: sprite,
      combo: combo,
      aimRange: range ?? aim,
      shot: shot,
      trait: trait,
      recolor: recolor,
      id: id,
    ),
  );
}

const _w = CharacterClass.warrior;
const _t = CharacterClass.tank;
const _a = CharacterClass.archer;
const _m = CharacterClass.mage;
const _h = CharacterClass.healer;

const _red = 'weapon_red_magic_staff';
const _green = 'weapon_green_magic_staff';

/// Later weapons are different, not simply stronger: each class's weapons
/// are brought to within a small step of its free weapon's damage per
/// second (+4% per step up the list), so the choice is about the skill and
/// the way it fights.
List<GearItem> _sidegrades(List<GearItem> all) {
  final first = <CharacterClass, double>{};
  final index = <CharacterClass, int>{};
  return [
    for (final w in all)
      () {
        final owner = w.owner!, style = w.style!;
        final step = index[owner] = (index[owner] ?? -1) + 1;
        final base = first[owner] ??= _worth(style);
        final f = base * (1 + .04 * step) / _worth(style);
        return GearItem(
          w.id,
          w.name,
          w.slot,
          owner: owner,
          price: w.price,
          reachRoom: w.reachRoom,
          stats: w.stats,
          note: w.note,
          color: w.color,
          style: style.scaled(f),
        );
      }(),
  ];
}

/// Rough damage per second of a style: splash, piercing and side-by-side
/// shots count as part of the damage.
double _worth(AttackStyle s) {
  var dmg = 0.0, time = 0.0;
  for (final c in s.combo) {
    dmg +=
        c.power *
        c.shots *
        (c.blast > 0 ? 1.4 : 1) *
        (1 + .15 * c.pierce) *
        (c.halfArc > 2 ? 1.3 : 1);
    time += c.cooldown;
  }
  return dmg / time;
}

/// The first weapon of every class is free and always owned.
final kWeapons = _sidegrades(<GearItem>[
  // Warrior: swords and axes.
  _weapon(_w, 'w_knight', 'Knight Sword', 0, 0, 'weapon_knight_sword', [
    _hit(1.1, .34),
    _hit(1.1, .34),
    _end(2.1, .6, heal: 3),
  ], 'Reliable three-hit combo.'),
  _weapon(_w, 'w_machete', 'Outrider Machete', 20, 0, 'weapon_machete', [
    _hit(.85, .22, reach: 52),
    _hit(.85, .22, reach: 52),
    _hit(.85, .22, reach: 52),
    _end(1.9, .5, reach: 60, heal: 2),
  ], 'Light and very fast, four hits per combo.'),
  _weapon(_w, 'w_waraxe', 'Northern Waraxe', 60, 0, 'weapon_waraxe', [
    _hit(2, .5, reach: 62, arc: 1.5, knock: 220),
    _end(3.2, .72, arc: 2.2, knock: 380),
  ], 'Slow, wide chops that throw crowds back.'),
  _weapon(
    _w,
    'w_saw',
    'Grinmaw',
    120,
    20,
    'weapon_saw_sword',
    [_hit(1.3, .33), _hit(1.3, .33), _end(2.5, .58, heal: 3)],
    'Leaves wounds that keep bleeding.',
    trait: WeaponTrait.burn,
  ),
  _weapon(
    _w,
    'w_duel',
    'Duelist\'s Edge',
    210,
    30,
    'weapon_duel_sword',
    [
      _hit(1.75, .3, reach: 84, arc: .5, lunge: 190),
      _hit(1.75, .3, reach: 84, arc: .5, lunge: 190),
      _end(3.2, .55, reach: 98, arc: .6, lunge: 320),
    ],
    'Long, narrow thrusts with a lunge.',
    stats: const GearStats(crit: .1),
  ),
  _weapon(
    _w,
    'w_oath',
    'Crimson Oath',
    340,
    40,
    'weapon_red_gem_sword',
    [
      _hit(1.9, .33, reach: 62),
      _hit(1.9, .33, reach: 62),
      _end(3.6, .58, reach: 74),
    ],
    'Drinks from every wound it opens.',
    trait: WeaponTrait.leech,
  ),
  _weapon(
    _w,
    'w_sun',
    'Sunlord Greatsword',
    540,
    60,
    'weapon_golden_sword',
    [
      _hit(2.5, .4, reach: 72, arc: 1.3),
      _hit(2.5, .4, reach: 72, arc: 1.3),
      _end(5.2, .7, reach: 88, arc: 3.2, knock: 420, lunge: 60),
    ],
    'Its finisher strikes everything around you.',
    trait: WeaponTrait.burn,
  ),

  // Tank: hammers and maces.
  _weapon(_t, 't_hammer', 'Warden\'s Maul', 0, 0, 'weapon_big_hammer', [
    _hit(1.35, .5, reach: 60, arc: 1.2, knock: 220, lunge: 90),
    _end(2.1, .8, reach: 72, arc: 3.2, knock: 380, lunge: 60),
  ], 'The finisher slams the ground all around.'),
  _weapon(_t, 't_mace', 'Bellhammer', 20, 0, 'weapon_mace', [
    _hit(1.15, .34, reach: 54),
    _hit(1.15, .34, reach: 54),
    _end(2.2, .62, reach: 62, arc: 2),
  ], 'Quicker than it looks.'),
  _weapon(
    _t,
    't_cudgel',
    'Gravedigger',
    60,
    0,
    'weapon_baton_with_spikes',
    [
      _hit(1.6, .44, reach: 60, arc: 1.2, knock: 200),
      _end(2.8, .74, reach: 70, arc: 2.4, knock: 340),
    ],
    'Tears open wounds that keep bleeding.',
    trait: WeaponTrait.burn,
  ),
  _weapon(_t, 't_maul', 'Anvil of the Deep', 120, 20, 'weapon_hammer', [
    _hit(1.9, .46, reach: 60, arc: 1.2, knock: 420),
    _hit(1.9, .46, reach: 60, arc: 1.2, knock: 420),
    _end(3.4, .78, reach: 74, arc: 3.2, knock: 620),
  ], 'Sends enemies flying across the room.'),
  _weapon(
    _t,
    't_cleaver',
    'Butcher\'s Cleaver',
    210,
    30,
    'weapon_cleaver',
    [_hit(2, .4), _hit(2, .4), _end(3.6, .68, arc: 2)],
    'Feeds its wielder.',
    trait: WeaponTrait.leech,
  ),
  _weapon(_t, 't_moon', 'Twin-Moon Axe', 340, 40, 'weapon_double_axe', [
    _hit(2.5, .52, reach: 72, arc: 3.2, knock: 220, lunge: 40),
    _end(4.3, .78, reach: 82, arc: 3.2, knock: 420, lunge: 40),
  ], 'Every single swing is a full circle.'),
  _weapon(
    _t,
    't_world',
    'Worldbreaker',
    540,
    60,
    'weapon_big_hammer',
    [
      _hit(3.4, .54, reach: 76, arc: 1.5, knock: 420, lunge: 80),
      _end(6.2, .86, reach: 104, arc: 3.2, knock: 700, lunge: 40),
    ],
    'The quake numbs whatever survives it.',
    trait: WeaponTrait.chill,
    recolor: 0xB0E0B050,
  ),

  // Archer: bows.
  _weapon(_a, 'a_bow', 'Ranger Bow', 0, 0, 'weapon_bow', [
    _shot(.8, .32, knock: 60),
    _shot(.8, .32, knock: 60),
    _shot(1.6, .6, knock: 260, pierce: 3, heavy: true),
  ], 'The third arrow pierces three enemies.'),
  _weapon(
    _a,
    'a_short',
    'Poacher Shortbow',
    20,
    0,
    'weapon_bow',
    [
      _shot(.58, .19, knock: 40),
      _shot(.58, .19, knock: 40),
      _shot(.58, .19, knock: 40),
      _shot(1.4, .46, knock: 220, pierce: 2, heavy: true),
    ],
    'Rapid fire at shorter range.',
    recolor: 0xA070A050,
    range: 215,
  ),
  _weapon(
    _a,
    'a_long',
    'Yew Longbow',
    60,
    0,
    'weapon_bow_2',
    [
      _shot(1.75, .56, knock: 160, pierce: 2),
      _shot(2.9, .78, knock: 360, pierce: 5, heavy: true),
    ],
    'Slow, far-reaching shots that go through enemies.',
    range: 340,
  ),
  _weapon(
    _a,
    'a_twin',
    'Twinstring Bow',
    120,
    20,
    'weapon_bow_2',
    [
      _shot(.66, .33, shots: 2),
      _shot(.66, .33, shots: 2),
      _shot(1.1, .6, shots: 3, knock: 220, pierce: 1, heavy: true),
    ],
    'Looses two arrows at once, then three.',
    recolor: 0xA0B07840,
  ),
  _weapon(
    _a,
    'a_ember',
    'Emberwing Bow',
    210,
    30,
    'weapon_bow',
    [
      _shot(1.25, .31),
      _shot(1.25, .31),
      _shot(2.4, .56, knock: 240, blast: 44, heavy: true),
    ],
    'Burning arrows, exploding finisher.',
    trait: WeaponTrait.burn,
    recolor: 0xC0E07030,
  ),
  _weapon(
    _a,
    'a_frost',
    'Frostfang Bow',
    340,
    40,
    'weapon_bow_2',
    [
      _shot(1.65, .33, pierce: 1),
      _shot(1.65, .33, pierce: 1),
      _shot(3.3, .58, knock: 260, pierce: 6, heavy: true),
    ],
    'Frozen arrows slow everything they pass through.',
    trait: WeaponTrait.chill,
    recolor: 0xC080B8E8,
  ),
  _weapon(
    _a,
    'a_storm',
    'Stormcaller',
    540,
    60,
    'weapon_bow',
    [
      _shot(1.15, .32, shots: 2),
      _shot(1.15, .32, shots: 2),
      _shot(1.5, .56, shots: 5, knock: 220, pierce: 2, heavy: true),
    ],
    'Volleys of arrows that arc between enemies.',
    trait: WeaponTrait.chain,
    recolor: 0xC0A898E8,
    range: 300,
  ),

  // Mage: wands and staves.
  _weapon(_m, 'm_staff', 'Apprentice\'s Staff', 0, 0, _red, [
    _shot(1, .42),
    _shot(1, .42),
    _shot(1.8, .62, knock: 220, blast: 44, heavy: true),
  ], 'Two bolts, then an exploding one.'),
  _weapon(
    _m,
    'm_wand',
    'Willow Wand',
    20,
    0,
    _green,
    [
      _shot(.62, .21, knock: 40),
      _shot(.62, .21, knock: 40),
      _shot(.62, .21, knock: 40),
      _shot(1.6, .46, knock: 180, blast: 36, heavy: true),
    ],
    'A quick stream of small bolts.',
    recolor: 0xB0A07848,
  ),
  _weapon(
    _m,
    'm_ember',
    'Emberwood Staff',
    60,
    0,
    _red,
    [
      _shot(1.15, .44, blast: 30),
      _shot(1.15, .44, blast: 30),
      _shot(2.1, .66, knock: 220, blast: 56, heavy: true),
    ],
    'Every bolt bursts into flames.',
    trait: WeaponTrait.burn,
    recolor: 0x90E08030,
  ),
  _weapon(
    _m,
    'm_frost',
    'Frostglass Rod',
    120,
    20,
    _green,
    [
      _shot(1.45, .4, pierce: 2),
      _shot(1.45, .4, pierce: 2),
      _shot(2.6, .6, knock: 220, blast: 50, heavy: true),
    ],
    'Icicles pass through enemies and slow them.',
    trait: WeaponTrait.chill,
    recolor: 0xC080C0F0,
  ),
  _weapon(
    _m,
    'm_twin',
    'Twinned Focus',
    210,
    30,
    _red,
    [
      _shot(.95, .39, shots: 2),
      _shot(.95, .39, shots: 2),
      _shot(1.25, .58, shots: 3, knock: 200, blast: 38, heavy: true),
    ],
    'Casts in twos and threes.',
    recolor: 0xC0B070E0,
  ),
  _weapon(
    _m,
    'm_storm',
    'Staff of Storms',
    340,
    40,
    _green,
    [
      _shot(1.95, .38),
      _shot(1.95, .38),
      _shot(3.7, .58, knock: 240, blast: 48, heavy: true),
    ],
    'Lightning that jumps between enemies.',
    trait: WeaponTrait.chain,
    recolor: 0xC0E8E070,
  ),
  _weapon(
    _m,
    'm_star',
    'The Last Star',
    540,
    60,
    _red,
    [
      _shot(2.4, .42, blast: 44),
      _shot(2.4, .42, blast: 44),
      _shot(5.2, .68, knock: 380, blast: 92, heavy: true),
    ],
    'Each combo ends like a falling star.',
    trait: WeaponTrait.burn,
    recolor: 0xC0F0E8D0,
  ),

  // Healer: crooks and holy staves.
  _weapon(_h, 'h_staff', 'Green Crystal Staff', 0, 0, _green, [
    _shot(1.2, .42, knock: 80),
    _shot(1.2, .42, knock: 80),
    _shot(1.8, .6, knock: 240, blast: 46, heal: 2, heavy: true),
  ], 'The finisher heals with every enemy it hits.'),
  _weapon(
    _h,
    'h_crook',
    'Reliquary Censer',
    20,
    0,
    _green,
    [
      _shot(.78, .24, knock: 50),
      _shot(.78, .24, knock: 50),
      _shot(.78, .24, knock: 50),
      _shot(1.6, .5, knock: 200, blast: 40, heal: 2, heavy: true),
    ],
    'Fast prayers, light on mercy.',
    recolor: 0xB0A88858,
  ),
  _weapon(
    _h,
    'h_lantern',
    'Lantern Staff',
    60,
    0,
    _red,
    [
      _shot(1.35, .45, blast: 32),
      _shot(1.35, .45, blast: 32),
      _shot(2.2, .64, knock: 240, blast: 62, heal: 2, heavy: true),
    ],
    'Every bolt bursts into light.',
    recolor: 0xA0F0C860,
  ),
  _weapon(
    _h,
    'h_thorn',
    'Thornroot Staff',
    120,
    20,
    _green,
    [
      _shot(1.55, .4, pierce: 1),
      _shot(1.55, .4, pierce: 1),
      _shot(2.7, .58, knock: 240, blast: 48, heal: 3, heavy: true),
    ],
    'Thorns keep tearing after the hit.',
    trait: WeaponTrait.burn,
    recolor: 0xB0608848,
  ),
  _weapon(
    _h,
    'h_dawn',
    'Dawnbell Scepter',
    210,
    30,
    _red,
    [
      _shot(1.75, .4, heal: 1),
      _shot(1.75, .4, heal: 1),
      _shot(3.2, .58, knock: 260, blast: 54, heal: 4, heavy: true),
    ],
    'Each chime mends its bearer.',
    trait: WeaponTrait.leech,
    recolor: 0xB0E8A070,
  ),
  _weapon(
    _h,
    'h_mercy',
    'Cold Mercy',
    340,
    40,
    _green,
    [
      _shot(2.15, .39, pierce: 2),
      _shot(2.15, .39, pierce: 2),
      _shot(4, .58, knock: 260, blast: 58, heal: 4, heavy: true),
    ],
    'Calms enemies down, one way or another.',
    trait: WeaponTrait.chill,
    recolor: 0xC0A0C8E8,
  ),
  _weapon(
    _h,
    'h_saint',
    'Halo of the Saints',
    540,
    60,
    _red,
    [
      _shot(1.35, .4, shots: 2),
      _shot(1.35, .4, shots: 2),
      _shot(2.2, .62, shots: 3, knock: 260, blast: 56, heal: 3, heavy: true),
    ],
    'A choir of light that leaps between enemies.',
    trait: WeaponTrait.chain,
    recolor: 0xC0F8E8A8,
  ),
]);

// ---- armor ----

/// Price and required room of the eight armor tiers every class has.
const _tiers = [
  (15, 0),
  (40, 0),
  (80, 15),
  (130, 20),
  (200, 30),
  (290, 40),
  (410, 50),
  (600, 70),
];

List<GearItem> _wardrobe(
  CharacterClass owner,
  List<(String, int, GearStats)> tiers,
) => [
  for (final (i, (name, color, stats)) in tiers.indexed)
    GearItem(
      '${owner.name}_armor_${i + 1}',
      name,
      GearSlot.armor,
      owner: owner,
      price: _tiers[i].$1,
      reachRoom: _tiers[i].$2,
      stats: stats,
      color: color,
    ),
];

typedef _S = GearStats;

final kArmors = <GearItem>[
  ..._wardrobe(_w, const [
    ('Padded Gambeson', 0xFF9A8A68, _S(reduction: .05, hp: 10)),
    ('Brigand Vest', 0xFF8A5A3A, _S(reduction: .06, speed: .05)),
    ('Chain Hauberk', 0xFF8A94A0, _S(reduction: .12, hp: 20)),
    (
      'Berserker Harness',
      0xFFA03830,
      _S(reduction: .04, damage: .2, attackSpeed: .06),
    ),
    ('Sentinel Plate', 0xFFB0B8C8, _S(reduction: .22, hp: 30, speed: -.04)),
    (
      'Wolfhide Cuirass',
      0xFF6A7080,
      _S(reduction: .12, damage: .16, crit: .06),
    ),
    (
      'Dragonscale Mail',
      0xFFB05830,
      _S(reduction: .26, damage: .1, thorns: 1.2),
    ),
    (
      'Warlord\'s Regalia',
      0xFFD0A840,
      _S(reduction: .3, damage: .22, hp: 50, attackSpeed: .06),
    ),
  ]),
  ..._wardrobe(_t, const [
    ('Quilted Coat', 0xFF8A7858, _S(reduction: .07)),
    ('Boarhide Jerkin', 0xFF7A4A30, _S(reduction: .06, hp: 30)),
    ('Scale Mail', 0xFF708890, _S(reduction: .16, hp: 20)),
    ('Hedgehog Plate', 0xFF6A7A5A, _S(reduction: .12, thorns: 2.5)),
    ('Bulwark Plate', 0xFF98A0B0, _S(reduction: .28, hp: 40, speed: -.06)),
    ('Crusader Plate', 0xFFC8C8D0, _S(reduction: .2, damage: .2, cooldown: .1)),
    ('Mountainheart', 0xFF7A6A88, _S(reduction: .25, hp: 120, killHeal: .01)),
    (
      'Aegis of Apeiron',
      0xFFD8B850,
      _S(reduction: .4, hp: 80, thorns: 1.5, cooldown: .12),
    ),
  ]),
  ..._wardrobe(_a, const [
    ('Leather Jerkin', 0xFF9A6A40, _S(reduction: .04, speed: .03)),
    ('Scout\'s Cloak', 0xFF5A7A48, _S(reduction: .03, speed: .08, dodge: .08)),
    ('Studded Leather', 0xFF7A5238, _S(reduction: .1, hp: 15)),
    ('Hawkeye Mantle', 0xFFA88848, _S(reduction: .04, damage: .12, crit: .1)),
    ('Nightstalker Garb', 0xFF3A4058, _S(reduction: .12, speed: .1, dodge: .2)),
    (
      'Galewind Leathers',
      0xFF70A8A0,
      _S(reduction: .1, attackSpeed: .16, speed: .06),
    ),
    ('Wyvernskin Coat', 0xFF508058, _S(reduction: .22, damage: .18, hp: 25)),
    (
      'Mantle of the Wild Hunt',
      0xFFC0A050,
      _S(reduction: .24, damage: .25, crit: .1, speed: .08),
    ),
  ]),
  ..._wardrobe(_m, const [
    ('Apprentice Robe', 0xFF6A6A98, _S(reduction: .04, mp: 20)),
    ('Scholar\'s Vestment', 0xFF8A5070, _S(reduction: .03, mpRegen: .4)),
    ('Warded Robe', 0xFF4A7098, _S(reduction: .12, hp: 15)),
    ('Pyromancer\'s Mantle', 0xFFB05028, _S(reduction: .04, damage: .2)),
    (
      'Chronomancer\'s Coat',
      0xFF508890,
      _S(reduction: .1, cooldown: .25, mpRegen: .3),
    ),
    ('Moonsilk Robe', 0xFFA8A8D0, _S(reduction: .18, damage: .12, mp: 60)),
    (
      'Lichbone Shroud',
      0xFF98A890,
      _S(reduction: .16, damage: .28, killHeal: .015),
    ),
    (
      'Vestments of Infinity',
      0xFF8858C0,
      _S(reduction: .25, damage: .3, cooldown: .2, mp: 60),
    ),
  ]),
  ..._wardrobe(_h, const [
    ('Pilgrim\'s Robe', 0xFFA89878, _S(reduction: .05, mp: 10)),
    ('Herbalist\'s Apron', 0xFF6A9058, _S(reduction: .04, potency: .25)),
    ('Templar\'s Tabard', 0xFFC0B8A0, _S(reduction: .13, hp: 15)),
    ('Zealot\'s Habit', 0xFF983838, _S(reduction: .06, damage: .2)),
    (
      'Oracle\'s Shawl',
      0xFF7890B8,
      _S(reduction: .12, cooldown: .22, mpRegen: .4),
    ),
    ('Sanctified Mail', 0xFFB8C0D0, _S(reduction: .24, hp: 40)),
    (
      'Phoenix Vestment',
      0xFFE08840,
      _S(reduction: .18, damage: .18, killHeal: .02),
    ),
    (
      'Raiment of the First Light',
      0xFFE8D890,
      _S(reduction: .28, damage: .25, hp: 40, cooldown: .18),
    ),
  ]),
];

// ---- trinkets ----

GearItem _trinket(
  String id,
  String name,
  int price,
  int room,
  int color,
  GearStats stats,
) => GearItem(
  id,
  name,
  GearSlot.trinket,
  price: price,
  reachRoom: room,
  stats: stats,
  color: color,
);

/// Usable by every class.
final kTrinkets = <GearItem>[
  _trinket('coin', 'Lucky Coin', 20, 0, 0xFFD8B048, const _S(gold: .35)),
  _trinket('feather', 'Swift Feather', 35, 0, 0xFFA8C0D8, const _S(speed: .08)),
  _trinket(
    'vial',
    'Moonwater Vial',
    50,
    0,
    0xFF6090D0,
    const _S(mpRegen: .6, mp: 20),
  ),
  _trinket('band', 'Iron Band', 75, 15, 0xFF9098A8, const _S(reduction: .08)),
  _trinket('eye', 'Hawk\'s Eye', 100, 20, 0xFFC8A040, const _S(crit: .12)),
  _trinket(
    'pouch',
    'Alchemist\'s Pouch',
    125,
    20,
    0xFF70A058,
    const _S(potency: .5),
  ),
  _trinket(
    'brooch',
    'Thorn Brooch',
    150,
    30,
    0xFF588048,
    const _S(thorns: 2, hp: 20),
  ),
  _trinket(
    'anklet',
    'Dancer\'s Anklet',
    190,
    30,
    0xFFD088A0,
    const _S(dodge: .35, speed: .04),
  ),
  _trinket(
    'lens',
    'Scholar\'s Lens',
    240,
    40,
    0xFF88B8C8,
    const _S(cooldown: .22),
  ),
  _trinket(
    'blood',
    'Bloodstone',
    310,
    50,
    0xFFB03040,
    const _S(killHeal: .025),
  ),
  _trinket(
    'glass',
    'Cracked Hourglass',
    420,
    60,
    0xFFE0C888,
    const _S(secondChance: 1, hp: 20),
  ),
  _trinket(
    'crown',
    'Crown Shard of Apeiron',
    600,
    80,
    0xFFF0D060,
    const _S(damage: .15, reduction: .08, attackSpeed: .08, crit: .05),
  ),
];

final kGear = <GearItem>[...kWeapons, ...kArmors, ...kTrinkets];

final _byId = {for (final g in kGear) g.id: g};

GearItem? gearById(String? id) => id == null ? null : _byId[id];

GearItem starterWeapon(CharacterClass c) =>
    kWeapons.firstWhere((w) => w.owner == c && w.price == 0);

/// Everything a hero wears during one run.
class Loadout {
  Loadout(CharacterClass c, {GearItem? weapon, this.armor, this.trinket})
    : weapon = weapon ?? starterWeapon(c);

  /// Picks what [c] can really wear out of [ids]; unknown ids are ignored.
  factory Loadout.of(CharacterClass c, Iterable<String> ids) {
    GearItem? worn(GearSlot slot) {
      for (final id in ids) {
        final g = gearById(id);
        if (g != null && g.slot == slot && g.fits(c)) return g;
      }
      return null;
    }

    return Loadout(
      c,
      weapon: worn(GearSlot.weapon),
      armor: worn(GearSlot.armor),
      trinket: worn(GearSlot.trinket),
    );
  }

  final GearItem weapon;
  final GearItem? armor;
  final GearItem? trinket;

  GearItem? inSlot(GearSlot s) => switch (s) {
    GearSlot.weapon => weapon,
    GearSlot.armor => armor,
    GearSlot.trinket => trinket,
  };

  late final GearStats stats =
      weapon.stats +
      (armor?.stats ?? const GearStats()) +
      (trinket?.stats ?? const GearStats());
}
