import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../theme/app_theme.dart';
import 'lavender_widgets.dart';

enum VoiceOrbState {
  idle,
  connecting,
  listening,
  processing,
  speaking,
  error,
}

class VoiceOrb extends StatefulWidget {
  final VoiceOrbState state;
  final double audioLevel; // 0.0 to 1.0
  final int? countdown;
  final VoidCallback? onTap;
  final double size;

  const VoiceOrb({
    super.key,
    required this.state,
    this.audioLevel = 0.0,
    this.countdown,
    this.onTap,
    this.size = 180,
  });

  @override
  State<VoiceOrb> createState() => _VoiceOrbState();
}

class _VoiceOrbState extends State<VoiceOrb> with TickerProviderStateMixin {
  late AnimationController _rippleController;
  late AnimationController _spinController;
  late AnimationController _breatheController;

  @override
  void initState() {
    super.initState();
    _rippleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();

    _spinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat();

    _breatheController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _rippleController.dispose();
    _spinController.dispose();
    _breatheController.dispose();
    super.dispose();
  }

  Color _getGlowColor() {
    switch (widget.state) {
      case VoiceOrbState.listening:
        return AppColors.lightGreen;
      case VoiceOrbState.processing:
        return AppColors.creamPeach;
      case VoiceOrbState.speaking:
        return AppColors.lavender;
      case VoiceOrbState.connecting:
        return AppColors.lavenderLight;
      case VoiceOrbState.error:
        return AppColors.marigoldDeep;
      case VoiceOrbState.idle:
      default:
        return AppColors.deepLavender;
    }
  }

  List<Color> _getRingGradient() {
    switch (widget.state) {
      case VoiceOrbState.listening:
        return [AppColors.lightGreen, AppColors.lavender];
      case VoiceOrbState.processing:
        return [AppColors.creamPeach, AppColors.softCoral];
      case VoiceOrbState.speaking:
        return [AppColors.deepLavender, AppColors.lavender];
      case VoiceOrbState.connecting:
        return [AppColors.lavenderLight, AppColors.deepLavender];
      case VoiceOrbState.error:
        return [AppColors.marigoldDeep, AppColors.softCoral];
      case VoiceOrbState.idle:
      default:
        return [AppColors.deepLavender, AppColors.lavender];
    }
  }

  String _getStatusText() {
    switch (widget.state) {
      case VoiceOrbState.listening:
        return 'Listening...';
      case VoiceOrbState.processing:
        return 'Thinking...';
      case VoiceOrbState.speaking:
        return 'Speaking...';
      case VoiceOrbState.connecting:
        return 'Connecting...';
      case VoiceOrbState.error:
        return 'Offline';
      case VoiceOrbState.idle:
      default:
        return 'Midnight Skipper';
    }
  }

  @override
  Widget build(BuildContext context) {
    final glow = _getGlowColor();
    final ringGrad = _getRingGradient();
    final pulseScale = 1.0 + (widget.audioLevel.clamp(0.0, 1.0) * 0.45);
    final isPulsing = widget.state == VoiceOrbState.listening || widget.state == VoiceOrbState.speaking;

    return Center(
      child: GestureDetector(
        onTap: widget.onTap,
        child: SizedBox(
          width: widget.size * 1.35,
          height: widget.size * 1.35,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // ── 1. Outer Animated Ripple Rings when Listening or Speaking ──
              if (isPulsing)
                AnimatedBuilder(
                  animation: _rippleController,
                  builder: (_, __) {
                    final wave1 = _rippleController.value;
                    final wave2 = (_rippleController.value + 0.4) % 1.0;
                    return Stack(
                      alignment: Alignment.center,
                      children: [
                        Container(
                          width: widget.size * (1.0 + wave1 * 0.35),
                          height: widget.size * (1.0 + wave1 * 0.35),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: glow.withOpacity((1.0 - wave1) * 0.45),
                              width: 1.8,
                            ),
                          ),
                        ),
                        Container(
                          width: widget.size * (1.0 + wave2 * 0.3),
                          height: widget.size * (1.0 + wave2 * 0.3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: ringGrad.last.withOpacity((1.0 - wave2) * 0.35),
                              width: 1.4,
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),

              // ── 2. Rotating Gradient Ring when Processing / Connecting ──
              if (widget.state == VoiceOrbState.processing || widget.state == VoiceOrbState.connecting)
                AnimatedBuilder(
                  animation: _spinController,
                  builder: (_, __) => Transform.rotate(
                    angle: _spinController.value * 2 * math.pi,
                    child: Container(
                      width: widget.size + 16,
                      height: widget.size + 16,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SweepGradient(
                          colors: [
                            Colors.transparent,
                            ringGrad.first.withOpacity(0.85),
                            ringGrad.last,
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),

              // ── 3. Soft Radial Glow Aura ──
              AnimatedBuilder(
                animation: _breatheController,
                builder: (_, __) {
                  final breathe = _breatheController.value * 12.0;
                  return Container(
                    width: widget.size + breathe,
                    height: widget.size + breathe,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: glow.withOpacity(isPulsing ? 0.55 : 0.35),
                          blurRadius: isPulsing ? 36 : 24,
                          spreadRadius: isPulsing ? 4 : 1,
                        ),
                      ],
                    ),
                  );
                },
              ),

              // ── 4. Core Avatar Container ──
              Transform.scale(
                scale: isPulsing ? pulseScale : 1.0,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: ringGrad,
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: glow.withOpacity(0.5),
                        blurRadius: 18,
                        spreadRadius: 2,
                      ),
                    ],
                  ),
                  child: ClipOval(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Avatar Photo
                        Image.asset(
                          'assets/images/avatar.jpg',
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => Container(
                            color: AppColors.lavenderTint,
                            child: const Center(
                              child: RobotMascotWidget(size: 86),
                            ),
                          ),
                        ),

                        // Speaking Lavender Aura Overlay
                        if (widget.state == VoiceOrbState.speaking)
                          Container(
                            color: AppColors.lavender.withOpacity(0.22 + widget.audioLevel * 0.3),
                          ),

                        // Connecting / Countdown Spinner Overlay
                        if (widget.state == VoiceOrbState.connecting)
                          Container(
                            color: AppColors.deepLavender.withOpacity(0.72),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 38,
                                  height: 38,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    valueColor: AlwaysStoppedAnimation<Color>(ringGrad.first),
                                  ),
                                ),
                                if (widget.countdown != null) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    '${widget.countdown}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),

              // ── 5. Bottom Status Badge ──
              Positioned(
                bottom: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AppColors.deepLavender,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withOpacity(0.25)),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.deepLavender.withOpacity(0.28),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: glow,
                          boxShadow: [
                            BoxShadow(color: glow.withOpacity(0.8), blurRadius: 6),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        _getStatusText(),
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
