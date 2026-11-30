import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/page_transitions.dart';
import 'auth_choice_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _currentSlide = 1; // 0, 1, 2

  final List<Map<String, String>> _slides = [
    {
      'title': 'Learn with AI Buddy',
      'body': 'Your round-the-clock tutor for concepts, doubt-clearing and exam tips.',
    },
    {
      'title': 'Personalized\nLearning for You',
      'body': 'AI-powered study plans,\nsmart practice and\ncontinuous guidance.',
    },
    {
      'title': 'Smart Diagnostic &\nProgress Tracking',
      'body': 'Scan marksheets, uncover weak areas, and level up with fun brain-breaks.',
    },
  ];

  void _finish() {
    Navigator.of(context).pushReplacement(
      FadeSlidePageRoute(page: const AuthChoiceScreen()),
    );
  }

  void _next() {
    if (_currentSlide < _slides.length - 1) {
      setState(() => _currentSlide++);
    } else {
      _finish();
    }
  }

  @override
  Widget build(BuildContext context) {
    final slide = _slides[_currentSlide];

    return Scaffold(
      backgroundColor: const Color(0xFFFFF9F5),
      body: LavenderWaveBackground(
        child: Column(
          children: [
            // ── Top Bar with Skip ──
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 12, 20, 0),
                child: TextButton(
                  onPressed: _finish,
                  child: Text(
                    'Skip',
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF7C728E),
                    ),
                  ),
                ),
              ),
            ),

            const Spacer(),

            // ── Student Desk with Laptop & Glowing Lightbulb ──
            const StudentDeskIllustration(size: 230),

            const SizedBox(height: 36),

            // ── Heading ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Text(
                slide['title']!,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF2D2342),
                  height: 1.25,
                ),
              ),
            ),
            const SizedBox(height: 14),

            // ── Subheading ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 36),
              child: Text(
                slide['body']!,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w400,
                  color: const Color(0xFF7C728E),
                  height: 1.45,
                ),
              ),
            ),

            const Spacer(),

            // ── Bottom Indicators + Deep Lavender Forward Button ──
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Dot indicators
                  Row(
                    children: List.generate(_slides.length, (i) {
                      final isActive = _currentSlide == i;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          width: isActive ? 22 : 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: isActive
                                ? const Color(0xFF483F72)
                                : const Color(0xFFD6CEE5),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      );
                    }),
                  ),

                  // Deep Lavender Round Forward Button
                  GestureDetector(
                    onTap: _next,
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
    );
  }
}
