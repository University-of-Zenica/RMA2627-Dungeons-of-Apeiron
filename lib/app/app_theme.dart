import 'package:flutter/material.dart';

/// Dark medieval palette: cold stone, torch-lit gold and blood red.
class AppColors {
  static const stoneDark = Color(0xFF16130F);
  static const stone = Color(0xFF2A241D);
  static const stoneLight = Color(0xFF3D342A);
  static const gold = Color(0xFFD9A441);
  static const parchment = Color(0xFFE8D9B5);
  static const blood = Color(0xFF8E1F1F);
}

class AppTheme {
  static ThemeData dark() {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.gold,
      brightness: Brightness.dark,
      primary: AppColors.gold,
      surface: AppColors.stone,
      error: AppColors.blood,
    );
    const borderSide = BorderSide(color: AppColors.gold, width: 1.5);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: AppColors.stoneDark,
      fontFamily: 'serif',
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.stone,
        foregroundColor: AppColors.parchment,
        centerTitle: true,
      ),
      cardTheme: const CardThemeData(
        color: AppColors.stone,
        shape: RoundedRectangleBorder(
          side: BorderSide(color: AppColors.stoneLight, width: 2),
          borderRadius: BorderRadius.all(Radius.circular(4)),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.stoneLight,
          foregroundColor: AppColors.parchment,
          side: borderSide,
          minimumSize: const Size(180, 48),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(4)),
          ),
        ),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
        focusedBorder: OutlineInputBorder(borderSide: borderSide),
      ),
    );
  }
}
