/// What a hero's ranged attack fires.
/// Shots of the hero: weapon shots, and those only skills fire.
enum HeroShotKind { arrow, arcane, holy, fireball, axe, wisp, orb, phoenix }

/// What a weapon does on top of its damage.
enum WeaponTrait {
  none('', ''),
  burn('Lingering', '45% extra damage over 1.5 s'),
  chill('Chilling', 'Slows enemies for 1.5 s'),
  chain('Arcing', 'Jumps to a second enemy for 40% damage'),
  leech('Leeching', 'Heals 1.5% of max health per hit');

  const WeaponTrait(this.label, this.description);
  final String label;
  final String description;
}

/// One swing/shot of a combo.
class ComboStep {
  const ComboStep({
    required this.power,
    required this.cooldown,
    this.reach = 52,
    this.halfArc = 1.0,
    this.knock = 120,
    this.lunge = 0,
    this.blast = 0,
    this.pierce = 0,
    this.shots = 1,
    this.heal = 0,
    this.heavy = false,
  });

  /// Damage multiplier of the hero's attack.
  final double power;

  /// Seconds until the next step can start.
  final double cooldown;

  /// Melee only: range and half of the swing angle (radians).
  final double reach;
  final double halfArc;
  final double knock;
  final double lunge;

  /// Ranged only: splash radius, enemies a shot passes through, shots fired
  /// side by side.
  final double blast;
  final int pierce;
  final int shots;

  /// HP restored per enemy hit.
  final int heal;

  /// Finishers stagger enemies and interrupt their attacks.
  final bool heavy;

  ComboStep copyWith({
    double? power,
    double? cooldown,
    double? reach,
    double? halfArc,
    double? knock,
    double? lunge,
    double? blast,
    int? pierce,
    int? shots,
    int? heal,
    bool? heavy,
  }) => ComboStep(
    power: power ?? this.power,
    cooldown: cooldown ?? this.cooldown,
    reach: reach ?? this.reach,
    halfArc: halfArc ?? this.halfArc,
    knock: knock ?? this.knock,
    lunge: lunge ?? this.lunge,
    blast: blast ?? this.blast,
    pierce: pierce ?? this.pierce,
    shots: shots ?? this.shots,
    heal: heal ?? this.heal,
    heavy: heavy ?? this.heavy,
  );

  ComboStep scaled(double f) => ComboStep(
    power: power * f,
    cooldown: cooldown,
    reach: reach,
    halfArc: halfArc,
    knock: knock,
    lunge: lunge,
    blast: blast,
    pierce: pierce,
    shots: shots,
    heal: heal,
    heavy: heavy,
  );
}

/// A weapon's basic attack: a short combo ending in a heavy finisher.
class AttackStyle {
  const AttackStyle({
    required this.weapon,
    required this.combo,
    required this.aimRange,
    this.shot,
    this.trait = WeaponTrait.none,
    this.recolor,
    this.id = '',
  });

  /// Weapon id: a generated sprite `weapons/<id>` replaces [weapon].
  final String id;

  /// Sprite name of the weapon in the hero's hand.
  final String weapon;

  /// Tint (ARGB, alpha = strength) that sets apart weapons sharing a sprite.
  final int? recolor;
  final List<ComboStep> combo;

  /// Enemies within this distance are aimed at automatically.
  final double aimRange;
  final HeroShotKind? shot;
  final WeaponTrait trait;

  /// Average damage multiplier per second against one enemy.
  double get dps =>
      combo.fold(0.0, (a, s) => a + s.power * s.shots) /
      combo.fold(0.0, (a, s) => a + s.cooldown);

  AttackStyle copyWith({
    List<ComboStep>? combo,
    double? aimRange,
    WeaponTrait? trait,
  }) => AttackStyle(
    weapon: weapon,
    combo: combo ?? this.combo,
    aimRange: aimRange ?? this.aimRange,
    shot: shot,
    trait: trait ?? this.trait,
    recolor: recolor,
    id: id,
  );

  /// The same weapon hitting [f] times as hard.
  AttackStyle scaled(double f) => AttackStyle(
    weapon: weapon,
    combo: [for (final s in combo) s.scaled(f)],
    aimRange: aimRange,
    shot: shot,
    trait: trait,
    recolor: recolor,
    id: id,
  );

  double get attacksPerSecond =>
      combo.length / combo.fold(0.0, (a, s) => a + s.cooldown);
}
