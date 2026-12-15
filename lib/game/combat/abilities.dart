import 'dart:math' as math;

import '../../features/character/domain/character_class.dart';

/// One special ability per class, spent with MP. Pure data + scaling maths.
class AbilityData {
  const AbilityData({
    required this.kind,
    required this.mpCost,
    required this.cooldown,
    required this.power,
    required this.range,
  });

  final AbilityKind kind;
  final int mpCost;
  final double cooldown;

  /// Damage multiplier of attack (or heal fraction of max HP) at rank 1.
  final double power;
  final double range;
}

enum AbilityKind { whirlwind, healingAura, fireball, multishot, shieldWall }

const kAbilities = <CharacterClass, AbilityData>{
  CharacterClass.warrior: AbilityData(
    kind: AbilityKind.whirlwind,
    mpCost: 20,
    cooldown: 4,
    power: 2.0,
    range: 85,
  ),
  CharacterClass.healer: AbilityData(
    kind: AbilityKind.healingAura,
    mpCost: 30,
    cooldown: 8,
    power: 0.15,
    range: 0,
  ),
  CharacterClass.mage: AbilityData(
    kind: AbilityKind.fireball,
    mpCost: 25,
    cooldown: 3,
    power: 3.0,
    range: 240,
  ),
  CharacterClass.archer: AbilityData(
    kind: AbilityKind.multishot,
    mpCost: 20,
    cooldown: 3.5,
    power: 1.6,
    range: 240,
  ),
  CharacterClass.tank: AbilityData(
    kind: AbilityKind.shieldWall,
    mpCost: 25,
    cooldown: 10,
    power: 1.7, // seconds of invulnerability at rank 1
    range: 0,
  ),
};

/// Ability rank grows by 1 every 3 levels (levels 1-3 = rank 1).
int abilityRank(int level) => 1 + (level - 1) ~/ 3;

/// Rank scaling: +25% power per rank above 1. Defensive abilities stop growing
/// early, otherwise deep runs would be spent invulnerable.
double rankedPower(AbilityData a, int level) {
  final power = a.power * (1 + 0.25 * (abilityRank(level) - 1));
  return switch (a.kind) {
    AbilityKind.shieldWall => math.min(2.4, power),
    AbilityKind.healingAura => math.min(0.35, power),
    _ => power,
  };
}

/// Cooldown shrinks 5% per rank above 1, never below 60%.
double rankedCooldown(AbilityData a, int level) =>
    a.cooldown * (1 - 0.05 * (abilityRank(level) - 1)).clamp(0.6, 1.0);
