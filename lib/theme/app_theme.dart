import 'package:flutter/material.dart';
import 'app_colors.dart';

export 'app_colors.dart';

class AppTheme {
  static ThemeData buildTheme({
    required bool isDark,
    required Color primary,
    Color? success,
    Color? warning,
    Color? partial,
    double uiScale = 1.0,
  }) {
    final scale = uiScale.clamp(0.85, 1.25);
    final density = scale <= 1.02
        ? VisualDensity.compact
        : VisualDensity.standard;
    final hsl = HSLColor.fromColor(primary);
    final primaryLight = hsl.withLightness((hsl.lightness + 0.15).clamp(0.0, 1.0)).toColor();
    final primaryDark = hsl.withLightness((hsl.lightness - 0.10).clamp(0.0, 1.0)).toColor();
    AppColors.primary = primary;
    AppColors.primaryLight = primaryLight;
    AppColors.primaryDark = primaryDark;

    if (isDark) {
      return ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        visualDensity: density,
        iconTheme: IconThemeData(size: 20 * scale, color: AppColors.lightBorder),
        primaryIconTheme: IconThemeData(size: 20 * scale, color: AppColors.lightBorder),
        colorScheme: ColorScheme.fromSeed(
          seedColor: primary,
          primary: primaryLight,
          secondary: primary,
          brightness: Brightness.dark,
          surface: AppColors.darkCard,
        ),
        primaryColor: primary,
        scaffoldBackgroundColor: AppColors.darkScaffold,
        cardTheme: CardThemeData(
          color: AppColors.darkCard,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: AppColors.darkBorder, width: 1),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.darkCard,
          foregroundColor: AppColors.white,
          elevation: 0,
          centerTitle: false,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          isDense: true,
          fillColor: AppColors.darkCard,
          labelStyle: const TextStyle(fontSize: 12),
          hintStyle: const TextStyle(fontSize: 11.5),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.slate),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: const BorderSide(color: AppColors.darkBorder),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(color: primaryLight, width: 1.8),
          ),
          contentPadding: EdgeInsets.symmetric(
            horizontal: 11 * scale,
            vertical: 10 * scale,
          ),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: primaryLight,
            foregroundColor: AppColors.black,
            elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
            padding: EdgeInsets.symmetric(
              horizontal: 16 * scale,
              vertical: 11 * scale,
            ),
          ),
        ),
      );
    }

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      visualDensity: density,
      iconTheme: IconThemeData(size: 20 * scale, color: AppColors.lightText),
      primaryIconTheme: IconThemeData(size: 20 * scale, color: AppColors.lightText),
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        secondary: primaryLight,
        brightness: Brightness.light,
        surface: AppColors.white,
      ),
      primaryColor: primary,
      scaffoldBackgroundColor: AppColors.lightScaffold,
      cardTheme: CardThemeData(
        color: AppColors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: AppColors.lightBorder, width: 1),
        ),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.white,
        foregroundColor: AppColors.black,
        elevation: 0,
        centerTitle: false,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        isDense: true,
        fillColor: AppColors.white,
        labelStyle: const TextStyle(fontSize: 12),
        hintStyle: const TextStyle(fontSize: 11.5),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.lightInputBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.lightBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: primary, width: 1.8),
        ),
        contentPadding: EdgeInsets.symmetric(
          horizontal: 11 * scale,
          vertical: 10 * scale,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primary,
          foregroundColor: AppColors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
          padding: EdgeInsets.symmetric(
            horizontal: 16 * scale,
            vertical: 11 * scale,
          ),
        ),
      ),
    );
  }

  static ThemeData lightTheme = buildTheme(isDark: false, primary: AppColors.primary);
  static ThemeData darkTheme = buildTheme(isDark: true, primary: AppColors.primary);
}
