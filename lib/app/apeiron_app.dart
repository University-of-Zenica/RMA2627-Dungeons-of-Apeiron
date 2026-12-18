import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../features/settings/data/ui_settings.dart';
import '../features/shop/data/shop_controller.dart';
import '../features/social/presentation/invite_flow.dart';
import '../game/art/sfx.dart';
import '../ui/gui_scale.dart';
import '../ui/widgets.dart';
import 'app_router.dart';
import 'app_theme.dart';

class ApeironApp extends ConsumerStatefulWidget {
  const ApeironApp({super.key});

  @override
  ConsumerState<ApeironApp> createState() => _ApeironAppState();
}

class _ApeironAppState extends ConsumerState<ApeironApp> {
  late final AppLifecycleListener _lifecycle;
  GoRouter? _router;

  @override
  void initState() {
    super.initState();
    // The music shares the output with other apps now, so it has to be
    // paused by hand when the game goes to the background.
    _lifecycle = AppLifecycleListener(
      onHide: Music.pause,
      onShow: Music.resume,
    );
  }

  /// The menus have their own theme; the dungeon plays its own music.
  void _routeChanged() {
    final path = _router?.routerDelegate.currentConfiguration.uri.path;
    if (path != null && path != Routes.game) Music.play(Music.titleTrack);
  }

  @override
  void dispose() {
    _router?.routerDelegate.removeListener(_routeChanged);
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final skin = ref.watch(uiSkinProvider);
    final scale = ref.watch(uiSettingsProvider.select((s) => s.guiScale));
    final router = ref.watch(routerProvider);
    if (!identical(router, _router)) {
      _router?.routerDelegate.removeListener(_routeChanged);
      _router = router..routerDelegate.addListener(_routeChanged);
      WidgetsBinding.instance.addPostFrameCallback((_) => _routeChanged());
    }
    return MaterialApp.router(
      title: 'Dungeons of Apeiron',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.of(skin),
      routerConfig: router,
      builder: (context, child) => SkinScope(
        skin: skin,
        child: GuiScale(
          scale: scale,
          child: InviteBanner(child: child ?? const SizedBox()),
        ),
      ),
    );
  }
}
