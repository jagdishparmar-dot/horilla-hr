import 'package:flutter/material.dart';

/// Horilla mobile type: Plus Jakarta for titles/body, JetBrains for numbers.
abstract final class HomeType {
  static const headlineFamily = 'PlusJakartaSans';
  static const bodyFamily = 'PlusJakartaSans';
  static const monoFamily = 'JetBrainsMono';

  static TextStyle headline({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
    List<FontFeature>? fontFeatures,
  }) {
    return (textStyle ?? const TextStyle()).copyWith(
      fontFamily: headlineFamily,
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: height,
      fontFeatures: fontFeatures,
    );
  }

  static TextStyle body({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
  }) {
    return (textStyle ?? const TextStyle()).copyWith(
      fontFamily: bodyFamily,
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static TextStyle mono({
    TextStyle? textStyle,
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
    List<FontFeature>? fontFeatures,
  }) {
    return (textStyle ?? const TextStyle()).copyWith(
      fontFamily: monoFamily,
      color: color,
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      height: height,
      fontFeatures: fontFeatures,
    );
  }

  static ThemeData? _cached;
  static int? _cacheKey;

  /// Cached per brightness / primary / scaffold — avoids allocating ThemeData
  /// on every Home / Requests / More rebuild.
  static ThemeData of(BuildContext context) {
    final base = Theme.of(context);
    final key = Object.hash(
      base.brightness,
      base.colorScheme.primary,
      base.scaffoldBackgroundColor,
    );
    if (_cached != null && _cacheKey == key) return _cached!;
    _cacheKey = key;
    return _cached = ThemeData(
      useMaterial3: true,
      colorScheme: base.colorScheme,
      scaffoldBackgroundColor: base.scaffoldBackgroundColor,
      fontFamily: bodyFamily,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      textTheme: base.textTheme.apply(fontFamily: bodyFamily),
      primaryTextTheme: base.primaryTextTheme.apply(fontFamily: bodyFamily),
      appBarTheme: base.appBarTheme,
      cardTheme: CardThemeData(
        elevation: 0,
        color: base.colorScheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}
