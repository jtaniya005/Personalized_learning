import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

import '../state/app_settings.dart';
import '../theme/app_theme.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/page_transitions.dart';
import '../services/auth_service.dart';
import 'onboarding_screen.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _introController;
  late final Animation<double> _logoScale;
  late final Animation<double> _logoFade;
  late final Animation<double> _wordmarkFade;
  late final Animation<Offset> _wordmarkSlide;
  late final Animation<double> _taglineFade;

  @override
  void initState() {
    super.initState();

    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );

    _logoScale = Tween<double>(begin: 0.78, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.0, 0.68, curve: Curves.easeOutBack),
      ),
    );

    _logoFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.0, 0.50, curve: Curves.easeOut),
    );

    _wordmarkFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.36, 0.84, curve: Curves.easeOut),
    );

    _wordmarkSlide = Tween<Offset>(
      begin: const Offset(0, 0.22),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.36, 0.84, curve: Curves.easeOutCubic),
      ),
    );

    _taglineFade = CurvedAnimation(
      parent: _introController,
      curve: const Interval(0.58, 1.0, curve: Curves.easeOut),
    );

    _introController.forward();
    _autoAdvance();
  }

  Future<void> _autoAdvance() async {
    await Future.wait<dynamic>([
      AuthService.restoreSession().then((ok) async {
        if (ok) await AuthService.getProfile();
        return ok;
      }).catchError((_) => false),
      Future.delayed(const Duration(milliseconds: 2200)),
    ]);

    if (!mounted) return;

    final cachedUser = AuthService.currentUser;
    final firebaseUser = FirebaseAuth.instance.currentUser;

    Widget nextScreen;
    if (cachedUser != null) {
      final studentClass = (cachedUser['student_class'] as num?)?.toInt() ?? 10;
      final studentName = (cachedUser['name'] ?? 'Amit').toString();
      final avatarIndex = (cachedUser['avatar_index'] as num?)?.toInt() ?? 0;
      nextScreen = HomeScreen(
        studentClass: studentClass,
        studentName: studentName,
        avatarIndex: avatarIndex,
      );
    } else if (firebaseUser != null) {
      nextScreen = HomeScreen(
        studentClass: 10,
        studentName: firebaseUser.displayName ?? 'Amit',
        avatarIndex: 0,
      );
    } else {
      nextScreen = const OnboardingScreen();
    }

    Navigator.of(context).pushAndRemoveUntil(
      FadeSlidePageRoute(page: nextScreen),
      (route) => false,
    );
  }

  @override
  void dispose() {
    _introController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppThemeScope.of(context);
    AppLocale.of(context);

    return Scaffold(
      backgroundColor: AppColors.paper,
      body: Stack(
        children: [
          // Soft ambient lavender radial glow behind emblem
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.06),
                  radius: 0.88,
                  colors: [
                    AppColors.lavenderTint.withOpacity(0.85),
                    AppColors.lavenderSurface.withOpacity(0.40),
                    AppColors.paper,
                  ],
                  stops: const [0.0, 0.50, 1.0],
                ),
              ),
            ),
          ),

          // Delicate top-right & bottom-left ambient lavender orbs
          Positioned(
            top: -80,
            right: -60,
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.lavender.withOpacity(0.14),
                    AppColors.lavender.withOpacity(0.0),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            bottom: -90,
            left: -70,
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.lavenderLight.withOpacity(0.14),
                    AppColors.lavenderLight.withOpacity(0.0),
                  ],
                ),
              ),
            ),
          ),

          // Centered Bespoke Emblem + Clean Wordmark + Subtle Tagline (no loader)
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FadeTransition(
                  opacity: _logoFade,
                  child: ScaleTransition(
                    scale: _logoScale,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.lavenderTint.withOpacity(0.45),
                        border: Border.all(
                          color: AppColors.borderHighlight.withOpacity(0.55),
                          width: 1.2,
                        ),
                      ),
                      child: const BookLogoWidget(size: 108),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                FadeTransition(
                  opacity: _wordmarkFade,
                  child: SlideTransition(
                    position: _wordmarkSlide,
                    child: RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: 'Learn',
                            style: GoogleFonts.poppins(
                              fontSize: 33,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.textDark
                                  : AppColors.deepLavender,
                              letterSpacing: -0.9,
                            ),
                          ),
                          TextSpan(
                            text: 'Buddy',
                            style: GoogleFonts.poppins(
                              fontSize: 33,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.primaryText
                                  : AppColors.lavender,
                              letterSpacing: -0.9,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                FadeTransition(
                  opacity: _taglineFade,
                  child: Text(
                    tr(context, 'splash_tagline'),
                    style: GoogleFonts.inter(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w500,
                      color: AppColors.textMuted,
                      letterSpacing: 0.2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
