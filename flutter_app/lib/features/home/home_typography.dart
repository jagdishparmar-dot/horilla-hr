import 'package:flutter/material.dart';

/// MoneyTrack-style home type: Inter for titles and body.
abstract final class HomeType {
  static const headlineFamily = 'Inter';
  static const bodyFamily = 'Inter';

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
