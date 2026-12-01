import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/page_transitions.dart';
import '../services/auth_service.dart';
import 'onboarding_screen.dart';
import 'auth_choice_screen.dart';
import 'home_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _scaleAnimation;
  bool _checkedAuth = false;
  Widget? _destinationScreen;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeIn,
    );

    _scaleAnimation = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _animController,
        curve: Curves.easeOutBack,
      ),
    );

    _animController.forward();
    _checkAuthState();
  }

  Future<void> _checkAuthState() async {
    await Future.wait<dynamic>([
      AuthService.restoreSession(),
      Future.delayed(const Duration(milliseconds: 1400)),
    ]);

    if (!mounted) return;

    final cachedUser = AuthService.currentUser;
    final firebaseUser = FirebaseAuth.instance.currentUser;

    if (cachedUser != null) {
      final studentClass = (cachedUser['student_class'] as num?)?.toInt() ?? 10;
      final studentName = (cachedUser['name'] ?? 'Amit').toString();
      final avatarIndex = (cachedUser['avatar_index'] as num?)?.toInt() ?? 0;
      _destinationScreen = HomeScreen(
        studentClass: studentClass,
        studentName: studentName,
        avatarIndex: avatarIndex,
      );
      Navigator.of(context).pushReplacement(
        FadeSlidePageRoute(page: _destinationScreen!),
      );
      return;
    } else if (firebaseUser != null) {
      _destinationScreen = HomeScreen(
        studentClass: 10,
        studentName: firebaseUser.displayName ?? 'Amit',
        avatarIndex: 0,
      );
      Navigator.of(context).pushReplacement(
        FadeSlidePageRoute(page: _destinationScreen!),
      );
      return;
    }

    setState(() {
      _checkedAuth = true;
    });
  }

  void _goToNext() {
    Navigator.of(context).push(
      FadeSlidePageRoute(page: const OnboardingScreen()),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF9F5),
      body: LavenderWaveBackground(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: Column(
            children: [
              const SizedBox(height: 18),

              // ── Top Book Logo ──
              ScaleTransition(
                scale: _scaleAnimation,
                child: const BookLogoWidget(size: 64),
              ),
              const SizedBox(height: 16),

              // ── Brand Title: Learn (Deep Lavender) Buddy (Cream Peach / Coral) ──
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  children: [
                    TextSpan(
                      text: 'Learn ',
                      style: GoogleFonts.poppins(
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFF483F72),
                        letterSpacing: -0.5,
                      ),
                    ),
                    TextSpan(
                      text: 'Buddy',
                      style: GoogleFonts.poppins(
                        fontSize: 32,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFE07A5F),
                        letterSpacing: -0.5,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),

              // ── Subtitle ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Text(
                  'Your AI-Powered\nPersonalized Learning\nCompanion',
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFF7C728E),
                    height: 1.35,
                  ),
                ),
              ),

              const Spacer(),

              // ── 3D Robot Mascot Illustration ──
              const RobotMascotWidget(size: 190),

              const Spacer(),

              // ── Bottom Dot Indicators + Round Purple Forward Button ──
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Dot indicators (Screen 1 has first dot active)
                    Row(
                      children: [
                        _buildDot(isActive: true),
                        const SizedBox(width: 6),
                        _buildDot(isActive: false),
                        const SizedBox(width: 6),
                        _buildDot(isActive: false),
                      ],
                    ),

                    // Round Deep Lavender Forward Button
                    GestureDetector(
                      onTap: _goToNext,
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF483F72),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF483F72).withOpacity(0.35),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDot({required bool isActive}) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: isActive ? 22 : 8,
      height: 8,
      decoration: BoxDecoration(
        color: isActive ? const Color(0xFF483F72) : const Color(0xFFD6CEE5),
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }
}
