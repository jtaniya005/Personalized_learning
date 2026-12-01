import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

/// ─────────────────────────────────────────────────────────
/// Lavender Cream Theme — Core Reusable UI Components
/// ─────────────────────────────────────────────────────────

/// Background with smooth bottom lavender & cream waves
class LavenderWaveBackground extends StatelessWidget {
  final Widget child;
  final bool showBottomWave;

  const LavenderWaveBackground({
    super.key,
    required this.child,
    this.showBottomWave = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFFFFF9F5),
      child: Stack(
        children: [
          if (showBottomWave)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 180,
              child: CustomPaint(
                painter: _BottomWavePainter(),
              ),
            ),
          SafeArea(child: child),
        ],
      ),
    );
  }
}

class _BottomWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Soft Peach lower wave
    final peachPaint = Paint()
      ..color = const Color(0xFFF9E9DE).withOpacity(0.65)
      ..style = PaintingStyle.fill;

    final peachPath = Path()
      ..moveTo(0, size.height * 0.45)
      ..quadraticBezierTo(
        size.width * 0.35,
        size.height * 0.15,
        size.width * 0.7,
        size.height * 0.5,
      )
      ..quadraticBezierTo(
        size.width * 0.88,
        size.height * 0.65,
        size.width,
        size.height * 0.4,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(peachPath, peachPaint);

    // Lavender top organic wave
    final lavenderPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          const Color(0xFF7B62B1).withOpacity(0.35),
          const Color(0xFF483F72).withOpacity(0.40),
        ],
      ).createShader(Rect.fromLTWH(0, 0, size.width, size.height))
      ..style = PaintingStyle.fill;

    final lavenderPath = Path()
      ..moveTo(0, size.height * 0.65)
      ..quadraticBezierTo(
        size.width * 0.25,
        size.height * 0.85,
        size.width * 0.55,
        size.height * 0.6,
      )
      ..quadraticBezierTo(
        size.width * 0.85,
        size.height * 0.35,
        size.width,
        size.height * 0.55,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();

    canvas.drawPath(lavenderPath, lavenderPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Open Book Logo in Deep Lavender with Soft Glow
class BookLogoWidget extends StatelessWidget {
  final double size;
  const BookLogoWidget({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFF0EBF8),
        borderRadius: BorderRadius.circular(size * 0.28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7B62B1).withOpacity(0.18),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Center(
        child: Icon(
          Icons.menu_book_rounded,
          color: const Color(0xFF483F72),
          size: size * 0.58,
        ),
      ),
    );
  }
}

/// Cute 3D-Styled White Robot Mascot reading an orange book with headphones
class RobotMascotWidget extends StatelessWidget {
  final double size;
  const RobotMascotWidget({super.key, this.size = 180});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Soft back aura glow
          Container(
            width: size * 0.88,
            height: size * 0.88,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFF0EBF8).withOpacity(0.7),
            ),
          ),

          // Robot Head
          Positioned(
            top: size * 0.12,
            child: Container(
              width: size * 0.68,
              height: size * 0.56,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(size * 0.24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 18,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Center(
                // Purple Face Screen
                child: Container(
                  width: size * 0.52,
                  height: size * 0.38,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2D2342),
                    borderRadius: BorderRadius.circular(size * 0.16),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // Smiling eye left
                      _buildSmilingEye(size),
                      SizedBox(width: size * 0.12),
                      // Smiling eye right
                      _buildSmilingEye(size),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Headphone Left
          Positioned(
            left: size * 0.08,
            top: size * 0.22,
            child: Container(
              width: size * 0.14,
              height: size * 0.26,
              decoration: BoxDecoration(
                color: const Color(0xFFF0C38E),
                borderRadius: BorderRadius.circular(size * 0.08),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                  ),
                ],
              ),
            ),
          ),

          // Headphone Right
          Positioned(
            right: size * 0.08,
            top: size * 0.22,
            child: Container(
              width: size * 0.14,
              height: size * 0.26,
              decoration: BoxDecoration(
                color: const Color(0xFFF0C38E),
                borderRadius: BorderRadius.circular(size * 0.08),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                  ),
                ],
              ),
            ),
          ),

          // Open Orange Book at bottom
          Positioned(
            bottom: size * 0.08,
            child: Container(
              padding: EdgeInsets.symmetric(
                horizontal: size * 0.12,
                vertical: size * 0.08,
              ),
              decoration: BoxDecoration(
                color: const Color(0xFFF0C38E),
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFF0C38E).withOpacity(0.4),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.auto_stories_rounded,
                    color: const Color(0xFF483F72),
                    size: size * 0.18,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'LB',
                    style: GoogleFonts.poppins(
                      fontWeight: FontWeight.w800,
                      fontSize: size * 0.12,
                      color: const Color(0xFF483F72),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSmilingEye(double size) {
    return Container(
      width: size * 0.1,
      height: size * 0.06,
      decoration: BoxDecoration(
        color: const Color(0xFFB39DDB),
        borderRadius: BorderRadius.circular(size * 0.03),
      ),
    );
  }
}

/// Student Desk Illustration (Student with Laptop, Books & Idea Lightbulb)
class StudentDeskIllustration extends StatelessWidget {
  final double size;
  const StudentDeskIllustration({super.key, this.size = 200});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Background soft purple cloud
          Container(
            width: size * 0.85,
            height: size * 0.85,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFEDE7F6).withOpacity(0.7),
            ),
          ),

          // Glowing Idea Lightbulb
          Positioned(
            top: size * 0.05,
            right: size * 0.22,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF8E1),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.amber.withOpacity(0.35),
                    blurRadius: 12,
                    spreadRadius: 2,
                  ),
                ],
              ),
              child: const Icon(
                Icons.lightbulb_rounded,
                color: Color(0xFFFFA000),
                size: 26,
              ),
            ),
          ),

          // Student Avatar / Silhouette
          Positioned(
            top: size * 0.24,
            child: Container(
              width: size * 0.44,
              height: size * 0.44,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFF7B62B1),
              ),
              child: const Center(
                child: Icon(
                  Icons.person_rounded,
                  color: Colors.white,
                  size: 64,
                ),
              ),
            ),
          ),

          // Laptop on desk
          Positioned(
            bottom: size * 0.14,
            child: Container(
              width: size * 0.48,
              height: size * 0.16,
              decoration: BoxDecoration(
                color: const Color(0xFF483F72),
                borderRadius: BorderRadius.circular(8),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.12),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Center(
                child: Icon(
                  Icons.menu_book_rounded,
                  color: Colors.white70,
                  size: 20,
                ),
              ),
            ),
          ),

          // Stack of books on left
          Positioned(
            bottom: size * 0.14,
            left: size * 0.12,
            child: Column(
              children: [
                Container(
                  width: 32,
                  height: 8,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0C38E),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 2),
                Container(
                  width: 38,
                  height: 9,
                  decoration: BoxDecoration(
                    color: const Color(0xFF7B62B1),
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 2),
                Container(
                  width: 44,
                  height: 10,
                  decoration: BoxDecoration(
                    color: const Color(0xFF483F72),
                    borderRadius: BorderRadius.circular(3),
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

/// 4-Step Progress Indicator (e.g. for Marksheet Onboarding)
class StepProgressIndicator extends StatelessWidget {
  final int currentStep; // 1 to 4
  final int totalSteps;

  const StepProgressIndicator({
    super.key,
    required this.currentStep,
    this.totalSteps = 4,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 24,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(totalSteps * 2 - 1, (index) {
          if (index.isOdd) {
            // Connecting line
            final stepIndex = (index ~/ 2) + 1;
            final isCompleted = currentStep > stepIndex;
            return Container(
              width: 28,
              height: 2.5,
              color: isCompleted
                  ? const Color(0xFF483F72)
                  : const Color(0xFFE2DCF0),
            );
          } else {
            // Circle node
            final stepNumber = (index ~/ 2) + 1;
            final isActive = currentStep >= stepNumber;
            final isCurrent = currentStep == stepNumber;

            return Container(
              width: isCurrent ? 14 : 10,
              height: isCurrent ? 14 : 10,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: isActive
                    ? const Color(0xFF483F72)
                    : const Color(0xFFD3CCE3),
                border: isCurrent
                    ? Border.all(color: const Color(0xFFEDE7F6), width: 2)
                    : null,
              ),
            );
          }
        }),
      ),
    );
  }
}

/// Clean Lavender Primary Pill Button
class LavenderButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool showArrow;
  final double? width;
  final double height;
  final Color backgroundColor;

  const LavenderButton({
    super.key,
    required this.label,
    required this.onTap,
    this.showArrow = true,
    this.width,
    this.height = 54,
    this.backgroundColor = const Color(0xFF483F72),
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width ?? double.infinity,
      height: height,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: backgroundColor,
          foregroundColor: Colors.white,
          elevation: 2,
          shadowColor: backgroundColor.withOpacity(0.35),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 24),
        ),
        onPressed: onTap,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            if (showArrow) ...[
              const SizedBox(width: 8),
              const Icon(Icons.arrow_forward_rounded, size: 19, color: Colors.white),
            ],
          ],
        ),
      ),
    );
  }
}

/// Segmented Pill Tab Switcher (e.g. Login / Sign Up, or Overview / Subjects / Tests)
class SegmentedPillTab extends StatelessWidget {
  final List<String> tabs;
  final int selectedIndex;
  final ValueChanged<int> onTabSelected;

  const SegmentedPillTab({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onTabSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFF4EFF9),
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: const Color(0xFFE8E0F3), width: 1),
      ),
      child: Row(
        children: List.generate(tabs.length, (i) {
          final isSelected = selectedIndex == i;
          return Expanded(
            child: GestureDetector(
              onTap: () => onTabSelected(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: isSelected ? const Color(0xFF483F72) : Colors.transparent,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: const Color(0xFF483F72).withOpacity(0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Text(
                    tabs[i],
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      color: isSelected ? Colors.white : const Color(0xFF7C728E),
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// Clean Lavender Card with warm cream / white surface
class LavenderCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final VoidCallback? onTap;
  final Color? backgroundColor;

  const LavenderCard({
    super.key,
    required this.child,
    this.padding,
    this.onTap,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final cardWidget = Container(
      padding: padding ?? const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: backgroundColor ?? Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFF1EAE2), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF483F72).withOpacity(0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: cardWidget,
      );
    }
    return cardWidget;
  }
}
