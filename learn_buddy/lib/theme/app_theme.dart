import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../state/app_settings.dart';

/// ─────────────────────────────────────────────────────────
/// DESIGN SYSTEM — "Lavender Cream Theme (Learn Buddy)"
/// Exactly matches the official Learn Buddy design guide:
/// - #483F72 (Deep Lavender)
/// - #7B62B1 (Lavender)
/// - #F0C38E (Cream Peach)
/// - #F9E9DE (Warm Cream)
/// - #F5A89A (Soft Coral)
/// - Typography: Poppins & Inter (Clean & Modern)
/// ─────────────────────────────────────────────────────────
class AppColors {
  AppColors._();

  static bool get _dark => isDarkNotifier.value;

  // Lavender Cream Primary Palette
  static const Color deepLavender = Color(0xFF483F72);
  static const Color lavender = Color(0xFF7B62B1);
  static const Color lavenderLight = Color(0xFF9E8BC7);
  static const Color lavenderSoft = Color(0xFFEDE7F6);
  static const Color lavenderBorder = Color(0xFFD6CBE8);

  static const Color creamPeach = Color(0xFFF0C38E);
  static const Color warmCream = Color(0xFFF9E9DE);
  static const Color softCoral = Color(0xFFF5A89A);
  static const Color lightGreen = Color(0xFF4CAF50);

  // Backgrounds & Surfaces
  static Color get paper => _dark ? const Color(0xFF13101E) : const Color(0xFFFFF9F5);
  static Color get paperCard => _dark ? const Color(0xFF1E1A2F) : Colors.white;
  static Color get cardLight => _dark ? const Color(0xFF25203A) : const Color(0xFFFDFBF9);
  static Color get inputBg => _dark ? const Color(0xFF221C35) : const Color(0xFFFDFBF7);
  static Color get rule => _dark ? const Color(0xFF332A4C) : const Color(0xFFECE4D9);

  // Text Colors
  static Color get textDark => _dark ? const Color(0xFFF5F3FA) : const Color(0xFF2D2342);
  static Color get textMuted => _dark ? const Color(0xFFA89EBD) : const Color(0xFF7C728E);
  static Color get ink => textDark;
  static Color get inkSoft => textMuted;

  // Accents & Compatibility
  static const Color marigold = Color(0xFFF0C38E);
  static const Color marigoldDeep = Color(0xFFE07A5F);
  static const Color coral = Color(0xFFF5A89A);
  static const Color sage = Color(0xFF4CAF50);
  static const Color skyInk = Color(0xFF7B62B1);
  static const Color teal = Color(0xFF5E4B8B);
  static const Color grape = Color(0xFF483F72);
}

class AppText {
  AppText._();

  static TextTheme get textTheme => TextTheme(
        displayLarge: GoogleFonts.poppins(
          fontSize: 32,
          fontWeight: FontWeight.w700,
          color: AppColors.textDark,
          height: 1.2,
        ),
        headlineMedium: GoogleFonts.poppins(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: AppColors.textDark,
        ),
        titleMedium: GoogleFonts.poppins(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          color: AppColors.textDark,
        ),
        bodyLarge: GoogleFonts.inter(
          fontSize: 15,
          fontWeight: FontWeight.w400,
          color: AppColors.textDark,
          height: 1.45,
        ),
        bodyMedium: GoogleFonts.inter(
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
          color: AppColors.textMuted,
          height: 1.4,
        ),
        labelSmall: GoogleFonts.inter(
          fontSize: 11,
          fontWeight: FontWeight.w500,
          letterSpacing: 0.3,
          color: AppColors.textMuted,
        ),
      );
}

class AppTheme {
  AppTheme._();

  static ThemeData get theme => ThemeData(
        useMaterial3: true,
        brightness: isDarkNotifier.value ? Brightness.dark : Brightness.light,
        scaffoldBackgroundColor: AppColors.paper,
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.deepLavender,
          primary: AppColors.deepLavender,
          secondary: AppColors.lavender,
          surface: AppColors.paperCard,
          brightness: isDarkNotifier.value ? Brightness.dark : Brightness.light,
        ),
        textTheme: AppText.textTheme,
        appBarTheme: AppBarTheme(
          backgroundColor: AppColors.paper,
          elevation: 0,
          surfaceTintColor: Colors.transparent,
          titleTextStyle: AppText.textTheme.titleMedium,
          iconTheme: IconThemeData(color: AppColors.textDark),
        ),
      );
}
