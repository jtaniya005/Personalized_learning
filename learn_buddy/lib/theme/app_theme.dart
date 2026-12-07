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

  // Lavender Cream Primary Palette (Official Design Spec)
  static const Color deepLavender = Color(0xFF483F72);
  static const Color lavender = Color(0xFF7B62B1);
  static const Color lavenderLight = Color(0xFF9E8BC7);
  static const Color lavenderSoft = Color(0xFFEDE7F6);
  static const Color lavenderBorder = Color(0xFFD6CBE8);

  static const Color creamPeach = Color(0xFFF0C38E);
  static const Color warmCream = Color(0xFFF9E9DE);
  static const Color softCoral = Color(0xFFF5A89A);
  static const Color lightGreen = Color(0xFF4CAF50);

  // Dynamic Surfaces & Backgrounds (Light = Lavender Cream, Dark = Deep Lavender Night)
  static Color get paper => _dark ? const Color(0xFF13101E) : const Color(0xFFFFF9F5);
  static Color get paperCard => _dark ? const Color(0xFF1E1A2F) : Colors.white;
  static Color get cardLight => _dark ? const Color(0xFF25203A) : const Color(0xFFFDFBF9);
  static Color get inputBg => _dark ? const Color(0xFF221C35) : const Color(0xFFFDFBF7);
  static Color get rule => _dark ? const Color(0xFF332A4C) : const Color(0xFFF1EAE2);
  static Color get borderWarm => _dark ? const Color(0xFF332A4C) : const Color(0xFFECE4D9);
  static Color get borderHighlight => _dark ? const Color(0xFF473B6B) : const Color(0xFFD6CBE8);
  static Color get divider => _dark ? const Color(0xFF332A4C) : const Color(0xFFE8E0F0);
  static Color get dotInactive => _dark ? const Color(0xFF3E355C) : const Color(0xFFD6CEE5);
  static Color get lavenderTint => _dark ? const Color(0xFF2A2242) : const Color(0xFFEDE7F6);
  static Color get lavenderSurface => _dark ? const Color(0xFF231D38) : const Color(0xFFF4EFF9);
  static Color get mascotAura => _dark ? const Color(0xFF2A2242) : const Color(0xFFF0EBF8);
  static Color get bulbBg => _dark ? const Color(0xFF3A311D) : const Color(0xFFFFF8E1);
  static Color get warmCreamSurface => _dark ? const Color(0xFF2B2238) : const Color(0xFFF9E9DE);
  static Color get primaryAction => _dark ? const Color(0xFF7B62B1) : const Color(0xFF483F72);
  /// High-contrast lavender for text, icons, and pills on dark or tinted surfaces.
  static Color get primaryText => _dark ? const Color(0xFFC4B5FD) : const Color(0xFF483F72);

  // Signature Primary Lavender Gradient (unified across Hero cards, CTAs, and FABs)
  static LinearGradient get primaryGradient => _dark
      ? const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF8C73C7), Color(0xFF6B53A6)],
        )
      : const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF6551B2), Color(0xFF483F72)],
        );

  // Semantic Status Surfaces & Text
  static Color get successBg => _dark ? const Color(0xFF1B3A24) : const Color(0xFFE8F5E9);
  static Color get successText => _dark ? const Color(0xFF81C784) : const Color(0xFF2E7D32);
  static Color get errorBg => _dark ? const Color(0xFF3D1E24) : const Color(0xFFFFEBEE);
  static Color get errorText => _dark ? const Color(0xFFEF9A9A) : const Color(0xFFC62828);
  /// Solid destructive / recording fill guaranteed to have strong contrast with white foreground.
  static Color get errorAction => _dark ? const Color(0xFFD93848) : const Color(0xFFC62828);

  // Harmonious Subject Accents (Light & Dark accessible)
  static Color get subjectMath => _dark ? const Color(0xFFC4B5FD) : const Color(0xFF5B45A8);
  static Color get subjectMathBg => _dark ? const Color(0xFF2B2246) : const Color(0xFFEDE7F8);
  static Color get subjectPhysics => _dark ? const Color(0xFF7DD3FC) : const Color(0xFF0369A1);
  static Color get subjectPhysicsBg => _dark ? const Color(0xFF162C3D) : const Color(0xFFE0F2FE);
  static Color get subjectChemistry => _dark ? const Color(0xFFFDA4AF) : const Color(0xFFBE4B3B);
  static Color get subjectChemistryBg => _dark ? const Color(0xFF3A2026) : const Color(0xFFFEEBE7);
  static Color get subjectEnglish => _dark ? const Color(0xFF6EE7B7) : const Color(0xFF0F766E);
  static Color get subjectEnglishBg => _dark ? const Color(0xFF14342F) : const Color(0xFFE2F5F1);

  /// Adaptive card shadow for light & dark surfaces.
  static List<BoxShadow> get cardShadow => _dark
      ? [
          BoxShadow(
            color: Colors.black.withOpacity(0.32),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ]
      : [
          BoxShadow(
            color: deepLavender.withOpacity(0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ];

  /// Subtle crisp card border for both light and dark themes.
  static Color get cardBorder =>
      _dark ? const Color(0xFF3B3159) : const Color(0xFFF1EAE2);

  // Text Colors
  static Color get textDark => _dark ? const Color(0xFFF5F3FA) : const Color(0xFF2D2342);
  static Color get textMuted => _dark ? const Color(0xFFA89EBD) : const Color(0xFF7C728E);
  static Color get textSubtle => _dark ? const Color(0xFF8C82A6) : const Color(0xFFA59CB6);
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
          primary: AppColors.primaryAction,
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
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primaryAction,
            foregroundColor: Colors.white,
            elevation: 2,
            shadowColor: AppColors.primaryAction.withOpacity(0.3),
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            textStyle: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: AppColors.paperCard,
          hintStyle: GoogleFonts.inter(color: AppColors.textSubtle, fontSize: 14),
          prefixIconColor: AppColors.textMuted,
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: AppColors.borderWarm),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: AppColors.borderWarm),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: AppColors.primaryAction, width: 1.5),
          ),
        ),
        timePickerTheme: TimePickerThemeData(
          backgroundColor: AppColors.paperCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: AppColors.rule),
          ),
          dialBackgroundColor: AppColors.lavenderSurface,
          dialHandColor: AppColors.primaryAction,
          dialTextColor: WidgetStateColor.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? Colors.white
                  : AppColors.textDark),
          hourMinuteColor: WidgetStateColor.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? AppColors.lavenderTint
                  : AppColors.lavenderSurface),
          hourMinuteTextColor: WidgetStateColor.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? AppColors.primaryText
                  : AppColors.textDark),
          dayPeriodColor: WidgetStateColor.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? AppColors.primaryAction
                  : AppColors.lavenderSurface),
          dayPeriodTextColor: WidgetStateColor.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? Colors.white
                  : AppColors.textMuted),
          dayPeriodBorderSide: BorderSide(color: AppColors.rule),
          entryModeIconColor: AppColors.textMuted,
          helpTextStyle: GoogleFonts.poppins(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.textMuted,
          ),
          cancelButtonStyle: TextButton.styleFrom(
            foregroundColor: AppColors.textMuted,
          ),
          confirmButtonStyle: TextButton.styleFrom(
            foregroundColor: AppColors.primaryText,
            textStyle: GoogleFonts.poppins(fontWeight: FontWeight.w700),
          ),
        ),
      );
}
