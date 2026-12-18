import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/app_router.dart';
import '../../../ui/dungeon_backdrop.dart';
import '../../../ui/gate.dart';
import '../../../ui/paint.dart';
import '../../../ui/widgets.dart';
import '../../settings/presentation/settings_dialog.dart';
import '../../auth/data/auth_repository.dart';
import '../../character/domain/character_class.dart';
import '../../character/presentation/pixel_art.dart';
import '../../social/data/guild_social_controller.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  /// Giving up a paused run frees the gear and starts from room 1 again.
  Future<void> _abandon(
    BuildContext context,
    WidgetRef ref,
    PlayerCharacter hero,
  ) async {
    final sure = await askApeiron(
      context,
      title: 'Abandon the run?',
      message:
          'The run at room ${hero.run!.room + 1} is lost and the next one '
          'starts at room 1. Aperon and gear are kept.',
      confirm: 'Abandon',
      cancel: 'Keep it',
      danger: true,
    );
    if (sure) {
      ref.read(rosterProvider.notifier).update(hero.copyWith(clearRun: true));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hero = ref.watch(characterProvider);
    final run = hero?.run;
    void go(String route, [Object? extra]) => context.push(route, extra: extra);
    final has = hero != null;
    // Locked guilds still open: the page says how to unlock them.
    final guildsOpen = ref.watch(guildsUnlockedProvider);
    final left = <(String, UiIcon, VoidCallback?)>[
      ('Co-op', UiIcon.torches, has ? () => go(Routes.coop) : null),
      ('Leaderboard', UiIcon.trophy, () => go(Routes.leaderboard)),
      (
        'Guilds',
        guildsOpen ? UiIcon.banner : UiIcon.padlock,
        has ? () => go(Routes.guilds) : null,
      ),
      ('Profile', UiIcon.profile, () => go(Routes.profile)),
    ];
    final right = <(String, UiIcon, VoidCallback?)>[
      ('Shop', UiIcon.pouch, has ? () => go(Routes.shop) : null),
      ('Armory', UiIcon.anvil, has ? () => go(Routes.armory) : null),
      ('Heroes', UiIcon.helmet, () => go(Routes.heroes)),
      ('Skill tree', UiIcon.star, has ? () => go(Routes.skills) : null),
    ];
    Widget column(List<(String, UiIcon, VoidCallback?)> items) => Column(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final (label, icon, action) in items)
          PlankButton(
            label: label,
            icon: icon,
            width: 184,
            height: 46,
            fontSize: 15,
            onPressed: action,
          ),
      ],
    );

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          const Positioned.fill(child: ApeironBackdrop()),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(54, 2, 54, 8),
              child: Column(
                children: [
                  TitleBanner(
                    title: 'Dungeons of Apeiron',
                    subtitle: hero == null
                        ? 'Create a hero to begin'
                        : '${hero.name}, Level ${hero.level} '
                              '${hero.characterClass.displayName}',
                    height: 84,
                    width: 470,
                  ),
                  const SizedBox(height: 12),
                  Expanded(
                    child: Board(
                      crest: true,
                      padding: const EdgeInsets.fromLTRB(14, 16, 14, 8),
                      child: Row(
                        children: [
                          column(left),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _EnterPanel(
                              hero: hero,
                              onEnter: hero == null
                                  ? () => go(Routes.character)
                                  : () => go(Routes.game),
                              onAbandon: run == null
                                  ? null
                                  : () => _abandon(context, ref, hero!),
                            ),
                          ),
                          const SizedBox(width: 12),
                          column(right),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (hero != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Column(
                        children: [
                          PortraitFrame(
                            width: 44,
                            height: 52,
                            child: HeroPortrait(hero, size: 30),
                          ),
                        ],
                      ),
                    ),
                  const Spacer(),
                  if (hero != null) ...[
                    CurrencyChip(amount: hero.aperon, height: 30),
                    const SizedBox(width: 6),
                  ],
                  RoundButton(
                    icon: UiIcon.gear,
                    tooltip: 'Settings',
                    size: 40,
                    onPressed: () => showSettings(context),
                  ),
                  const SizedBox(width: 6),
                  RoundButton(
                    icon: UiIcon.logout,
                    tooltip: 'Logout',
                    size: 40,
                    onPressed: () async {
                      await ref.read(authControllerProvider.notifier).logout();
                      if (context.mounted) context.go(Routes.login);
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The big carved panel in the middle: a dungeon door between two torches.
class _EnterPanel extends StatefulWidget {
  const _EnterPanel({
    required this.hero,
    required this.onEnter,
    required this.onAbandon,
  });
  final PlayerCharacter? hero;
  final VoidCallback onEnter;
  final VoidCallback? onAbandon;

  @override
  State<_EnterPanel> createState() => _EnterPanelState();
}

class _EnterPanelState extends State<_EnterPanel>
    with SingleTickerProviderStateMixin {
  bool _down = false;

  /// The pixel gate needs the game's artwork, which the backdrop loads.
  late final Future<DungeonScene>? _art = ApeironBackdrop.animated
      ? DungeonScene.load()
      : null;

  @override
  void initState() {
    super.initState();
    if (ApeironBackdrop.animated) menuClock.attach(this);
  }

  @override
  void dispose() {
    if (ApeironBackdrop.animated) menuClock.detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = context.skin;
    final run = widget.hero?.run;
    final label = widget.hero == null
        ? 'Create Hero'
        : run == null
        ? 'Enter Dungeon'
        : 'Continue (room ${run.room + 1})';
    return Column(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _down = true),
            onTapCancel: () => setState(() => _down = false),
            onTapUp: (_) => setState(() => _down = false),
            onTap: widget.onEnter,
            child: Semantics(
              button: true,
              label: label,
              child: CustomPaint(
                painter: Pixelated(_PanelPainter(s, _down)),
                foregroundPainter: Pixelated(_PanelFrame(s, _down)),
                child: Padding(
                  padding: const EdgeInsets.all(_PanelPainter.edge),
                  child: Column(
                    children: [
                      Expanded(
                        child: FutureBuilder<DungeonScene>(
                          future: _art,
                          builder: (context, snap) => CustomPaint(
                            painter: snap.hasData
                                ? DungeonGatePainter(
                                    open: _down,
                                    time: menuClock,
                                  )
                                : _GatePainter(s, _down),
                            size: Size.infinite,
                          ),
                        ),
                      ),
                      SizedBox(
                        height: _PanelPainter.strip,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: GoldTitle(
                                label,
                                size: 22,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (widget.onAbandon != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: PlankButton(
              label: 'Abandon run',
              icon: UiIcon.skull,
              height: 32,
              onPressed: widget.onAbandon,
            ),
          ),
      ],
    );
  }
}

/// The panel's back: a glow when pressed and the dark nameplate strip.
class _PanelPainter extends CustomPainter {
  _PanelPainter(this.skin, this.pressed);
  final UiSkin skin;
  final bool pressed;

  static const edge = 10.0, strip = 44.0;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1),
      const Radius.circular(10),
    );
    canvas.drawRRect(
      r.inflate(3),
      Paint()
        ..color = skin.glow.withValues(alpha: pressed ? .55 : .18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    final plate = Rect.fromLTRB(
      edge,
      size.height - edge - strip,
      size.width - edge,
      size.height - edge,
    );
    UiPaint.surface(
      canvas,
      plate,
      UiSkinShade.darker(skin.copyAsBanner, .35),
      seed: 12,
      plank: 300,
    );
  }

  @override
  bool shouldRepaint(_PanelPainter old) =>
      old.skin.id != skin.id || old.pressed != pressed;
}

/// Frame over the gate, with a trim line above the nameplate.
class _PanelFrame extends CustomPainter {
  _PanelFrame(this.skin, this.pressed);
  final UiSkin skin;
  final bool pressed;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(1),
      const Radius.circular(10),
    );
    UiPaint.frame(canvas, r, skin, thickness: 9, gems: false);
    final y = size.height - _PanelPainter.edge - _PanelPainter.strip;
    final from = Offset(_PanelPainter.edge, y);
    final to = Offset(size.width - _PanelPainter.edge, y);
    canvas.drawLine(
      from,
      to,
      Paint()
        ..color = const Color(0xCC000000)
        ..strokeWidth = 4,
    );
    canvas.drawLine(
      from,
      to,
      Paint()
        ..color = skin.trim
        ..strokeWidth = 2,
    );
    UiPaint.gem(canvas, Offset(size.width / 2, y), 7, skin.glow);
    if (pressed) {
      canvas.drawRRect(r, Paint()..color = const Color(0x22000000));
    }
  }

  @override
  bool shouldRepaint(_PanelFrame old) =>
      old.skin.id != skin.id || old.pressed != pressed;
}

/// The dungeon gate between two torches.
class _GatePainter extends CustomPainter {
  _GatePainter(this.skin, this.lit);
  final UiSkin skin;
  final bool lit;

  @override
  void paint(Canvas canvas, Size size) =>
      UiGate.paint(canvas, Offset.zero & size, skin, lit: lit);

  @override
  bool shouldRepaint(_GatePainter old) =>
      old.skin.id != skin.id || old.lit != lit;
}
