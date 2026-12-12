import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const purple = Color(0xFF7B5CFF);
  static const purpleSoft = Color(0xFFF0EBFF);
  static const red = Color(0xFFE53935);
  static const redDeep = Color(0xFFC62828);
  static const green = Color(0xFF2E7D32);
  static const blue = Color(0xFF1E88E5);
  static const navBlue = Color(0xFF2F6BFF);
  static const orange = Color(0xFFF59E0B);
  static const late = Color(0xFFE67E22);
  static const textPrimary = Color(0xFF1A1A1A);
  static const textSecondary = Color(0xFF6B7280);
  static const scaffold = Color(0xFFF7F8FA);
  static const card = Colors.white;
}

/// App-wide Material 3 theme aligned with ClockMe shared tokens
/// (`home_extra_sections.dart` / More aliases).
ThemeData buildAppTheme() {
  const canvas = Color(0xFFFAF8FF);
  const surface = Color(0xFFFFFFFF);
  const onSurface = Color(0xFF1A1B21);
  const line = Color(0xFFC6C6D0);
  const primarySoft = Color(0xFFDBE1FF);
  const onPrimaryContainer = Color(0xFF334479);

  final scheme = ColorScheme.fromSeed(
    seedColor: AppColors.navBlue,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppColors.navBlue,
    onPrimary: Colors.white,
    primaryContainer: primarySoft,
    onPrimaryContainer: onPrimaryContainer,
    surface: canvas,
    surfaceContainerLowest: surface,
    surfaceContainerHigh: const Color(0xFFE9E7EF),
    onSurface: onSurface,
    onSurfaceVariant: const Color(0xFF45464F),
    error: const Color(0xFFBA1A1A),
    errorContainer: const Color(0xFFFFDAD6),
    onError: Colors.white,
    outlineVariant: line,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: canvas,
    fontFamily: 'PlusJakartaSans',
    // Match horilla_mobile: skip ripple paint on every tap — feels snappier.
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    splashColor: Colors.transparent,
    textTheme: ThemeData.light().textTheme.apply(
      fontFamily: 'PlusJakartaSans',
      bodyColor: onSurface,
      displayColor: onSurface,
    ),
    primaryTextTheme: ThemeData.light().primaryTextTheme.apply(
      fontFamily: 'PlusJakartaSans',
      bodyColor: Colors.white,
      displayColor: Colors.white,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: canvas,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      foregroundColor: onSurface,
    ),
    cardTheme: CardThemeData(
      elevation: 0,
      color: surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    // Fade is cheaper than the default M3 zoom transition.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.windows: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.linux: FadeUpwardsPageTransitionsBuilder(),
        TargetPlatform.fuchsia: FadeUpwardsPageTransitionsBuilder(),
      },
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.navBlue, width: 1.5),
      ),
    ),
  );
}
