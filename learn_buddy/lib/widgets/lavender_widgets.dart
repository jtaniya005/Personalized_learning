import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import 'animated_scale_press.dart';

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
      width: double.infinity,
      height: double.infinity,
      color: AppColors.paper,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (showBottomWave)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 180,
              child: CustomPaint(
                painter: _BottomWavePainter(
                  peachColor: AppColors.warmCreamSurface.withOpacity(0.65),
                ),
              ),
            ),
          SafeArea(child: child),
        ],
      ),
    );
  }
}

class _BottomWavePainter extends CustomPainter {
  final Color peachColor;
  _BottomWavePainter({required this.peachColor});

  @override
  void paint(Canvas canvas, Size size) {
    // Soft Peach lower wave
    final peachPaint = Paint()
      ..color = peachColor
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
          AppColors.lavender.withOpacity(0.35),
          AppColors.deepLavender.withOpacity(0.40),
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
  bool shouldRepaint(covariant _BottomWavePainter oldDelegate) =>
      oldDelegate.peachColor != peachColor;
}

/// Bespoke Learn Buddy Vector Brand Mark (SVG)
class BookLogoWidget extends StatelessWidget {
  final double size;
  const BookLogoWidget({super.key, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.27),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepLavender.withOpacity(0.24),
            blurRadius: size * 0.34,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      child: SvgPicture.asset(
        'assets/learnbuddy_appicon.svg',
        width: size,
        height: size,
        fit: BoxFit.contain,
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
              color: AppColors.mascotAura.withOpacity(0.75),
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
              color: AppColors.lavenderTint.withOpacity(0.75),
            ),
          ),

          // Glowing Idea Lightbulb
          Positioned(
            top: size * 0.05,
            right: size * 0.22,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.bulbBg,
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

/// Step Progress Indicator with smooth animated pill & track
class StepProgressIndicator extends StatelessWidget {
  final int currentStep; // 1 to totalSteps
  final int totalSteps;

  const StepProgressIndicator({
    super.key,
    required this.currentStep,
    this.totalSteps = 3,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 24,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(totalSteps * 2 - 1, (index) {
          if (index.isOdd) {
            final stepIndex = (index ~/ 2) + 1;
            final isCompleted = currentStep > stepIndex;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              width: 28,
              height: 3,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(
                color: isCompleted
                    ? AppColors.primaryAction
                    : AppColors.dotInactive,
                borderRadius: BorderRadius.circular(2),
              ),
            );
          } else {
            final stepNumber = (index ~/ 2) + 1;
            final isActive = currentStep >= stepNumber;
            final isCurrent = currentStep == stepNumber;

            return AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              width: isCurrent ? 22 : 10,
              height: 10,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                color: isActive
                    ? AppColors.primaryAction
                    : AppColors.dotInactive,
                boxShadow: isCurrent
                    ? [
                        BoxShadow(
                          color: AppColors.primaryAction.withOpacity(0.35),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ]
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
  final Color? backgroundColor;

  const LavenderButton({
    super.key,
    required this.label,
    required this.onTap,
    this.showArrow = true,
    this.width,
    this.height = 54,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final useCustomColor = backgroundColor != null;
    final bg = backgroundColor ?? AppColors.primaryAction;
    return AnimatedScalePress(
      child: Container(
        width: width ?? double.infinity,
        height: height,
        decoration: BoxDecoration(
          color: useCustomColor ? bg : null,
          gradient: useCustomColor ? null : AppColors.primaryGradient,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: bg.withOpacity(0.28),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(16),
            splashColor: Colors.white24,
            highlightColor: Colors.white10,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  if (showArrow) ...[
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward_rounded, size: 18, color: Colors.white),
                  ],
                ],
              ),
            ),
          ),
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
        color: AppColors.lavenderSurface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppColors.rule, width: 1),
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
                  color: isSelected ? AppColors.primaryAction : Colors.transparent,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: isSelected
                      ? [
                          BoxShadow(
                            color: AppColors.primaryAction.withOpacity(0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: Text(
                      tabs[i],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 14,
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                        color: isSelected ? Colors.white : AppColors.textMuted,
                      ),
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
        color: backgroundColor ?? AppColors.paperCard,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cardBorder, width: 1.2),
        boxShadow: AppColors.cardShadow,
      ),
      child: child,
    );

    if (onTap != null) {
      return AnimatedScalePress(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: cardWidget,
        ),
      );
    }
    return cardWidget;
  }
}

/// Smooth Animated Circular Progress Ring in Lavender Cream palette
class AnimatedProgressRing extends StatelessWidget {
  final double progress; // 0.0 to 1.0
  final double size;
  final double strokeWidth;
  final Color progressColor;
  final Color trackColor;
  final Widget? child;

  const AnimatedProgressRing({
    super.key,
    required this.progress,
    this.size = 76,
    this.strokeWidth = 7.5,
    this.progressColor = AppColors.creamPeach,
    this.trackColor = Colors.white24,
    this.child,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return SizedBox(
          width: size,
          height: size,
          child: CustomPaint(
            painter: _ProgressRingPainter(
              progress: value,
              strokeWidth: strokeWidth,
              progressColor: progressColor,
              trackColor: trackColor,
            ),
            child: Center(child: child),
          ),
        );
      },
    );
  }
}

/// Reusable hero banner with subtle ambient circles in the Lavender Cream gradient.
class LavenderHeroBanner extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Gradient? gradient;
  final VoidCallback? onTap;

  const LavenderHeroBanner({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.borderRadius = 24,
    this.gradient,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final banner = Container(
      decoration: BoxDecoration(
        gradient: gradient ?? AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: [
          BoxShadow(
            color: AppColors.deepLavender.withOpacity(0.28),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Stack(
          children: [
            Positioned(
              top: -36,
              right: -28,
              child: Container(
                width: 132,
                height: 132,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.08),
                ),
              ),
            ),
            Positioned(
              bottom: -44,
              left: -24,
              child: Container(
                width: 118,
                height: 118,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.05),
                ),
              ),
            ),
            Padding(
              padding: padding,
              child: child,
            ),
          ],
        ),
      ),
    );

    if (onTap != null) {
      return AnimatedScalePress(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: banner,
        ),
      );
    }
    return banner;
  }
}

/// Consistent light/dark-aware ChoiceChip pill in Lavender Cream style.
class LavenderChoiceChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? selectedColor;

  const LavenderChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.selectedColor,
  });

  @override
  Widget build(BuildContext context) {
    final activeBg = selectedColor ?? AppColors.primaryAction;

    return AnimatedScalePress(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? activeBg : AppColors.paperCard,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? activeBg : AppColors.cardBorder,
              width: 1.2,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: activeBg.withOpacity(0.24),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: selected ? Colors.white : AppColors.textDark,
            ),
          ),
        ),
      ),
    );
  }
}

/// Shared premium chapter input + numbered 10+ chapter quick-pick pill tray
/// used across Quiz, Swipe Flashcards, and 1-Tap Cheat Sheet screens.
class ChapterPickerSection extends StatelessWidget {
  final String title;
  final TextEditingController controller;
  final String hintText;
  final List<String> chapters;
  final ValueChanged<String> onChapterSelected;

  const ChapterPickerSection({
    super.key,
    this.title = 'Chapter / Topic',
    required this.controller,
    required this.hintText,
    required this.chapters,
    required this.onChapterSelected,
  });

  @override
  Widget build(BuildContext context) {
    final current = controller.text.trim().toLowerCase();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: GoogleFonts.poppins(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: AppColors.textDark,
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.lavenderTint,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.borderHighlight),
              ),
              child: Text(
                '${chapters.length} Chapters',
                style: GoogleFonts.poppins(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryText,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: controller,
          style: GoogleFonts.inter(
            fontSize: 13.5,
            fontWeight: FontWeight.w500,
            color: AppColors.textDark,
          ),
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: GoogleFonts.inter(fontSize: 13, color: AppColors.textSubtle),
            prefixIcon: Icon(
              Icons.menu_book_rounded,
              size: 19,
              color: AppColors.primaryText,
            ),
            filled: true,
            fillColor: AppColors.paperCard,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: AppColors.cardBorder, width: 1.2),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: AppColors.primaryAction, width: 1.5),
            ),
          ),
        ),
        if (chapters.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.cardLight,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.cardBorder, width: 1.1),
            ),
            child: Wrap(
              spacing: 6,
              runSpacing: 7,
              children: List.generate(chapters.length, (idx) {
                final c = chapters[idx];
                final isPicked = current == c.toLowerCase();
                final numLabel = '${idx + 1}'.padLeft(2, '0');
                return AnimatedScalePress(
                  child: GestureDetector(
                    key: ValueKey('chapter_pill_$idx'),
                    onTap: () => onChapterSelected(c),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 160),
                      curve: Curves.easeOutCubic,
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                      decoration: BoxDecoration(
                        color: isPicked ? AppColors.lavenderTint : AppColors.paperCard,
                        borderRadius: BorderRadius.circular(11),
                        border: Border.all(
                          color: isPicked ? AppColors.borderHighlight : AppColors.rule,
                          width: isPicked ? 1.4 : 1.0,
                        ),
                        boxShadow: isPicked
                            ? [
                                BoxShadow(
                                  color: AppColors.deepLavender.withOpacity(0.08),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: isPicked ? AppColors.primaryAction : AppColors.lavenderTint,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              numLabel,
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: isPicked ? Colors.white : AppColors.primaryText,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              c,
                              style: GoogleFonts.inter(
                                fontSize: 12,
                                fontWeight: isPicked ? FontWeight.w700 : FontWeight.w500,
                                color: isPicked ? AppColors.primaryText : AppColors.textDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ],
    );
  }
}

class _ProgressRingPainter extends CustomPainter {
  final double progress;
  final double strokeWidth;
  final Color progressColor;
  final Color trackColor;

  _ProgressRingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.progressColor,
    required this.trackColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final arcPaint = Paint()
        ..color = progressColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        -math.pi / 2,
        2 * math.pi * progress,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ProgressRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.progressColor != progressColor ||
      oldDelegate.trackColor != trackColor;
}
