import '../../features/character/domain/character_class.dart';

/// What a hero's ranged attack fires.
enum HeroShotKind { arrow, arcane, holy, fireball }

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

  /// Ranged only: splash radius and enemies the shot passes through.
  final double blast;
  final int pierce;

  /// HP restored per enemy hit.
  final int heal;

  /// Finishers stagger enemies and interrupt their attacks.
  final bool heavy;
}

/// A class's basic attack: a short combo ending in a heavy finisher.
class AttackStyle {
  const AttackStyle({
    required this.weapon,
    required this.combo,
    required this.aimRange,
    this.shot,
  });

  /// Sprite name of the weapon in the hero's hand.
  final String weapon;
  final List<ComboStep> combo;

  /// Enemies within this distance are aimed at automatically.
  final double aimRange;
  final HeroShotKind? shot;
}

const kAttackStyles = <CharacterClass, AttackStyle>{
  CharacterClass.warrior: AttackStyle(
    weapon: 'weapon_knight_sword',
    aimRange: 110,
    combo: [
      ComboStep(power: 1.1, cooldown: 0.34, reach: 58, lunge: 120),
      ComboStep(power: 1.1, cooldown: 0.34, reach: 58, lunge: 120),
      ComboStep(
        power: 2.1,
        cooldown: 0.6,
        reach: 68,
        halfArc: 1.7,
        knock: 300,
        lunge: 200,
        heal: 3,
        heavy: true,
      ),
    ],
  ),
  CharacterClass.tank: AttackStyle(
    weapon: 'weapon_big_hammer',
    aimRange: 110,
    combo: [
      ComboStep(
        power: 1.35,
        cooldown: 0.5,
        reach: 60,
        halfArc: 1.2,
        knock: 220,
        lunge: 90,
      ),
      ComboStep(
        power: 2.1,
        cooldown: 0.8,
        reach: 72,
        halfArc: 3.2,
        knock: 380,
        lunge: 60,
        heavy: true,
      ),
    ],
  ),
  CharacterClass.healer: AttackStyle(
    weapon: 'weapon_green_magic_staff',
    aimRange: 220,
    shot: HeroShotKind.holy,
    combo: [
      ComboStep(power: 1.2, cooldown: 0.42, knock: 80),
      ComboStep(power: 1.2, cooldown: 0.42, knock: 80),
      ComboStep(
        power: 1.8,
        cooldown: 0.6,
        knock: 240,
        blast: 46,
        heal: 2,
        heavy: true,
      ),
    ],
  ),
  CharacterClass.mage: AttackStyle(
    weapon: 'weapon_red_magic_staff',
    aimRange: 240,
    shot: HeroShotKind.arcane,
    combo: [
      ComboStep(power: 1, cooldown: 0.42, knock: 70),
      ComboStep(power: 1, cooldown: 0.42, knock: 70),
      ComboStep(power: 1.8, cooldown: 0.62, knock: 220, blast: 44, heavy: true),
    ],
  ),
  CharacterClass.archer: AttackStyle(
    weapon: 'weapon_bow',
    aimRange: 260,
    shot: HeroShotKind.arrow,
    combo: [
      ComboStep(power: 0.8, cooldown: 0.32, knock: 60),
      ComboStep(power: 0.8, cooldown: 0.32, knock: 60),
      ComboStep(power: 1.6, cooldown: 0.6, knock: 260, pierce: 3, heavy: true),
    ],
  ),
};
