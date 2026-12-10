import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../state/app_settings.dart';
import 'animated_scale_press.dart';

/// Tactile 3D-rendered glossy/clay icon badge with bevelled extrusion,
/// multi-stop directional lighting, specular top-left sheen, and layered
/// foreground depth — replacing flat icons and Unicode emojis across the UI.
class ThreeDIconBadge extends StatelessWidget {
  final IconData icon;
  final Color baseColor;
  final Color? secondaryColor;
  final double size;
  final double? iconSize;
  final bool isCircle;
  final Color iconColor;

  const ThreeDIconBadge({
    super.key,
    required this.icon,
    required this.baseColor,
    this.secondaryColor,
    this.size = 44,
    this.iconSize,
    this.isCircle = false,
    this.iconColor = Colors.white,
  });

  factory ThreeDIconBadge.sparkle({double size = 34}) => ThreeDIconBadge(
        icon: Icons.auto_awesome_rounded,
        baseColor: const Color(0xFF8B5CF6),
        secondaryColor: const Color(0xFFF59E0B),
        size: size,
      );

  factory ThreeDIconBadge.camera({double size = 28}) => ThreeDIconBadge(
        icon: Icons.camera_alt_rounded,
        baseColor: const Color(0xFF6366F1),
        secondaryColor: const Color(0xFF38BDF8),
        size: size,
      );

  factory ThreeDIconBadge.trophy({double size = 56}) => ThreeDIconBadge(
        icon: Icons.emoji_events_rounded,
        baseColor: const Color(0xFFF59E0B),
        secondaryColor: const Color(0xFFFB7185),
        size: size,
        isCircle: true,
      );

  factory ThreeDIconBadge.handshake({double size = 56}) => ThreeDIconBadge(
        icon: Icons.handshake_rounded,
        baseColor: const Color(0xFF6366F1),
        secondaryColor: const Color(0xFF22D3EE),
        size: size,
        isCircle: true,
      );

  factory ThreeDIconBadge.bolt({double size = 46}) => ThreeDIconBadge(
        icon: Icons.bolt_rounded,
        baseColor: const Color(0xFFF59E0B),
        secondaryColor: const Color(0xFFEF4444),
        size: size,
      );

  factory ThreeDIconBadge.brain({double size = 56}) => ThreeDIconBadge(
        icon: Icons.psychology_rounded,
        baseColor: const Color(0xFF8B5CF6),
        secondaryColor: const Color(0xFFEC4899),
        size: size,
        isCircle: true,
      );

  factory ThreeDIconBadge.timer({double size = 56}) => ThreeDIconBadge(
        icon: Icons.timer_rounded,
        baseColor: const Color(0xFF0EA5E9),
        secondaryColor: const Color(0xFF6366F1),
        size: size,
        isCircle: true,
      );

  factory ThreeDIconBadge.gamepad({double size = 44}) => ThreeDIconBadge(
        icon: Icons.sports_esports_rounded,
        baseColor: const Color(0xFF7C3AED),
        secondaryColor: const Color(0xFFEC4899),
        size: size,
      );

  factory ThreeDIconBadge.compass({double size = 46}) => ThreeDIconBadge(
        icon: Icons.explore_rounded,
        baseColor: const Color(0xFF10B981),
        secondaryColor: const Color(0xFF059669),
        size: size,
      );

  factory ThreeDIconBadge.mic({double size = 48}) => ThreeDIconBadge(
        icon: Icons.mic_rounded,
        baseColor: const Color(0xFF7B6EF6),
        secondaryColor: const Color(0xFF4F46E5),
        size: size,
      );

  factory ThreeDIconBadge.chat({double size = 48}) => ThreeDIconBadge(
        icon: Icons.forum_rounded,
        baseColor: const Color(0xFF6366F1),
        secondaryColor: const Color(0xFF8B5CF6),
        size: size,
      );

  @override
  Widget build(BuildContext context) {
    final lightTop = Color.lerp(baseColor, Colors.white, 0.36)!;
    final darkBottom =
        Color.lerp(secondaryColor ?? baseColor, Colors.black, 0.28)!;
    final lipColor = Color.lerp(darkBottom, Colors.black, 0.22)!;
    final radius = BorderRadius.circular(isCircle ? size / 2 : size * 0.30);
    final effectiveIconSize = iconSize ?? size * 0.52;
    final depthOffset = (size * 0.08).clamp(2.0, 4.5);

    return SizedBox(
      width: size,
      height: size + depthOffset,
      child: Stack(
        alignment: Alignment.topCenter,
        children: [
          // 3D bottom extrusion lip + ambient colored shadow
          Positioned(
            top: depthOffset,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: lipColor,
                borderRadius: radius,
                boxShadow: [
                  BoxShadow(
                    color: baseColor.withOpacity(0.38),
                    blurRadius: size * 0.30,
                    spreadRadius: -1,
                    offset: Offset(0, size * 0.14),
                  ),
                ],
              ),
            ),
          ),

          // Main 3D lit body
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              borderRadius: radius,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  lightTop,
                  baseColor,
                  darkBottom,
                ],
                stops: const [0.0, 0.52, 1.0],
              ),
              border: Border.all(
                color: Colors.white.withOpacity(0.32),
                width: 1.0,
              ),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Top-left glossy specular arc
                Positioned(
                  top: size * 0.08,
                  left: size * 0.12,
                  right: size * 0.12,
                  child: Container(
                    height: size * 0.34,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(size * 0.26),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withOpacity(0.45),
                          Colors.white.withOpacity(0.0),
                        ],
                      ),
                    ),
                  ),
                ),

                // Subtle 3D shadow behind foreground icon
                Transform.translate(
                  offset: Offset(0, (size * 0.04).clamp(1.0, 2.5)),
                  child: Icon(
                    icon,
                    size: effectiveIconSize,
                    color: Colors.black.withOpacity(0.24),
                  ),
                ),

                // Crisp foreground icon
                Icon(
                  icon,
                  size: effectiveIconSize,
                  color: iconColor,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Interactive floating 3D AI Mentor Robot FAB with gentle levitation,
/// periodic eye-blink, glowing cyan LED eyes, and volumetric shading.
class AnimatedRobot3DFab extends StatefulWidget {
  final VoidCallback onTap;
  final double size;

  const AnimatedRobot3DFab({
    super.key,
    required this.onTap,
    this.size = 72,
  });

  @override
  State<AnimatedRobot3DFab> createState() => _AnimatedRobot3DFabState();
}

class _AnimatedRobot3DFabState extends State<AnimatedRobot3DFab>
    with TickerProviderStateMixin {
  late final AnimationController _floatCtrl;
  late final AnimationController _blinkCtrl;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat(reverse: true);

    _blinkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    )..repeat();
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _blinkCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'AI Mentor',
      child: AnimatedScalePress(
        child: GestureDetector(
          onTap: widget.onTap,
          child: AnimatedBuilder(
            animation: Listenable.merge([_floatCtrl, _blinkCtrl]),
            builder: (context, _) {
              final bob = math.sin(_floatCtrl.value * math.pi) * 4.5;
              // Quick natural blink near the end of the 3.6s cycle
              final bt = _blinkCtrl.value;
              double eyeOpen = 1.0;
              if (bt > 0.92 && bt < 0.96) {
                eyeOpen = 1.0 - ((bt - 0.92) / 0.04);
              } else if (bt >= 0.96) {
                eyeOpen = ((bt - 0.96) / 0.04);
              }
              final glowPulse = 0.25 + (_floatCtrl.value * 0.16);

              return SizedBox(
                width: widget.size + 10,
                height: widget.size + 14,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Soft elevation shadow on ground (clean on both dark & light cards)
                    Positioned(
                      bottom: 2,
                      child: Container(
                        width: widget.size * (0.62 - (_floatCtrl.value * 0.08)),
                        height: 10,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(glowPulse * 0.75),
                              blurRadius: 14,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Floating 3D Robot
                    Transform.translate(
                      offset: Offset(0, -bob),
                      child: Robot3DMascot(
                        size: widget.size,
                        eyeOpenFactor: eyeOpen.clamp(0.1, 1.0),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Volumetric 3D Robot Mascot painted with multi-stop radial gradients,
/// metallic bevels, glossy visor reflection, and glowing cyan LED eyes.
/// Automatically adapts its shell color:
/// - Light mode: sleek dark midnight-indigo metallic body (high contrast on cream/white)
/// - Dark mode: crisp pearl silver-white metallic body (high contrast on dark surfaces)
class Robot3DMascot extends StatelessWidget {
  final double size;
  final double eyeOpenFactor;

  const Robot3DMascot({
    super.key,
    this.size = 64,
    this.eyeOpenFactor = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = isDarkNotifier.value ||
        Theme.of(context).brightness == Brightness.dark;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _Robot3DPainter(
          eyeOpenFactor: eyeOpenFactor,
          isDark: isDark,
        ),
      ),
    );
  }
}

class _Robot3DPainter extends CustomPainter {
  final double eyeOpenFactor;
  final bool isDark;

  _Robot3DPainter({
    required this.eyeOpenFactor,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Theme-aware 3D metallic palette:
    // Dark mode -> Pearl White robot | Light mode -> Deep Obsidian/Indigo Dark robot
    final shellHighlight = isDark ? const Color(0xFFFFFFFF) : const Color(0xFF4C447A);
    final shellMid = isDark ? const Color(0xFFF1F5F9) : const Color(0xFF28224B);
    final shellDeep = isDark ? const Color(0xFFCBD5E1) : const Color(0xFF141129);
    final shellShadow = isDark ? const Color(0xFF94A3B8) : const Color(0xFF0B0918);
    final shellBorder = isDark
        ? const Color(0xFF94A3B8).withOpacity(0.55)
        : const Color(0xFF8B7EE8).withOpacity(0.55);
    final visorBezel = isDark
        ? const Color(0xFFE2E8F0).withOpacity(0.75)
        : const Color(0xFF67E8F9).withOpacity(0.45);
    final auraColor = isDark
        ? Colors.white.withOpacity(0.28)
        : const Color(0xFF5844A8).withOpacity(0.22);

    // 1. Soft dark elevation shadow + subtle outer halo
    canvas.drawCircle(
      Offset(w * 0.5, h * 0.54),
      w * 0.44,
      Paint()
        ..color = Colors.black.withOpacity(isDark ? 0.30 : 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    final auraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          auraColor,
          auraColor.withOpacity(0.0),
        ],
      ).createShader(Rect.fromCircle(
        center: Offset(w * 0.5, h * 0.50),
        radius: w * 0.52,
      ));
    canvas.drawCircle(Offset(w * 0.5, h * 0.50), w * 0.52, auraPaint);

    // 2. Antenna stem + 3D metallic orb
    final stemPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [shellHighlight, shellMid, shellDeep],
      ).createShader(Rect.fromLTWH(w * 0.47, h * 0.13, w * 0.06, h * 0.14))
      ..strokeWidth = (w * 0.048).clamp(2.0, 4.0)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(w * 0.5, h * 0.25),
      Offset(w * 0.5, h * 0.13),
      stemPaint,
    );

    final antennaCenter = Offset(w * 0.5, h * 0.105);
    final antennaRadius = w * 0.065;
    final antennaPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.35),
        colors: isDark
            ? [const Color(0xFFFFFFFF), const Color(0xFFE2E8F0), const Color(0xFF94A3B8)]
            : [const Color(0xFF67E8F9), const Color(0xFF4C447A), const Color(0xFF141129)],
      ).createShader(
        Rect.fromCircle(center: antennaCenter, radius: antennaRadius),
      );
    canvas.drawCircle(antennaCenter, antennaRadius, antennaPaint);
    canvas.drawCircle(
      antennaCenter,
      antennaRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = Colors.white.withOpacity(isDark ? 0.85 : 0.45),
    );

    // 3. Compact 3D Torso / Collar
    final torsoRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.80),
        width: w * 0.44,
        height: h * 0.22,
      ),
      Radius.circular(w * 0.11),
    );
    canvas.drawRRect(
      torsoRect.shift(Offset(0, h * 0.02)),
      Paint()
        ..color = Colors.black.withOpacity(0.26)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
    );
    final torsoPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [shellHighlight, shellMid, shellDeep],
      ).createShader(torsoRect.outerRect);
    canvas.drawRRect(torsoRect, torsoPaint);
    canvas.drawRRect(
      torsoRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = shellBorder,
    );

    // Chest subtle LED core dot
    final coreCenter = Offset(w * 0.5, h * 0.81);
    canvas.drawCircle(
      coreCenter,
      w * 0.044,
      Paint()..color = const Color(0xFF22D3EE),
    );
    canvas.drawCircle(
      coreCenter,
      w * 0.023,
      Paint()..color = Colors.white.withOpacity(0.95),
    );

    // 4. 3D Floating Hands / Side Pods
    for (final isLeft in [true, false]) {
      final hx = isLeft ? w * 0.22 : w * 0.78;
      final handRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(hx, h * 0.79),
          width: w * 0.11,
          height: h * 0.14,
        ),
        Radius.circular(w * 0.06),
      );
      final handPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [shellHighlight, shellMid, shellDeep],
        ).createShader(handRect.outerRect);
      canvas.drawRRect(handRect, handPaint);
      canvas.drawRRect(
        handRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = shellBorder,
      );
    }

    // 5. 3D Metallic Ear-pods / Headphones
    for (final isLeft in [true, false]) {
      final ex = isLeft ? w * 0.15 : w * 0.85;
      final earRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(ex, h * 0.47),
          width: w * 0.13,
          height: h * 0.23,
        ),
        Radius.circular(w * 0.065),
      );
      final earPaint = Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [shellHighlight, shellMid, shellShadow],
        ).createShader(earRect.outerRect);
      canvas.drawRRect(earRect, earPaint);
      canvas.drawRRect(
        earRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.9
          ..color = shellBorder,
      );
    }

    // 6. 3D Robot Head (volumetric capsule)
    final headRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.47),
        width: w * 0.66,
        height: h * 0.48,
      ),
      Radius.circular(w * 0.21),
    );

    // Drop shadow under head onto collar
    canvas.drawRRect(
      headRect.shift(Offset(0, h * 0.03)),
      Paint()
        ..color = Colors.black.withOpacity(0.26)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4.5),
    );

    final headPaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.35, -0.45),
        radius: 1.05,
        colors: [
          shellHighlight,
          shellMid,
          shellDeep,
          shellShadow,
        ],
        stops: const [0.0, 0.40, 0.78, 1.0],
      ).createShader(headRect.outerRect);
    canvas.drawRRect(headRect, headPaint);

    // Crisp metallic rim border on head
    canvas.drawRRect(
      headRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = shellBorder,
    );

    // Top specular gloss highlight on head
    final headSheen = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w * 0.46, h * 0.285),
        width: w * 0.34,
        height: h * 0.07,
      ),
      Radius.circular(w * 0.04),
    );
    canvas.drawRRect(
      headSheen,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Colors.white.withOpacity(isDark ? 0.85 : 0.35),
            Colors.white.withOpacity(0.0),
          ],
        ).createShader(headSheen.outerRect),
    );

    // 7. 3D Dark Obsidian Visor Screen with metallic bezel
    final visorRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(w * 0.5, h * 0.485),
        width: w * 0.50,
        height: h * 0.29,
      ),
      Radius.circular(w * 0.13),
    );
    final visorPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFF1E293B), Color(0xFF0F172A), Color(0xFF020617)],
      ).createShader(visorRect.outerRect);
    canvas.drawRRect(visorRect, visorPaint);

    // Inner visor bezel rim
    canvas.drawRRect(
      visorRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = visorBezel,
    );

    // 8. Glowing 3D LED Eyes + Blink Support
    final eyeHeight = (h * 0.085 * eyeOpenFactor).clamp(2.0, h * 0.09);
    final eyeWidth = w * 0.082;
    for (final ex in [w * 0.40, w * 0.60]) {
      final eyeCenter = Offset(ex, h * 0.465);
      // Outer cyan bloom
      canvas.drawCircle(
        eyeCenter,
        w * 0.075,
        Paint()
          ..color = const Color(0xFF22D3EE).withOpacity(0.36)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
      final eyeRRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: eyeCenter,
          width: eyeWidth,
          height: eyeHeight,
        ),
        Radius.circular(eyeWidth * 0.5),
      );
      canvas.drawRRect(
        eyeRRect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFA5F3FC), Color(0xFF22D3EE)],
          ).createShader(eyeRRect.outerRect),
      );
      // Crisp white specular dot in open eye
      if (eyeOpenFactor > 0.45) {
        canvas.drawCircle(
          Offset(ex - eyeWidth * 0.18, h * 0.452),
          w * 0.015,
          Paint()..color = Colors.white.withOpacity(0.95),
        );
      }
    }

    // 9. Friendly LED smile arc
    final smilePath = Path()
      ..moveTo(w * 0.455, h * 0.548)
      ..quadraticBezierTo(w * 0.50, h * 0.578, w * 0.545, h * 0.548);
    canvas.drawPath(
      smilePath,
      Paint()
        ..color = const Color(0xFF67E8F9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = (w * 0.025).clamp(1.4, 2.5)
        ..strokeCap = StrokeCap.round,
    );

    // 10. Diagonal glass sheen across visor
    final glassSheen = Path()
      ..moveTo(w * 0.29, h * 0.37)
      ..lineTo(w * 0.45, h * 0.37)
      ..lineTo(w * 0.35, h * 0.58)
      ..lineTo(w * 0.27, h * 0.58)
      ..close();
    canvas.drawPath(
      glassSheen,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withOpacity(0.18),
            Colors.white.withOpacity(0.0),
          ],
        ).createShader(visorRect.outerRect),
    );
  }

  @override
  bool shouldRepaint(covariant _Robot3DPainter oldDelegate) =>
      oldDelegate.eyeOpenFactor != eyeOpenFactor || oldDelegate.isDark != isDark;
}
