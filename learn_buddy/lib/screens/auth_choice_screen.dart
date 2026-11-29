import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import '../widgets/cyberpunk_decorations.dart';
import '../widgets/page_transitions.dart';
import 'login_screen.dart';
import 'register_screen.dart';

class AuthChoiceScreen extends StatelessWidget {
  const AuthChoiceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CyberpunkColors.bgDark,
      body: CyberpunkBackground(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 26),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Spacer(flex: 3),

                // Glowing AI Mascot
                const Center(
                  child: GlowingRobotMascot(size: 110),
                ),
                const SizedBox(height: 22),

                // Brand Title
                Text(
                  'Learn Buddy',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 38,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: -0.8,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),

                // Subtitle
                Text(
                  'Your AI Mentor & Study Companion\nfor Class 10 & 12',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: const Color(0xFFA5B4FC).withOpacity(0.88),
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),

                // Feature Highlights row
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.center,
                  children: [
                    _buildFeatureChip('✨ AI Voice Mentor'),
                    _buildFeatureChip('📊 Marksheet OCR'),
                    _buildFeatureChip('🚀 Adaptive RAG'),
                  ],
                ),

                const Spacer(flex: 4),

                // ── 1. Get Started Button (Cyan to Purple Gradient) ──
                GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    FadeSlidePageRoute(page: const RegisterScreen()),
                  ),
                  child: Container(
                    width: double.infinity,
                    height: 52,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [CyberpunkColors.neonCyan, CyberpunkColors.neonPurple],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: CyberpunkColors.neonCyan.withOpacity(0.35),
                          blurRadius: 14,
                          offset: const Offset(-2, 3),
                        ),
                        BoxShadow(
                          color: CyberpunkColors.neonPurple.withOpacity(0.35),
                          blurRadius: 14,
                          offset: const Offset(2, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Get Started',
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.white),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 14),

                // ── 2. Login Button (Dark Frosted Glass) ──
                GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    FadeSlidePageRoute(page: const LoginScreen()),
                  ),
                  child: Container(
                    width: double.infinity,
                    height: 52,
                    decoration: BoxDecoration(
                      color: const Color(0xFF14192E).withOpacity(0.7),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: Colors.white.withOpacity(0.14),
                        width: 1.1,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        'Log In',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 20),

                // ── 3. Footer Link ──
                GestureDetector(
                  onTap: () => Navigator.of(context).push(
                    FadeSlidePageRoute(page: const RegisterScreen()),
                  ),
                  child: RichText(
                    text: TextSpan(
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13.5,
                        color: CyberpunkColors.textMuted,
                      ),
                      children: const [
                        TextSpan(text: 'New here? '),
                        TextSpan(
                          text: 'Create Account',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: CyberpunkColors.neonCyan,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureChip(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0xFF161B33).withOpacity(0.7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.white.withOpacity(0.1),
          width: 1,
        ),
      ),
      child: Text(
        label,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: CyberpunkColors.textWhite,
        ),
      ),
    );
  }
}
