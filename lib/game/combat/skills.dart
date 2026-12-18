import 'dart:math' as math;

import '../../features/character/domain/character_class.dart';
import '../../ui/icons.dart';

/// The skill on the ability button. Every weapon brings its own, so changing
/// weapons changes how a hero plays. Pure data; [SkillCaster] runs them.
enum Skill {
  // Warrior.
  whirlwind(
    'Whirlwind',
    'Spin three times, hitting everything around you.',
    UiIcon.wind,
    mp: 20,
    cooldown: 4,
    power: 2,
    range: 85,
  ),
  reapingCut(
    'Reaping Cut',
    'A wide slash that leaves enemies bleeding. A kill within 3 s readies '
        'it again.',
    UiIcon.sword,
    mp: 15,
    cooldown: 5,
    power: 2.2,
    range: 82,
  ),
  hurlAxe(
    'Hurl Axe',
    'Throw the axe: it flies out and comes back, cutting through everything '
        'twice. You punch until it returns.',
    UiIcon.swords,
    mp: 15,
    cooldown: 4,
    power: 2.2,
    range: 210,
  ),
  gnash(
    'Gnash',
    'Grind the saw-blade forward for 2 s, tearing at everything in front.',
    UiIcon.sword,
    mp: 20,
    cooldown: 7,
    power: .55,
    range: 74,
  ),
  riposte(
    'Riposte',
    'Parry for a moment. If something strikes you, counter for 4x damage '
        'as time slows.',
    UiIcon.swords,
    mp: 10,
    cooldown: 3,
    power: 4,
    range: 95,
  ),
  bloodPact(
    'Blood Pact',
    'Pay a fifth of your health: for 6 s deal 50% more damage and heal '
        'from every hit.',
    UiIcon.heart,
    mp: 0,
    cooldown: 12,
    power: 1.5,
    range: 0,
  ),
  solarVerdict(
    'Solar Verdict',
    'Leap onto the nearest enemy and slam down in a ring of fire. Those in '
        'the middle are blinded.',
    UiIcon.star,
    mp: 25,
    cooldown: 8,
    power: 3.2,
    range: 90,
  ),

  // Tank.
  shieldWall(
    'Shield Wall',
    'A shield that blocks everything and throws arrows back, and a '
        'shockwave.',
    UiIcon.shield,
    mp: 25,
    cooldown: 10,
    power: 1.7,
    range: 80,
  ),
  toll(
    'Toll',
    'Ring the hammer like a bell: every enemy nearby stops, then attacks only '
        'you for 4 s while you take half damage.',
    UiIcon.horn,
    mp: 20,
    cooldown: 10,
    power: .8,
    range: 125,
  ),
  bury(
    'Bury',
    'Slam the ground: enemies in front sink in and cannot move for 1.5 s.',
    UiIcon.anvil,
    mp: 15,
    cooldown: 6,
    power: 1.7,
    range: 95,
  ),
  dropAnvil(
    'Drop the Anvil',
    'An anvil falls on the nearest enemy for huge damage, then stands for '
        '5 s, stopping shots.',
    UiIcon.anvil,
    mp: 20,
    cooldown: 8,
    power: 4,
    range: 60,
  ),
  devour(
    'Devour',
    'Seize the nearest enemy and crush it, healing yourself. Bosses only '
        'take a heavy blow.',
    UiIcon.skull,
    mp: 20,
    cooldown: 8,
    power: 5,
    range: 80,
  ),
  moonswing(
    'Moonswing',
    'Swing in circles for 3 s, slowly, dragging small enemies in.',
    UiIcon.wind,
    mp: 20,
    cooldown: 8,
    power: .55,
    range: 78,
  ),
  faultLine(
    'Fault Line',
    'A crack runs forward, throwing enemies up and freezing them; it stays '
        'dangerous for 4 s.',
    UiIcon.bolt,
    mp: 25,
    cooldown: 8,
    power: 2.6,
    range: 210,
  ),

  // Archer.
  multishot(
    'Multishot',
    'A fan of heavy arrows.',
    UiIcon.bow,
    mp: 20,
    cooldown: 3.5,
    power: 1.6,
    range: 240,
  ),
  pinningShot(
    'Pinning Shot',
    'An arrow that nails the first enemy in place for 2 s.',
    UiIcon.bow,
    mp: 12,
    cooldown: 3,
    power: 2.4,
    range: 300,
  ),
  deadeye(
    'Deadeye',
    'Draw for a moment, then loose one shot that goes through everything '
        'in a line.',
    UiIcon.bow,
    mp: 20,
    cooldown: 5,
    power: 4.5,
    range: 420,
  ),
  arrowRain(
    'Arrow Rain',
    'Arrows rain on the nearest group of enemies for 2 s.',
    UiIcon.bow,
    mp: 25,
    cooldown: 7,
    power: .5,
    range: 72,
  ),
  phoenixArrow(
    'Phoenix Arrow',
    'A great burning arrow that explodes and leaves fire on the floor.',
    UiIcon.fire,
    mp: 25,
    cooldown: 6,
    power: 3,
    range: 75,
  ),
  winterSnare(
    'Winter Snare',
    'Set an ice trap. The first enemy to step on it freezes solid and '
        'shatters.',
    UiIcon.mana,
    mp: 15,
    cooldown: 6,
    power: 3,
    range: 55,
  ),
  thunderhead(
    'Thunderhead',
    'A storm cloud follows you for 5 s, striking nearby enemies with '
        'lightning.',
    UiIcon.bolt,
    mp: 30,
    cooldown: 10,
    power: 1.2,
    range: 170,
  ),

  // Mage.
  fireball(
    'Fireball',
    'A slow ball of fire that explodes.',
    UiIcon.fire,
    mp: 25,
    cooldown: 3,
    power: 3,
    range: 70,
  ),
  wispSwarm(
    'Wisp Swarm',
    'Five small wisps that hunt down enemies.',
    UiIcon.star,
    mp: 25,
    cooldown: 5,
    power: 1.1,
    range: 260,
  ),
  wallOfFlame(
    'Wall of Flame',
    'A line of fire across the room; enemies crossing it burn.',
    UiIcon.fire,
    mp: 30,
    cooldown: 7,
    power: .45,
    range: 85,
  ),
  glacialPrison(
    'Glacial Prison',
    'Freeze one enemy in ice for 3 s. Your next hit on it shatters the ice '
        'and everything near it.',
    UiIcon.mana,
    mp: 25,
    cooldown: 6,
    power: 3.5,
    range: 260,
  ),
  mirrorSelf(
    'Mirror Self',
    'An illusion that casts at enemies for 5 s and draws them away from '
        'you.',
    UiIcon.person,
    mp: 35,
    cooldown: 12,
    power: .8,
    range: 220,
  ),
  ballLightning(
    'Ball Lightning',
    'A slow orb drifts forward, zapping everything near it.',
    UiIcon.bolt,
    mp: 30,
    cooldown: 6,
    power: .6,
    range: 90,
  ),
  starfall(
    'Starfall',
    'After a moment a star falls on the target: huge damage all around.',
    UiIcon.star,
    mp: 35,
    cooldown: 8,
    power: 6,
    range: 90,
  ),

  // Healer.
  healingAura(
    'Healing Aura',
    'Heal yourself and push enemies away.',
    UiIcon.heart,
    mp: 30,
    cooldown: 8,
    power: .15,
    range: 95,
  ),
  incense(
    'Incense',
    'A cloud of incense: enemies inside are slowed and attack each other.',
    UiIcon.wind,
    mp: 25,
    cooldown: 9,
    power: 0,
    range: 88,
  ),
  soulLantern(
    'Soul Lantern',
    'Plant a lantern for 6 s: enemies in its light take more damage, heroes '
        'in it heal.',
    UiIcon.torches,
    mp: 30,
    cooldown: 10,
    power: .015,
    range: 105,
  ),
  overgrowth(
    'Overgrowth',
    'A ring of thorny vines: enemies inside are held fast and bleed.',
    UiIcon.party,
    mp: 25,
    cooldown: 8,
    power: .35,
    range: 82,
  ),
  sanctuaryChime(
    'Sanctuary Chime',
    'Cleanse every hero nearby and make them untouchable for a moment. '
        'Raises a fallen partner beside you.',
    UiIcon.horn,
    mp: 30,
    cooldown: 12,
    power: 1.2,
    range: 135,
  ),
  lastRites(
    'Last Rites',
    'An enemy below a quarter of its health dies at once and leaves a '
        'heart. Others, and bosses, take a heavy blow.',
    UiIcon.holyCross,
    mp: 20,
    cooldown: 6,
    power: 2.5,
    range: 220,
  ),
  choir(
    'Choir',
    'Three saint-lights circle you for 8 s, shooting enemies and healing '
        'heroes they pass.',
    UiIcon.holyCross,
    mp: 35,
    cooldown: 12,
    power: .9,
    range: 210,
  );

  const Skill(
    this.title,
    this.description,
    this.icon, {
    required this.mp,
    required this.cooldown,
    required this.power,
    required this.range,
  });

  final String title;
  final String description;

  /// Built-in icon; `assets/images/gen/skills/<name>_icon.png` replaces it.
  final UiIcon icon;
  final int mp;
  final double cooldown;

  /// Damage multiplier of attack (heal fractions for some healer skills).
  final double power;
  final double range;
}

/// Skill of every weapon, by weapon id. Unknown ids fall back to the class's
/// first skill.
const kWeaponSkills = <String, Skill>{
  'w_knight': Skill.whirlwind,
  'w_machete': Skill.reapingCut,
  'w_waraxe': Skill.hurlAxe,
  'w_saw': Skill.gnash,
  'w_duel': Skill.riposte,
  'w_oath': Skill.bloodPact,
  'w_sun': Skill.solarVerdict,
  't_hammer': Skill.shieldWall,
  't_mace': Skill.toll,
  't_cudgel': Skill.bury,
  't_maul': Skill.dropAnvil,
  't_cleaver': Skill.devour,
  't_moon': Skill.moonswing,
  't_world': Skill.faultLine,
  'a_bow': Skill.multishot,
  'a_short': Skill.pinningShot,
  'a_long': Skill.deadeye,
  'a_twin': Skill.arrowRain,
  'a_ember': Skill.phoenixArrow,
  'a_frost': Skill.winterSnare,
  'a_storm': Skill.thunderhead,
  'm_staff': Skill.fireball,
  'm_wand': Skill.wispSwarm,
  'm_ember': Skill.wallOfFlame,
  'm_frost': Skill.glacialPrison,
  'm_twin': Skill.mirrorSelf,
  'm_storm': Skill.ballLightning,
  'm_star': Skill.starfall,
  'h_staff': Skill.healingAura,
  'h_crook': Skill.incense,
  'h_lantern': Skill.soulLantern,
  'h_thorn': Skill.overgrowth,
  'h_dawn': Skill.sanctuaryChime,
  'h_mercy': Skill.lastRites,
  'h_saint': Skill.choir,
};

const _classSkill = {
  CharacterClass.warrior: Skill.whirlwind,
  CharacterClass.tank: Skill.shieldWall,
  CharacterClass.archer: Skill.multishot,
  CharacterClass.mage: Skill.fireball,
  CharacterClass.healer: Skill.healingAura,
};

Skill skillOf(String? weaponId, CharacterClass c) =>
    kWeaponSkills[weaponId] ?? _classSkill[c]!;

/// The hero's own move on the second button; it never changes, but takes on
/// the element of the weapon in hand.
enum ClassMove {
  tumble(
    'Tumble',
    'Roll away, untouchable while rolling.',
    UiIcon.boot,
    cooldown: 1,
  ),
  charge(
    'Shoulder Charge',
    'Charge forward, knocking enemies aside and stunning them.',
    UiIcon.helmet,
    cooldown: 2.4,
  ),
  bulwark(
    'Bulwark',
    'Plant the shield for a second: nothing gets through, arrows fly back '
        'and attackers are thrown off.',
    UiIcon.towerShield,
    cooldown: 3,
  ),
  blink(
    'Blink',
    'Vanish and appear a short way ahead, with a burst where you stood.',
    UiIcon.star,
    cooldown: 2,
  ),
  wispForm(
    'Wisp Form',
    'Become a wisp for a moment, untouchable and passing through enemies; '
        'you mend a little where you reappear.',
    UiIcon.wind,
    cooldown: 2.2,
  );

  const ClassMove(
    this.title,
    this.description,
    this.icon, {
    required this.cooldown,
  });

  final String title;
  final String description;
  final UiIcon icon;
  final double cooldown;

  static ClassMove of(CharacterClass c) => switch (c) {
    CharacterClass.archer => tumble,
    CharacterClass.warrior => charge,
    CharacterClass.tank => bulwark,
    CharacterClass.mage => blink,
    CharacterClass.healer => wispForm,
  };
}

/// Skill rank grows by 1 every 3 levels (levels 1-3 = rank 1).
int skillRank(int level) => 1 + (level - 1) ~/ 3;

/// +25% power per rank above 1. Defensive and healing skills stop growing
/// early, otherwise deep runs would be spent untouchable.
double skillPower(Skill s, int level) {
  final p = s.power * (1 + 0.25 * (skillRank(level) - 1));
  return switch (s) {
    Skill.shieldWall => math.min(2.4, p),
    Skill.healingAura => math.min(0.35, p),
    Skill.sanctuaryChime => math.min(1.8, p),
    Skill.soulLantern => math.min(0.03, p),
    Skill.bloodPact => s.power,
    _ => p,
  };
}

/// Cooldown shrinks 5% per rank above 1, never below 60%.
double skillCooldown(Skill s, int level) =>
    s.cooldown * (1 - 0.05 * (skillRank(level) - 1)).clamp(0.6, 1.0);
