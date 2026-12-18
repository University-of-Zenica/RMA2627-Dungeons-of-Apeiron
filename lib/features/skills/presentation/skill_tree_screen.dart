import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../game/combat/gear.dart';
import '../../../game/combat/upgrades.dart';
import '../../../ui/widgets.dart';
import '../../character/domain/character_class.dart';
import '../../character/presentation/pixel_art.dart';

/// The skill tree: pick a hero, then swipe through the trees of their
/// weapons (above ground) or snap down to the roots (below ground).
class SkillTreeScreen extends ConsumerStatefulWidget {
  const SkillTreeScreen({super.key});

  @override
  ConsumerState<SkillTreeScreen> createState() => _SkillTreeScreenState();
}

class _SkillTreeScreenState extends ConsumerState<SkillTreeScreen> {
  String? _heroId;

  @override
  Widget build(BuildContext context) {
    final roster = ref.watch(rosterProvider);
    PlayerCharacter? hero;
    for (final h in roster.heroes) {
      if (h.id == _heroId) hero = h;
    }
    if (hero == null) {
      return _HeroPicker(
        heroes: roster.heroes,
        onPick: (h) => setState(() => _heroId = h.id),
      );
    }
    return _HeroTrees(hero: hero, onBack: () => setState(() => _heroId = null));
  }
}

// ---- hero picker -------------------------------------------------------------

class _HeroPicker extends StatelessWidget {
  const _HeroPicker({required this.heroes, required this.onPick});
  final List<PlayerCharacter> heroes;
  final ValueChanged<PlayerCharacter> onPick;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return ApeironPage(
      title: 'Skill Tree',
      subtitle: 'Whose tree?',
      child: heroes.isEmpty
          ? Center(child: Text('No heroes yet.', style: UiText.dim(s)))
          : Center(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final h in heroes)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        child: GestureDetector(
                          onTap: () => onPick(h),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              PortraitFrame(
                                width: 104,
                                height: 120,
                                child: HeroPortrait(h, size: 76),
                              ),
                              const SizedBox(height: 4),
                              Text(h.name, style: UiText.gold(s, size: 14)),
                              Text(
                                h.characterClass.displayName,
                                style: UiText.dim(s, size: 11),
                              ),
                              const SizedBox(height: 4),
                              CurrencyChip(amount: h.aperon, height: 24),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
    );
  }
}

// ---- one hero's trees and roots ------------------------------------------

class _HeroTrees extends ConsumerStatefulWidget {
  const _HeroTrees({required this.hero, required this.onBack});
  final PlayerCharacter hero;
  final VoidCallback onBack;

  @override
  ConsumerState<_HeroTrees> createState() => _HeroTreesState();
}

class _HeroTreesState extends ConsumerState<_HeroTrees> {
  final _depth = PageController();
  final _gallery = PageController();
  int _weapon = 0, _level = 0;

  @override
  void dispose() {
    _depth.dispose();
    _gallery.dispose();
    super.dispose();
  }

  PlayerCharacter get hero => widget.hero;

  List<GearItem> get _weapons => [
    for (final w in kWeapons)
      if (w.owner == hero.characterClass) w,
  ];

  /// Spends [cost] Aperon on [next], after an "Are you sure?".
  Future<void> _buy(String what, int cost, HeroUpgrades next) async {
    if (hero.run != null) {
      await tellApeiron(
        context,
        title: 'Run paused',
        message: 'Upgrades are locked until the paused run ends.',
        icon: UiIcon.padlock,
      );
      return;
    }
    if (hero.aperon < cost) {
      await tellApeiron(
        context,
        title: 'Not enough Aperon',
        message: '$what costs $cost Aperon. You have ${hero.aperon}.',
        icon: UiIcon.aperon,
      );
      return;
    }
    final yes = await askApeiron(
      context,
      title: 'Are you sure?',
      message:
          'Unlock $what for $cost Aperon?\nUpgrades are permanent and '
          'cannot be refunded.',
      confirm: 'Unlock',
    );
    if (!yes || !mounted) return;
    // Read again: the hero may have changed while the dialog was open.
    final now = ref
        .read(rosterProvider)
        .heroes
        .where((h) => h.id == hero.id)
        .firstOrNull;
    if (now == null || now.aperon < cost || now.run != null) return;
    ref
        .read(rosterProvider.notifier)
        .update(now.copyWith(aperon: now.aperon - cost, upgrades: next));
    if (mounted) toastApeiron(context, '$what unlocked', icon: UiIcon.check);
  }

  Future<void> _tapNode(GearItem w, TreeSlot slot) async {
    final tree = treeOf(w.id);
    if (tree == null) return;
    final node = tree.nodes[slot]!;
    final up = hero.upgrades;
    final has = up.has(w.id, slot);
    final can = up.canBuy(w.id, slot);
    final act = await _info(
      title: node.name,
      text: node.description,
      cost: has ? null : slot.cost,
      state: has
          ? 'Unlocked'
          : can
          ? null
          : 'Unlock ${slot.parents.map((p) => tree.nodes[p]!.name).join(' and ')} first.',
      canUnlock: !has && can,
    );
    if (act) await _buy(node.name, slot.cost, up.withNode(w.id, slot));
  }

  Future<void> _tapRoot(RootKind k, int index) async {
    final nodes = rootNodes(k, hero.characterClass);
    final level = hero.upgrades.root(k);
    final repeat = index >= kRootDepth;
    final node = nodes[math.min(index, kRootDepth)];
    final has = !repeat && level > index;
    final can = repeat ? level >= kRootDepth : level == index;
    final cost = rootCost(level);
    final times = math.max(0, level - kRootDepth);
    final act = await _info(
      title: node.name,
      text: repeat
          ? '${node.description}\nBought $times times.'
          : node.description,
      cost: has ? null : cost,
      state: has
          ? 'Unlocked'
          : can
          ? null
          : 'Unlock ${nodes[math.min(level, kRootDepth)].name} first.',
      canUnlock: !has && can,
    );
    if (act) await _buy(node.name, cost, hero.upgrades.withRoot(k));
  }

  Future<bool> _info({
    required String title,
    required String text,
    required int? cost,
    required String? state,
    required bool canUnlock,
  }) async {
    final yes = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: .6),
      builder: (ctx) {
        final s = ctx.skin;
        return ApeironDialog(
          title: title,
          onClose: () => Navigator.of(ctx).pop(false),
          actions: [
            if (canUnlock)
              PlankButton(
                label: 'Unlock',
                primary: true,
                height: 40,
                trailing: CurrencyChip(amount: cost ?? 0, height: 26),
                onPressed: hero.run == null
                    ? () => Navigator.of(ctx).pop(true)
                    : null,
              ),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                text,
                textAlign: TextAlign.center,
                style: UiText.body(s, size: 14),
              ),
              if (state != null) ...[
                const SizedBox(height: 8),
                Text(
                  state,
                  textAlign: TextAlign.center,
                  style: UiText.gold(s, size: 13),
                ),
              ],
              if (canUnlock && hero.run != null) ...[
                const SizedBox(height: 8),
                Text(
                  'Upgrades are locked until the paused run ends.',
                  textAlign: TextAlign.center,
                  style: UiText.dim(s, size: 12),
                ),
              ],
            ],
          ),
        );
      },
    );
    return yes ?? false;
  }

  Future<void> _tapLocked(GearItem w) => tellApeiron(
    context,
    title: w.name,
    icon: UiIcon.padlock,
    message:
        'This tree grows once you own the ${w.name}.\nBuy it in the Armory '
        'for ${w.price} Aperon'
        '${w.reachRoom > 0 && hero.bestRoom < w.reachRoom ? ' after reaching room ${w.reachRoom}' : ''}.',
  );

  @override
  Widget build(BuildContext context) {
    final weapons = _weapons;
    return ApeironPage(
      title: '${hero.name}\'s Tree',
      subtitle: hero.characterClass.displayName,
      onBack: widget.onBack,
      bannerHeight: 58,
      boardPadding: const EdgeInsets.fromLTRB(10, 22, 10, 8),
      actions: [CurrencyChip(amount: hero.aperon, height: 34)],
      child: PageView(
        controller: _depth,
        scrollDirection: Axis.vertical,
        onPageChanged: (i) => setState(() => _level = i),
        children: [
          Column(
            children: [
              _GalleryHeader(
                weapon: weapons[_weapon],
                index: _weapon,
                count: weapons.length,
                owned: hero.owns(weapons[_weapon]),
                bought: hero.upgrades.countOn(weapons[_weapon].id),
                onStep: (d) => _gallery.animateToPage(
                  (_weapon + d).clamp(0, weapons.length - 1),
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeOut,
                ),
              ),
              Expanded(
                child: PageView(
                  controller: _gallery,
                  onPageChanged: (i) => setState(() => _weapon = i),
                  children: [
                    for (final w in weapons)
                      _TreeView(
                        weapon: w,
                        upgrades: hero.upgrades,
                        owned: hero.owns(w),
                        onTap: (slot) => _tapNode(w, slot),
                        onLocked: () => _tapLocked(w),
                      ),
                  ],
                ),
              ),
              _DepthHint(down: true, show: _level == 0),
            ],
          ),
          Column(
            children: [
              _DepthHint(down: false, show: _level == 1),
              Expanded(
                child: _RootsView(hero: hero, onTap: _tapRoot),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GalleryHeader extends StatelessWidget {
  const _GalleryHeader({
    required this.weapon,
    required this.index,
    required this.count,
    required this.owned,
    required this.bought,
    required this.onStep,
  });
  final GearItem weapon;
  final int index, count, bought;
  final bool owned;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return Row(
      children: [
        Opacity(
          opacity: index > 0 ? 1 : .3,
          child: RoundButton(
            icon: UiIcon.back,
            size: 30,
            tooltip: 'Previous tree',
            onPressed: index > 0 ? () => onStep(-1) : null,
          ),
        ),
        const SizedBox(width: 8),
        GearIcon(weapon, size: 26),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            weapon.name,
            overflow: TextOverflow.ellipsis,
            style: UiText.gold(s, size: 15),
          ),
        ),
        const SizedBox(width: 8),
        owned
            ? Tag('$bought/6', s.trimLight)
            : const Tag('LOCKED', Color(0xFF9A9088)),
        const Spacer(),
        for (var i = 0; i < count; i++)
          Container(
            width: 7,
            height: 7,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            color: i == index ? s.trimLight : s.trimDark,
          ),
        const SizedBox(width: 8),
        Opacity(
          opacity: index < count - 1 ? 1 : .3,
          child: Transform.flip(
            flipX: true,
            child: RoundButton(
              icon: UiIcon.back,
              size: 30,
              tooltip: 'Next tree',
              onPressed: index < count - 1 ? () => onStep(1) : null,
            ),
          ),
        ),
      ],
    );
  }
}

class _DepthHint extends StatelessWidget {
  const _DepthHint({required this.down, required this.show});
  final bool down, show;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return SizedBox(
      height: 16,
      child: AnimatedOpacity(
        opacity: show ? 1 : 0,
        duration: const Duration(milliseconds: 200),
        child: Text(
          down ? 'Swipe up for the roots' : 'Swipe down for the tree',
          style: UiText.dim(s, size: 10),
        ),
      ),
    );
  }
}

// ---- the tree ------------------------------------------------------------------

/// Where each node sits, as a share of the tree's width and height.
const _spots = {
  TreeSlot.trunk: Offset(.5, .78),
  TreeSlot.attack1: Offset(.3, .55),
  TreeSlot.skill1: Offset(.7, .55),
  TreeSlot.attack2: Offset(.2, .3),
  TreeSlot.skill2: Offset(.8, .3),
  TreeSlot.crown: Offset(.5, .13),
};

UiIcon _slotIcon(TreeSlot s) => switch (s) {
  TreeSlot.trunk => UiIcon.anvil,
  TreeSlot.attack1 || TreeSlot.attack2 => UiIcon.swords,
  TreeSlot.skill1 || TreeSlot.skill2 => UiIcon.star,
  TreeSlot.crown => UiIcon.crown,
};

class _TreeView extends StatelessWidget {
  const _TreeView({
    required this.weapon,
    required this.upgrades,
    required this.owned,
    required this.onTap,
    required this.onLocked,
  });
  final GearItem weapon;
  final HeroUpgrades upgrades;
  final bool owned;
  final ValueChanged<TreeSlot> onTap;
  final VoidCallback onLocked;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final tree = treeOf(weapon.id);
    // Green leaves with a touch of the weapon's own colour.
    final leaf = Color.lerp(const Color(0xFF4E8A3A), Color(weapon.color), .35)!;
    return LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        final slot = math.min(44.0, h * .17);
        bool has(TreeSlot t) => owned && upgrades.has(weapon.id, t);
        final view = Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: Pixelated(
                  _TreePainter(
                    leaf: leaf,
                    bought: {
                      for (final t in TreeSlot.values)
                        if (has(t)) t,
                    },
                    seed: weapon.id.hashCode,
                  ),
                ),
              ),
            ),
            if (tree != null)
              for (final t in TreeSlot.values)
                Positioned(
                  left: _spots[t]!.dx * w - slot / 2,
                  top: _spots[t]!.dy * h - slot / 2,
                  child: _NodeSlot(
                    icon: _slotIcon(t),
                    size: slot,
                    label: tree.nodes[t]!.name,
                    bought: has(t),
                    open: owned && upgrades.canBuy(weapon.id, t),
                    gold: t == TreeSlot.crown,
                    onTap: owned ? () => onTap(t) : onLocked,
                  ),
                ),
            if (tree != null)
              Positioned(
                left: 6,
                bottom: 4,
                width: w * .3,
                child: Text(
                  'Basic: ${tree.basic}',
                  style: UiText.dim(s, size: 9),
                ),
              ),
          ],
        );
        if (owned) return view;
        return GestureDetector(
          onTap: onLocked,
          child: Stack(
            children: [
              Positioned.fill(
                child: ColorFiltered(
                  colorFilter: const ColorFilter.matrix([
                    .25, .45, .1, 0, 0, //
                    .25, .45, .1, 0, 0,
                    .25, .45, .1, 0, 0,
                    0, 0, 0, .7, 0,
                  ]),
                  child: IgnorePointer(child: view),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const UiIconView(UiIcon.padlock, size: 48),
                    Text('Tap to see how', style: UiText.dim(s, size: 11)),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Dusk sky, a hill, and a pixel tree whose branches light up as nodes are
/// bought.
class _TreePainter extends CustomPainter {
  _TreePainter({required this.leaf, required this.bought, required this.seed});
  final Color leaf;
  final Set<TreeSlot> bought;
  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1C1830), Color(0xFF4A2E3A), Color(0xFF8A5A3A)],
        ).createShader(r),
    );
    // A few stars.
    final rnd = math.Random(seed);
    final star = Paint()..color = const Color(0xAAFFF0C8);
    for (var i = 0; i < 18; i++) {
      canvas.drawRect(
        Rect.fromLTWH(rnd.nextDouble() * w, rnd.nextDouble() * h * .5, 2, 2),
        star,
      );
    }
    // Hill.
    final ground = h * .9;
    canvas.drawRect(
      Rect.fromLTWH(0, ground, w, h - ground),
      Paint()..color = const Color(0xFF2A1E16),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, ground, w, 4),
      Paint()..color = const Color(0xFF3E5A2A),
    );

    Offset at(TreeSlot s) => Offset(_spots[s]!.dx * w, _spots[s]!.dy * h);
    final bark = Paint()
      ..color = const Color(0xFF7A5434)
      ..strokeCap = StrokeCap.square;
    final lit = Paint()
      ..color = const Color(0xFFF0C058)
      ..strokeCap = StrokeCap.square;

    void limb(Offset a, Offset b, double width, bool on) {
      canvas.drawLine(a, b, (on ? lit : bark)..strokeWidth = width * 1.4);
    }

    // Leaves behind the crown and upper branches.
    final leafPaint = Paint()..color = Color.lerp(leaf, Colors.black, .45)!;
    final leafLight = Paint()..color = Color.lerp(leaf, Colors.black, .15)!;
    for (var i = 0; i < 60; i++) {
      final a = rnd.nextDouble() * math.pi * 2;
      final d = rnd.nextDouble();
      final c = Offset(
        w * .5 + math.cos(a) * w * .3 * d,
        h * .26 + math.sin(a) * h * .18 * d,
      );
      final s = 10 + rnd.nextDouble() * 16;
      canvas.drawRect(
        Rect.fromCenter(center: c, width: s, height: s * .8),
        i.isEven ? leafPaint : leafLight,
      );
    }

    final base = Offset(w * .5, ground);
    limb(base, at(TreeSlot.trunk), 22, bought.contains(TreeSlot.trunk));
    limb(
      at(TreeSlot.trunk),
      at(TreeSlot.attack1),
      10,
      bought.contains(TreeSlot.attack1),
    );
    limb(
      at(TreeSlot.trunk),
      at(TreeSlot.skill1),
      10,
      bought.contains(TreeSlot.skill1),
    );
    limb(
      at(TreeSlot.attack1),
      at(TreeSlot.attack2),
      7,
      bought.contains(TreeSlot.attack2),
    );
    limb(
      at(TreeSlot.skill1),
      at(TreeSlot.skill2),
      7,
      bought.contains(TreeSlot.skill2),
    );
    final crownOn = bought.contains(TreeSlot.crown);
    limb(at(TreeSlot.trunk), at(TreeSlot.crown), 9, crownOn);
    limb(at(TreeSlot.attack2), at(TreeSlot.crown), 5, crownOn);
    limb(at(TreeSlot.skill2), at(TreeSlot.crown), 5, crownOn);
    // Roots poking into the hill.
    for (final dx in [-22.0, 22.0]) {
      limb(base, base + Offset(dx, h - ground), 6, false);
    }
  }

  @override
  bool shouldRepaint(_TreePainter old) =>
      old.leaf != leaf || old.bought.length != bought.length;
}

class _NodeSlot extends StatelessWidget {
  const _NodeSlot({
    required this.icon,
    required this.size,
    required this.bought,
    required this.open,
    required this.onTap,
    this.label,
    this.gold = false,
    this.count,
  });
  final UiIcon icon;
  final double size;
  final bool bought, open, gold;
  final String? label;
  final int? count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final slot = ItemSlot(
      size: size,
      selected: bought,
      count: count,
      rarity: gold ? Rarity.legendary : (open ? Rarity.uncommon : null),
      onTap: onTap,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: bought ? 1 : (open ? .8 : .3),
            child: UiIconView(icon, size: size * .62),
          ),
          if (!bought && !open)
            Positioned(
              right: 0,
              bottom: 0,
              child: UiIconView(UiIcon.padlock, size: size * .34),
            ),
        ],
      ),
    );
    if (label == null) return slot;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          slot,
          Positioned(
            top: size - 2,
            child: IgnorePointer(
              child: Text(
                label!,
                softWrap: false,
                style: UiText.body(
                  s,
                  size: 9,
                ).copyWith(color: bought ? s.trimLight : s.text),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---- the roots ---------------------------------------------------------------

UiIcon _rootIcon(RootKind k) => switch (k) {
  RootKind.hp => UiIcon.heart,
  RootKind.defense => UiIcon.shield,
  RootKind.mana => UiIcon.mana,
  RootKind.special => UiIcon.wind,
};

class _RootsView extends StatelessWidget {
  const _RootsView({required this.hero, required this.onTap});
  final PlayerCharacter hero;
  final void Function(RootKind k, int index) onTap;

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    return LayoutBuilder(
      builder: (context, box) {
        final h = box.maxHeight;
        final slot = math.min(40.0, (h - 26) / 6.6);
        return CustomPaint(
          painter: Pixelated(_SoilPainter()),
          child: Row(
            children: [
              for (final k in RootKind.values)
                Expanded(
                  child: Column(
                    children: [
                      const SizedBox(height: 2),
                      Text(k.label, style: UiText.gold(s, size: 12)),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            for (var i = 0; i <= kRootDepth; i++)
                              _rootNode(k, i, slot),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _rootNode(RootKind k, int i, double size) {
    final level = hero.upgrades.root(k);
    final repeat = i == kRootDepth;
    return _NodeSlot(
      icon: repeat ? UiIcon.plus : _rootIcon(k),
      size: size,
      bought: repeat ? level > kRootDepth : level > i,
      open: repeat ? level >= kRootDepth : level == i,
      gold: i == 2,
      count: repeat && level > kRootDepth ? level - kRootDepth : null,
      onTap: () => onTap(k, i),
    );
  }
}

/// Dark earth with stones and a strip of grass on top.
class _SoilPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF3A2A1E), Color(0xFF1A120C)],
        ).createShader(r),
    );
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, 5),
      Paint()..color = const Color(0xFF3E5A2A),
    );
    final rnd = math.Random(7);
    final stone = Paint()..color = const Color(0xFF4A3A2E);
    for (var i = 0; i < 40; i++) {
      canvas.drawRect(
        Rect.fromLTWH(
          rnd.nextDouble() * size.width,
          8 + rnd.nextDouble() * size.height,
          3 + rnd.nextDouble() * 6,
          2 + rnd.nextDouble() * 4,
        ),
        stone,
      );
    }
    // A root running down each column.
    final root = Paint()
      ..color = const Color(0xFF5A3E28)
      ..strokeWidth = 6;
    for (var c = 0; c < 4; c++) {
      final x = size.width * (c + .5) / 4;
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), root);
    }
  }

  @override
  bool shouldRepaint(_SoilPainter old) => false;
}
