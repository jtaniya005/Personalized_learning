import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../state/app_settings.dart';
import 'app_theme.dart';

/// Unified with Learn Buddy — Lavender Cream Theme (Light & Dark aware)
/// Delegates dynamic surface, border, and text tokens to AppColors so
/// all voice screens and widgets stay 100% consistent with the rest of the app.
class VoiceAppColors {
  static bool get _dark => isDarkNotifier.value;

  // Dynamic Background & Surface Palette
  static Color get bgPrimary => AppColors.paper;
  static Color get bgSecondary => AppColors.warmCreamSurface;
  static Color get bgSurface => AppColors.paperCard;
  static Color get bgCard => AppColors.paperCard;

  // Lavender & Cream Peach Accents
  static const Color primaryPurple = AppColors.lavender;
  static const Color primaryIndigo = AppColors.deepLavender;
  static const Color primaryCyan = AppColors.lavender;
  static const Color accentNeon = AppColors.creamPeach;
  static Color get primaryAction => AppColors.primaryAction;

  // Status Colors
  static const Color statusOnline = AppColors.lightGreen;
  static const Color statusOffline = AppColors.marigoldDeep;
  static Color get statusWarning =>
      _dark ? AppColors.creamPeach : const Color(0xFFB45309);
  static const Color recordingRed = AppColors.marigoldDeep;

  // Dynamic Text Colors
  static Color get textPrimary => AppColors.textDark;
  static Color get textSecondary => AppColors.textMuted;
  static Color get textMuted => AppColors.textSubtle;

  // Dynamic Lavender Surface & Borders
  static Color get glassWhite => AppColors.lavenderSurface;
  static Color get glassBorder => AppColors.borderWarm;
  static Color get glassBorderHighlight => AppColors.borderHighlight;

  // Gradients
  static const LinearGradient purpleCyanGradient = LinearGradient(
    colors: [primaryIndigo, primaryPurple],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient indigoPurpleGradient = LinearGradient(
    colors: [primaryIndigo, primaryPurple],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient recordingGradient = LinearGradient(
    colors: [AppColors.marigoldDeep, AppColors.softCoral],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static RadialGradient get ambientRadial => RadialGradient(
        center: const Alignment(0.0, -0.4),
        radius: 1.2,
        colors: _dark
            ? [
                AppColors.lavender.withOpacity(0.18),
                AppColors.deepLavender.withOpacity(0.14),
                AppColors.paper.withOpacity(0.0),
              ]
            : [
                AppColors.lavender.withOpacity(0.13),
                AppColors.creamPeach.withOpacity(0.10),
                AppColors.paper.withOpacity(0.0),
              ],
      );
}

class VoiceAppTheme {
  static ThemeData get darkTheme {
    final isDark = isDarkNotifier.value;
    return ThemeData(
      useMaterial3: true,
      brightness: isDark ? Brightness.dark : Brightness.light,
      scaffoldBackgroundColor: VoiceAppColors.bgPrimary,
      primaryColor: VoiceAppColors.primaryAction,
      colorScheme: isDark
          ? ColorScheme.dark(
              primary: VoiceAppColors.primaryAction,
              secondary: VoiceAppColors.primaryPurple,
              surface: VoiceAppColors.bgSurface,
              error: VoiceAppColors.statusOffline,
              onPrimary: Colors.white,
              onSurface: VoiceAppColors.textPrimary,
            )
          : ColorScheme.light(
              primary: VoiceAppColors.primaryAction,
              secondary: VoiceAppColors.primaryPurple,
              surface: VoiceAppColors.bgSurface,
              error: VoiceAppColors.statusOffline,
              onPrimary: Colors.white,
              onSurface: VoiceAppColors.textPrimary,
            ),
      textTheme: GoogleFonts.interTextTheme(
        isDark ? ThemeData.dark().textTheme : ThemeData.light().textTheme,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        iconTheme: IconThemeData(color: VoiceAppColors.textPrimary),
      ),
      cardTheme: CardThemeData(
        color: VoiceAppColors.bgCard,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: VoiceAppColors.glassBorder, width: 1.2),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: VoiceAppColors.bgSurface,
        hintStyle: TextStyle(color: VoiceAppColors.textMuted, fontSize: 14),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide(color: VoiceAppColors.glassBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide(color: VoiceAppColors.glassBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(24),
          borderSide: BorderSide(
              color: VoiceAppColors.primaryAction, width: 1.5),
        ),
      ),
    );
  }
}
