import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';

/// ─────────────────────────────────────────────────────────────
/// CYBERPUNK / NEON GLASSMORPHISM DECORATIONS & WIDGETS
/// Designed to match the exact aesthetic:
/// - Dark midnight space canvas (#070913) with aurora light blooms
/// - Frosted glass containers with glowing cyan-to-magenta gradient borders
/// - Neon circular and linear progress gauges
/// - Glowing 3D-styled AI Robot mascot
/// ─────────────────────────────────────────────────────────────

class CyberpunkColors {
  CyberpunkColors._();

  static const Color bgDark = Color(0xFF070913);
  static const Color bgCard = Color(0xFF0D1020);
  static const Color neonCyan = Color(0xFF00E5FF);
  static const Color neonTeal = Color(0xFF00F5D4);
  static const Color neonPurple = Color(0xFFB537F2);
  static const Color neonMagenta = Color(0xFFD946EF);
  static const Color neonPink = Color(0xFFFF2A85);
  static const Color neonBlue = Color(0xFF38BDF8);
  static const Color neonGold = Color(0xFFFFD600);
  static const Color neonOrange = Color(0xFFFF6D00);

  static const Color textWhite = Color(0xFFF8FAFC);
  static const Color textMuted = Color(0xFF94A3B8);
  static const Color textSubtle = Color(0xFF64748B);

  static const LinearGradient cyanPurpleGradient = LinearGradient(
    colors: [neonCyan, neonPurple],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient purplePinkGradient = LinearGradient(
    colors: [neonPurple, neonPink],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// 1. Glowing Neon Glassmorphic Card Container
class NeonGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double borderRadius;
  final double borderWidth;
  final List<Color>? borderColors;
  final Color? backgroundColor;
  final double blur;
  final VoidCallback? onTap;

  const NeonGlassCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.borderRadius = 22,
    this.borderWidth = 1.3,
    this.borderColors,
    this.backgroundColor,
    this.blur = 18.0,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = borderColors ??
        [
          CyberpunkColors.neonCyan.withOpacity(0.85),
          CyberpunkColors.neonPurple.withOpacity(0.85),
        ];

    final card = Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        gradient: LinearGradient(
          colors: colors,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: colors.first.withOpacity(0.16),
            blurRadius: 18,
            offset: const Offset(-2, -3),
          ),
          BoxShadow(
            color: colors.last.withOpacity(0.18),
            blurRadius: 20,
            offset: const Offset(3, 4),
          ),
        ],
      ),
      child: Container(
        margin: EdgeInsets.all(borderWidth),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius - borderWidth),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(borderRadius - borderWidth),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            child: Container(
              padding: padding ?? const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: backgroundColor ?? const Color(0xFF0E1224).withOpacity(0.72),
                borderRadius: BorderRadius.circular(borderRadius - borderWidth),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );

    if (onTap != null) {
      return GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: card,
      );
    }
    return card;
  }
}

/// 2. Subtle Frosted Glass Button / Pill (for Header & Quick Actions)
class FrostedGlassButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double size;
  final double? width;
  final double? height;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final Color? borderColor;

  const FrostedGlassButton({
    super.key,
    required this.child,
    this.onTap,
    this.size = 42,
    this.width,
    this.height,
    this.borderRadius = 16,
    this.padding,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final w = width ?? size;
    final h = height ?? size;

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
          child: Container(
            width: w,
            height: h,
            padding: padding,
            decoration: BoxDecoration(
              color: const Color(0xFF1E243D).withOpacity(0.45),
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(
                color: borderColor ?? Colors.white.withOpacity(0.15),
                width: 1,
              ),
            ),
            child: Center(child: child),
          ),
        ),
      ),
    );
  }
}

/// 3. Ambient Aurora Background with Glowing Meshes
class CyberpunkBackground extends StatelessWidget {
  final Widget child;

  const CyberpunkBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        // Solid dark base
        Positioned.fill(
          child: Container(color: CyberpunkColors.bgDark),
        ),

        // Top-right vivid Purple / Magenta Bloom
        Positioned(
          top: -60,
          right: -80,
          child: Container(
            width: 340,
            height: 340,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFFB537F2).withOpacity(0.32),
                  const Color(0xFFD946EF).withOpacity(0.18),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.45, 1.0],
              ),
            ),
          ),
        ),

        // Upper-left vibrant Cyan Bloom
        Positioned(
          top: 120,
          left: -90,
          child: Container(
            width: 320,
            height: 320,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFF00E5FF).withOpacity(0.24),
                  const Color(0xFF00F5D4).withOpacity(0.12),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.5, 1.0],
              ),
            ),
          ),
        ),

        // Bottom-right subtle violet accent
        Positioned(
          bottom: 40,
          right: -50,
          child: Container(
            width: 260,
            height: 260,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  const Color(0xFF8B5CF6).withOpacity(0.22),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.8],
              ),
            ),
          ),
        ),

        // Child content on top
        Positioned.fill(child: child),
      ],
    );
  }
}

/// 4. Neon Circular Progress Gauge (e.g. 60% with Cyan-Purple Gradient Ring)
class NeonCircularProgress extends StatelessWidget {
  final double percent; // 0.0 to 1.0 (e.g. 0.6)
  final double size;
  final double strokeWidth;
  final String? centerText;

  const NeonCircularProgress({
    super.key,
    required this.percent,
    this.size = 72,
    this.strokeWidth = 7.5,
    this.centerText,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          CustomPaint(
            size: Size(size, size),
            painter: _NeonCirclePainter(
              percent: percent,
              strokeWidth: strokeWidth,
            ),
          ),
          Text(
            centerText ?? '${(percent * 100).round()}%',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: -0.4,
            ),
          ),
        ],
      ),
    );
  }
}

class _NeonCirclePainter extends CustomPainter {
  final double percent;
  final double strokeWidth;

  _NeonCirclePainter({required this.percent, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - strokeWidth) / 2;

    // Track circle (background)
    final trackPaint = Paint()
      ..color = const Color(0xFF1E243D).withOpacity(0.65)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, trackPaint);

    // Glowing Neon Gradient Arc
    final rect = Rect.fromCircle(center: center, radius: radius);
    final gradient = const SweepGradient(
      colors: [
        Color(0xFF00E5FF),
        Color(0xFF38BDF8),
        Color(0xFFB537F2),
        Color(0xFFD946EF),
      ],
      stops: [0.0, 0.35, 0.75, 1.0],
      transform: GradientRotation(-math.pi / 2),
    );

    final sweepAngle = 2 * math.pi * percent;

    // Glow blur layer
    final glowPaint = Paint()
      ..shader = gradient.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth + 3
      ..strokeCap = StrokeCap.round
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.0);
    canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, glowPaint);

    // Sharp foreground arc layer
    final progressPaint = Paint()
      ..shader = gradient.createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, -math.pi / 2, sweepAngle, false, progressPaint);
  }

  @override
  bool shouldRepaint(covariant _NeonCirclePainter oldDelegate) =>
      oldDelegate.percent != percent || oldDelegate.strokeWidth != strokeWidth;
}

/// 5. Neon Gradient Capsule Linear Progress Bar
class NeonLinearProgressBar extends StatelessWidget {
  final double percent; // 0.0 to 1.0
  final double height;
  final List<Color>? colors;

  const NeonLinearProgressBar({
    super.key,
    required this.percent,
    this.height = 8.0,
    this.colors,
  });

  @override
  Widget build(BuildContext context) {
    final gradientColors = colors ??
        const [
          Color(0xFF00E5FF),
          Color(0xFF818CF8),
          Color(0xFFB537F2),
        ];

    return Container(
      height: height,
      width: double.infinity,
      decoration: BoxDecoration(
        color: const Color(0xFF1E243D).withOpacity(0.7),
        borderRadius: BorderRadius.circular(height / 2),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final progressWidth = constraints.maxWidth * percent.clamp(0.0, 1.0);
          return Align(
            alignment: Alignment.centerLeft,
            child: Container(
              width: progressWidth,
              height: height,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(height / 2),
                gradient: LinearGradient(
                  colors: gradientColors,
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: gradientColors.first.withOpacity(0.35),
                    blurRadius: 6,
                    offset: const Offset(0, 1),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 6. Glowing 3D AI Robot Mascot Avatar
class GlowingRobotMascot extends StatelessWidget {
  final double size;

  const GlowingRobotMascot({super.key, this.size = 56});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        size: Size(size, size),
        painter: _RobotMascotPainter(),
      ),
    );
  }
}

class _RobotMascotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);

    // 1. Ambient Glow Aura
    final auraPaint = Paint()
      ..color = const Color(0xFF00E5FF).withOpacity(0.28)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
    canvas.drawCircle(center, w * 0.42, auraPaint);

    final auraPurple = Paint()
      ..color = const Color(0xFFB537F2).withOpacity(0.25)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
    canvas.drawCircle(Offset(w * 0.65, h * 0.6), w * 0.32, auraPurple);

    // 2. Head Shape (Rounded metallic / cyan-white head)
    final headRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center, width: w * 0.82, height: h * 0.72),
      Radius.circular(w * 0.28),
    );

    final headGradient = const LinearGradient(
      colors: [
        Color(0xFFE0F2FE),
        Color(0xFFBAE6FD),
        Color(0xFF818CF8),
        Color(0xFF6366F1),
      ],
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
    );

    final headPaint = Paint()
      ..shader = headGradient.createShader(headRect.outerRect)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(headRect, headPaint);

    // 3. Side Ear Caps
    final earPaint = Paint()
      ..color = const Color(0xFF00E5FF)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.08, h * 0.5), width: w * 0.08, height: h * 0.22),
        Radius.circular(w * 0.04),
      ),
      earPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.92, h * 0.5), width: w * 0.08, height: h * 0.22),
        Radius.circular(w * 0.04),
      ),
      earPaint,
    );

    // 4. Dark Visor Screen
    final visorRect = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w * 0.5, h * 0.51), width: w * 0.66, height: h * 0.48),
      Radius.circular(w * 0.18),
    );

    final visorPaint = Paint()
      ..color = const Color(0xFF080C1B)
      ..style = PaintingStyle.fill;
    canvas.drawRRect(visorRect, visorPaint);

    // 5. Glowing Cyan Eyes
    final eyePaint = Paint()
      ..color = const Color(0xFF00F5D4)
      ..style = PaintingStyle.fill;

    // Left eye (friendly happy arc / pill)
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.40, h * 0.48), width: w * 0.12, height: h * 0.14),
        Radius.circular(w * 0.06),
      ),
      eyePaint,
    );

    // Right eye
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(w * 0.60, h * 0.48), width: w * 0.12, height: h * 0.14),
        Radius.circular(w * 0.06),
      ),
      eyePaint,
    );

    // 6. Cute smile
    final smilePaint = Paint()
      ..color = const Color(0xFF00E5FF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;

    final smilePath = Path();
    smilePath.moveTo(w * 0.45, h * 0.59);
    smilePath.quadraticBezierTo(w * 0.5, h * 0.65, w * 0.55, h * 0.59);
    canvas.drawPath(smilePath, smilePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
