import '../../../ui/gen_art.dart';
import '../../../game/combat/skills.dart';

import 'package:flutter/material.dart';

import '../../../game/art/game_art.dart';
import '../../../game/combat/gear.dart';
import '../../../game/combat/utility_items.dart';
import '../../../ui/widgets.dart';
import '../../shop/domain/cosmetics.dart';
import '../domain/character_class.dart';

/// First frame of a class's in-game sprite.
String classSprite(CharacterClass c) =>
    '${GameArt.heroSprites[c.name]}_idle_anim_f0';

/// Painted emblem of a class.
UiIcon classIcon(CharacterClass c) => switch (c) {
  CharacterClass.warrior => UiIcon.sword,
  CharacterClass.healer => UiIcon.holyCross,
  CharacterClass.mage => UiIcon.staff,
  CharacterClass.archer => UiIcon.bow,
  CharacterClass.tank => UiIcon.towerShield,
};

/// Painted emblem of a class's ability.
UiIcon abilityIcon(CharacterClass c) => ClassMove.of(c).icon;

/// Rarity of a piece of gear, by its price.
Rarity gearRarity(GearItem item) => Rarity.ofAperon(item.price);

/// A utility item's flask or bomb sprite.
class UtilityIcon extends StatelessWidget {
  const UtilityIcon(this.item, {super.key, this.size = 32});
  final UtilityItem item;
  final double size;

  @override
  Widget build(BuildContext context) => PixelSprite(
    // Animated sprites are stored frame by frame.
    item.icon == 'bomb' ? 'bomb_f0' : item.icon,
    height: size,
    recolor: item.recolor,
  );
}

/// A crisp, enlarged sprite from the game's tileset.
class PixelSprite extends StatelessWidget {
  const PixelSprite(this.name, {super.key, this.height = 32, this.recolor});

  final String name;
  final double height;

  /// ARGB tint, alpha = strength.
  final int? recolor;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      'assets/images/dt2/frames/$name.png',
      height: height,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.none,
      errorBuilder: (_, _, _) => SizedBox(height: height),
    );
    final tint = recolor;
    return tint == null
        ? image
        : ColorFiltered(
            colorFilter: GameArt.colorFilter(recolor: tint),
            child: image,
          );
  }
}

/// The hero in their chosen colour.
class HeroPortrait extends StatelessWidget {
  const HeroPortrait(this.hero, {super.key, this.size = 56});

  final PlayerCharacter hero;
  final double size;

  @override
  Widget build(BuildContext context) {
    final tint = tintById(hero.tint).color;
    return ColorFiltered(
      colorFilter: GameArt.colorFilter(
        tint: hero.tint == 'crimson' ? 0 : tint.withAlpha(60).toARGB32(),
      ),
      child: PixelSprite(classSprite(hero.characterClass), height: size),
    );
  }
}

/// Icon of a piece of gear: the weapon's sprite, or a drawn pixel icon in the
/// item's own colour.
class GearIcon extends StatelessWidget {
  const GearIcon(this.item, {super.key, this.size = 40});

  final GearItem item;
  final double size;

  @override
  Widget build(BuildContext context) {
    final style = item.style;
    final made = GenArt.image('weapons/${item.id}');
    if (made != null) {
      return SizedBox.square(
        dimension: size,
        child: RawImage(
          image: made,
          filterQuality: FilterQuality.none,
          fit: BoxFit.contain,
        ),
      );
    }
    if (style != null) {
      return SizedBox.square(
        dimension: size,
        child: Transform.rotate(
          angle: style.weapon.contains('bow') ? 0 : 0.6,
          child: PixelSprite(
            style.weapon,
            height: size,
            recolor: style.recolor,
          ),
        ),
      );
    }
    return CustomPaint(
      size: Size.square(size),
      painter: _IconPainter(_map, item.color),
    );
  }

  List<String> get _map => switch (item.slot) {
    GearSlot.trinket => switch (item.id) {
      'coin' => _coin,
      'feather' => _feather,
      'vial' || 'pouch' => _vial,
      'band' || 'anklet' => _ringMap,
      'eye' || 'lens' => _eye,
      'glass' => _hourglass,
      'crown' => _crown,
      _ => _amulet,
    },
    _ => switch (item.owner) {
      CharacterClass.warrior || CharacterClass.tank => _plate,
      CharacterClass.archer => _leather,
      _ => _robe,
    },
  };
}

// Pixel maps: `#` outline, `a` base, `b` light, `c` shadow, `w` shine.
const _plate = [
  '..##..##..',
  '##bb##bb##',
  '#babbbbac#',
  '#c#abba#c#',
  '##cabbac##',
  '.#aabbaa#.',
  '.#cabbac#.',
  '.#aaccaa#.',
  '.#caccac#.',
  '..######..',
];
const _leather = [
  '..#....#..',
  '.#b####b#.',
  '#bab##aac#',
  '#aab#aaac#',
  '.#ab#aac#.',
  '.#aa#aac#.',
  '.#cc#ccc#.',
  '.#aa#aac#.',
  '#aab#aaac#',
  '.########.',
];
const _robe = [
  '...####...',
  '..#bwwb#..',
  '.#ba##ac#.',
  '#bab##aac#',
  '##aabaac##',
  '.#aabaac#.',
  '.#babaac#.',
  '#baabaaac#',
  '#baabaaac#',
  '##########',
];
const _coin = [
  '..######..',
  '.#bbbbaa#.',
  '#bbaaaaac#',
  '#ba#ww#ac#',
  '#ba#w##ac#',
  '#ba###wac#',
  '#ba#ww#ac#',
  '#aaaaaacc#',
  '.#aacccc#.',
  '..######..',
];
const _feather = [
  '.......##.',
  '.....##w#.',
  '....#bwa#.',
  '...#bwaa#.',
  '..#bwbac#.',
  '..#wbac#..',
  '.#wbacc#..',
  '.#waa##...',
  '#w###.....',
  '##........',
];
const _vial = [
  '...####...',
  '...#ww#...',
  '....##....',
  '...#bc#...',
  '..#bwac#..',
  '.#bwaaac#.',
  '.#baaaac#.',
  '.#aaaacc#.',
  '..#cccc#..',
  '...####...',
];
const _ringMap = [
  '....##....',
  '...#ww#...',
  '..##bb##..',
  '.#bb##ac#.',
  '#bb#..#ac#',
  '#ba#..#ac#',
  '#ba#..#ac#',
  '.#aa##cc#.',
  '..#aacc#..',
  '...####...',
];
const _eye = [
  '..........',
  '..######..',
  '.#wwwwww#.',
  '#wwbaacww#',
  '#wwb##cww#',
  '#wwa##cww#',
  '#wwacccww#',
  '.#wwwwww#.',
  '..######..',
  '..........',
];
const _hourglass = [
  '##########',
  '.#wwwwww#.',
  '.#bbbbbb#.',
  '..#abba#..',
  '...#ab#...',
  '...#wb#...',
  '..#wwab#..',
  '.#wwabbc#.',
  '.#aabbcc#.',
  '##########',
];
const _crown = [
  '.#..##..#.',
  '#b##bb##a#',
  '#bb#bb#aa#',
  '#bbbbaaac#',
  '#bwbbaawc#',
  '#bbbaaacc#',
  '#aaaacccc#',
  '##########',
  '#bbaaaacc#',
  '##########',
];
const _amulet = [
  '.#......#.',
  '#b#....#b#',
  '#b#....#b#',
  '.#b#..#b#.',
  '..#b##b#..',
  '...####...',
  '..#bwac#..',
  '..#waac#..',
  '..#aacc#..',
  '...####...',
];

class _IconPainter extends CustomPainter {
  _IconPainter(this.map, this.color);
  final List<String> map;
  final int color;

  @override
  void paint(Canvas canvas, Size size) {
    final px = size.width / map.length;
    final base = HSLColor.fromColor(Color(color));
    Color shade(double by) =>
        base.withLightness((base.lightness + by).clamp(0, 1)).toColor();
    final colors = {
      '#': const Color(0xFF17110F),
      'a': shade(0),
      'b': shade(.12),
      'c': shade(-.12),
      'w': shade(.32),
    };
    final paint = Paint()..isAntiAlias = false;
    for (final (y, row) in map.indexed) {
      for (var x = 0; x < row.length; x++) {
        final c = colors[row[x]];
        if (c == null) continue;
        // Slight overlap hides hairlines between the squares.
        canvas.drawRect(
          Rect.fromLTWH(x * px, y * px, px + .4, px + .4),
          paint..color = c,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_IconPainter old) => old.map != map || old.color != color;
}
