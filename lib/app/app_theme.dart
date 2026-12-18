import 'package:flutter/material.dart';

import '../ui/fonts.dart';
import '../ui/skin.dart';

/// Dark medieval palette: cold stone, torch-lit gold and blood red.
class AppColors {
  static const stoneDark = Color(0xFF16130F);
  static const stone = Color(0xFF2A241D);
  static const stoneLight = Color(0xFF3D342A);
  static const gold = Color(0xFFD9A441);
  static const parchment = Color(0xFFE8D9B5);
  static const blood = Color(0xFF8E1F1F);
  static const good = Color(0xFF9AD88A);
  static const warn = Color(0xFFE8A060);
  static const bad = Color(0xFFFF7A60);
}

/// Material defaults in the colours of the active [UiSkin]; most screens draw
/// their own boards and buttons on top (see `lib/ui/`).
class AppTheme {
  static ThemeData of(UiSkin s) {
    final scheme = ColorScheme.fromSeed(
      seedColor: s.trim,
      brightness: Brightness.dark,
      primary: s.trim,
      surface: s.frameDark,
      error: AppColors.bad,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: Colors.black,
      fontFamily: UiFont.body,
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: s.frameDark,
          border: Border.all(color: s.trim),
          borderRadius: BorderRadius.circular(4),
        ),
        textStyle: TextStyle(color: s.isLight ? s.boardLight : s.text),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStatePropertyAll(s.trim.withValues(alpha: .8)),
        trackColor: WidgetStatePropertyAll(s.frameDark.withValues(alpha: .6)),
        thickness: const WidgetStatePropertyAll(6),
        radius: const Radius.circular(3),
        thumbVisibility: const WidgetStatePropertyAll(true),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: s.trim,
        selectionColor: s.trim.withValues(alpha: .4),
        selectionHandleColor: s.trim,
      ),
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
        },
      ),
    );
  }
}
