import 'package:flutter/material.dart';

import 'models.dart';

/// MoneyTrack-inspired tokens for the Attendance Summary and Shift tabs.
///
/// Scoped to Attendance only. Status semantics stay the same; fills sit on
/// the blue-gray canvas. Text muted stays AA-safe on white and [page].
class AttendancePalette {
  AttendancePalette._();

  // MoneyTrack surfaces
  static const page = Color(0xFFF0F2FA);
  static const surface = Color(0xFFFFFFFF);
  static const surfaceVariant = Color(0xFFF5F7FF);
  static const track = Color(0xFFE8ECF8);
  static const primary = Color(0xFF1B4FD8);
  static const primaryContainer = Color(0xFFDDE5FF);
  static const primaryDark = Color(0xFF1340B0);
  static const textPrimary = Color(0xFF0F172A);
  /// AA-safe on white and [page] (MoneyTrack `#64748B` fails small-text AA).
  static const textMuted = Color(0xFF475569);
  static const textSecondary = Color(0xFF64748B);
  static const success = Color(0xFF0EA472);
  static const shadow = Color(0xFF000000);
  static const outline = Color(0xFFCBD5E1);

  static const textGreen = Color(0xFF166534);
  static const textAmber = Color(0xFF9A5700);
  static const textRed = Color(0xFFB42318);
  static const textTeal = Color(0xFF0E7490);
  static const textBlue = Color(0xFF1B4FD8);
  static const textPurple = Color(0xFF6D28D9);

  static const cardRadius = 20.0;
  static const pillRadius = 100.0;

  static Color accent(AttendanceStatus status) => switch (status) {
    AttendanceStatus.present || AttendanceStatus.overtime => textGreen,
    AttendanceStatus.late || AttendanceStatus.shortHours => textAmber,
    AttendanceStatus.missingOut || AttendanceStatus.absent => textRed,
    AttendanceStatus.leave => textBlue,
    AttendanceStatus.holiday => textTeal,
    AttendanceStatus.weekend || AttendanceStatus.none => textMuted,
  };

  /// Status chip and calendar-cell fill.
  static Color pill(AttendanceStatus status) => switch (status) {
    AttendanceStatus.present || AttendanceStatus.overtime => const Color(
      0xFFD1FAE5,
    ),
    AttendanceStatus.late || AttendanceStatus.shortHours => const Color(
      0xFFFEF3C7,
    ),
    AttendanceStatus.missingOut || AttendanceStatus.absent => const Color(
      0xFFFEE2E2,
    ),
    AttendanceStatus.leave => const Color(0xFFDDE5FF),
    AttendanceStatus.holiday => const Color(0xFFCFFAFE),
    AttendanceStatus.weekend || AttendanceStatus.none => const Color(
      0xFFE8ECF8,
    ),
  };

  /// Full-row fill on the Shift tab. Same lightness band across statuses.
  static Color shiftSurface(AttendanceStatus status) => switch (status) {
    AttendanceStatus.present => const Color(0xFFF3FAF7),
    AttendanceStatus.overtime => const Color(0xFFF2F9F6),
    AttendanceStatus.late || AttendanceStatus.shortHours => const Color(
      0xFFFFF8EF,
    ),
    AttendanceStatus.missingOut || AttendanceStatus.absent => const Color(
      0xFFFDF6F5,
    ),
    AttendanceStatus.leave => const Color(0xFFF5F7FF),
    AttendanceStatus.holiday => const Color(0xFFF3FAFB),
    AttendanceStatus.weekend || AttendanceStatus.none => const Color(
      0xFFF7F8FB,
    ),
  };

  static Color shiftBorder(AttendanceStatus status) => switch (status) {
    AttendanceStatus.present || AttendanceStatus.overtime => const Color(
      0xFFBBF7D0,
    ),
    AttendanceStatus.late || AttendanceStatus.shortHours => const Color(
      0xFFFDE68A,
    ),
    AttendanceStatus.missingOut || AttendanceStatus.absent => const Color(
      0xFFFECACA,
    ),
    AttendanceStatus.leave => const Color(0xFFC7D2FE),
    AttendanceStatus.holiday => const Color(0xFFA5F3FC),
    AttendanceStatus.weekend || AttendanceStatus.none => const Color(
      0xFFE2E8F0,
    ),
  };

  static BoxDecoration card({
    double radius = cardRadius,
    Color? color,
    Color? borderColor,
    double borderWidth = 0,
    double lift = 1,
  }) {
    return BoxDecoration(
      color: color ?? surface,
      borderRadius: BorderRadius.circular(radius),
      border: borderWidth > 0
          ? Border.all(color: borderColor ?? outline, width: borderWidth)
          : null,
      boxShadow: [
        BoxShadow(
          color: shadow.withValues(alpha: 0.05 * lift),
          blurRadius: 12 * lift,
          offset: Offset(0, 4 * lift),
        ),
      ],
    );
  }

  static const colorScheme = ColorScheme.light(
    primary: primary,
    onPrimary: Colors.white,
    primaryContainer: primaryContainer,
    onPrimaryContainer: Color(0xFF0D2A7A),
    secondary: success,
    onSecondary: Colors.white,
    surface: surface,
    onSurface: textPrimary,
    surfaceContainerHighest: surfaceVariant,
    onSurfaceVariant: textSecondary,
    error: textRed,
    onError: Colors.white,
    outline: outline,
  );
}

/// Plus Jakarta for Attendance titles and body (Horilla mobile UI face).
abstract final class AttendanceType {
  static const family = 'PlusJakartaSans';

  static const monoFamily = 'JetBrainsMono';

  static TextStyle headline({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
    String? fontFamily,
  }) {
    return TextStyle(
      fontFamily: fontFamily ?? family,
      color: color ?? AttendancePalette.textPrimary,
      fontSize: fontSize ?? 20,
      fontWeight: fontWeight ?? FontWeight.w700,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static TextStyle body({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontFamily: family,
      color: color ?? AttendancePalette.textSecondary,
      fontSize: fontSize ?? 14,
      fontWeight: fontWeight ?? FontWeight.w500,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static TextStyle mono({
    Color? color,
    double? fontSize,
    FontWeight? fontWeight,
    double? letterSpacing,
    double? height,
  }) {
    return TextStyle(
      fontFamily: monoFamily,
      color: color ?? AttendancePalette.textPrimary,
      fontSize: fontSize ?? 13,
      fontWeight: fontWeight ?? FontWeight.w700,
      letterSpacing: letterSpacing,
      height: height,
    );
  }

  static ThemeData? _cached;

  /// Stable theme — Attendance colors are constants, so one ThemeData is enough.
  static ThemeData of(BuildContext context) {
    final existing = _cached;
    if (existing != null) return existing;
    final base = Theme.of(context);
    return _cached = ThemeData(
      useMaterial3: true,
      colorScheme: AttendancePalette.colorScheme,
      scaffoldBackgroundColor: AttendancePalette.page,
      splashFactory: NoSplash.splashFactory,
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      textTheme: base.textTheme.apply(
        fontFamily: family,
        bodyColor: AttendancePalette.textPrimary,
        displayColor: AttendancePalette.textPrimary,
      ),
      fontFamily: family,
    );
  }
}
