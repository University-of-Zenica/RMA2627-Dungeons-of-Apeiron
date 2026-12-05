import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Base stats per class. Derived/effective stats (equipment, level) come in Phase 6.
enum CharacterClass {
  warrior(
    'Warrior',
    'Whirlwind',
    hp: 120,
    mp: 40,
    attack: 14,
    defense: 8,
    speed: 150,
  ),
  healer(
    'Healer',
    'Healing Aura',
    hp: 90,
    mp: 100,
    attack: 8,
    defense: 6,
    speed: 150,
  ),
  mage('Mage', 'Fireball', hp: 75, mp: 120, attack: 18, defense: 4, speed: 145),
  archer(
    'Archer',
    'Multishot',
    hp: 85,
    mp: 60,
    attack: 13,
    defense: 5,
    speed: 170,
  ),
  tank(
    'Tank',
    'Shield Wall',
    hp: 160,
    mp: 40,
    attack: 9,
    defense: 14,
    speed: 125,
  );

  const CharacterClass(
    this.displayName,
    this.abilityName, {
    required this.hp,
    required this.mp,
    required this.attack,
    required this.defense,
    required this.speed,
  });

  final String displayName;
  final String abilityName;
  final int hp;
  final int mp;
  final int attack;
  final int defense;
  final double speed;
}

/// Placeholder avatar set until pixel-art portraits are added.
const avatarIcons = ['⚔️', '🛡️', '🏹', '🔮', '🕯️', '💀'];

class PlayerCharacter {
  const PlayerCharacter({
    required this.name,
    required this.characterClass,
    required this.avatarIndex,
    required this.country,
    this.level = 1,
    this.xp = 0,
    this.gold = 0,
  });

  final String name;
  final CharacterClass characterClass;
  final int avatarIndex;
  final String country;
  final int level;
  final int xp;
  final int gold;

  int get xpToNextLevel => 100 + (level - 1) * 50;
}

class CharacterController extends Notifier<PlayerCharacter?> {
  @override
  PlayerCharacter? build() => null;

  void create(PlayerCharacter character) => state = character;
}

final characterProvider =
    NotifierProvider<CharacterController, PlayerCharacter?>(
      CharacterController.new,
    );
