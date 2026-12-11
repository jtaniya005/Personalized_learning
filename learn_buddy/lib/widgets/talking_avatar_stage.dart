import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'waveform_visualizer.dart';

enum AvatarVoiceState {
  idle,
  listening,
  thinking,
  speaking,
}

/// Immersive 3D Talking Mentor Avatar Stage for Hands-Free Voice & Oral Viva.
/// Shows animated concentric sound rings, subtle breathing/speaking scale motion,
/// live status pill, and waveform — keeping the screen completely free of chat text
/// until the user toggles "Show Text".
class TalkingAvatarStage extends StatefulWidget {
  final AvatarVoiceState voiceState;
  final String avatarName;
  final String subtitle;
  final String statusText;
  final VoidCallback onAvatarOrMicTap;
  final Widget? bottomControls;

  const TalkingAvatarStage({
    super.key,
    required this.voiceState,
    this.avatarName = 'Learn Buddy Mentor',
    this.subtitle = '',
    required this.statusText,
    required this.onAvatarOrMicTap,
    this.bottomControls,
  });

  @override
  State<TalkingAvatarStage> createState() => _TalkingAvatarStageState();
}

class _TalkingAvatarStageState extends State<TalkingAvatarStage>
    with TickerProviderStateMixin {
  late final AnimationController _pulseCtrl;
  late final AnimationController _talkCtrl;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();

    _talkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _talkCtrl.dispose();
    super.dispose();
  }

  Color _accentForState() {
    switch (widget.voiceState) {
      case AvatarVoiceState.speaking:
        return const Color(0xFF7B6EF6); // vibrant lavender-indigo glow
      case AvatarVoiceState.listening:
        return const Color(0xFF22D3A6); // crisp live listening teal-emerald
      case AvatarVoiceState.thinking:
        return const Color(0xFFF59E0B); // warm amber thinking pulse
      case AvatarVoiceState.idle:
        return const Color(0xFF64748B);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _accentForState();
    final isSpeaking = widget.voiceState == AvatarVoiceState.speaking;
    final isListening = widget.voiceState == AvatarVoiceState.listening;
    final isThinking = widget.voiceState == AvatarVoiceState.thinking;
    final isActive = isSpeaking || isListening || isThinking;

    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          center: Alignment(0, -0.15),
          radius: 1.05,
          colors: [
            Color(0xFF1A2040),
            Color(0xFF10142A),
            Color(0xFF0A0D1E),
          ],
        ),
      ),
      child: Column(
        children: [
          if (widget.subtitle.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.07),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withOpacity(0.12)),
                ),
                child: Text(
                  widget.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.poppins(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withOpacity(0.88),
                  ),
                ),
              ),
            ),

          // Center Talking Avatar + Animated Sound Rings
          Expanded(
            child: Center(
              child: GestureDetector(
                onTap: widget.onAvatarOrMicTap,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 270,
                      height: 270,
                      child: AnimatedBuilder(
                        animation: Listenable.merge([_pulseCtrl, _talkCtrl]),
                        builder: (context, _) {
                          final p1 = _pulseCtrl.value;
                          final p2 = (_pulseCtrl.value + 0.5) % 1.0;
                          final talkScale = isSpeaking
                              ? 1.0 + (sin(_talkCtrl.value * pi) * 0.035)
                              : (isListening
                                  ? 1.0 + (sin(_talkCtrl.value * pi) * 0.018)
                                  : 1.0);

                          return Stack(
                            alignment: Alignment.center,
                            children: [
                              // Outer expanding sound ring 1
                              if (isActive)
                                Container(
                                  width: 196 + (p1 * 72),
                                  height: 196 + (p1 * 72),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: accent.withOpacity((1.0 - p1) * 0.55),
                                      width: 2.5,
                                    ),
                                  ),
                                ),
                              // Outer expanding sound ring 2
                              if (isActive)
                                Container(
                                  width: 196 + (p2 * 72),
                                  height: 196 + (p2 * 72),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: accent.withOpacity((1.0 - p2) * 0.40),
                                      width: 2.0,
                                    ),
                                  ),
                                ),

                              // Glowing halo ring around avatar
                              Transform.scale(
                                scale: talkScale,
                                child: Container(
                                  width: 204,
                                  height: 204,
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isActive
                                          ? accent.withOpacity(0.85)
                                          : Colors.white.withOpacity(0.2),
                                      width: isActive ? 3.2 : 2.0,
                                    ),
                                    boxShadow: [
                                      if (isActive)
                                        BoxShadow(
                                          color: accent.withOpacity(
                                            isSpeaking
                                                ? 0.35 + (_talkCtrl.value * 0.25)
                                                : 0.28,
                                          ),
                                          blurRadius: isSpeaking ? 36 : 24,
                                          spreadRadius: isSpeaking ? 4 : 1,
                                        ),
                                    ],
                                  ),
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      ClipOval(
                                        child: Image.asset(
                                          'assets/images/buddy_avatar.png',
                                          width: 190,
                                          height: 190,
                                          fit: BoxFit.cover,
                                          errorBuilder: (_, __, ___) => Container(
                                            width: 190,
                                            height: 190,
                                            decoration: const BoxDecoration(
                                              shape: BoxShape.circle,
                                              gradient: LinearGradient(
                                                colors: [Color(0xFF4A3D8F), Color(0xFF7B6EF6)],
                                              ),
                                            ),
                                            child: const Icon(
                                              Icons.school_rounded,
                                              color: Colors.white,
                                              size: 76,
                                            ),
                                          ),
                                        ),
                                      ),

                                      // Sleek bottom name pill on avatar rim (matches reference style)
                                      Positioned(
                                        bottom: 10,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 12,
                                            vertical: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF14182E).withOpacity(0.86),
                                            borderRadius: BorderRadius.circular(14),
                                            border: Border.all(
                                              color: Colors.white.withOpacity(0.14),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                width: 7,
                                                height: 7,
                                                decoration: BoxDecoration(
                                                  shape: BoxShape.circle,
                                                  color: accent,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                widget.avatarName,
                                                style: GoogleFonts.poppins(
                                                  fontSize: 11.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: Colors.white,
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
                            ],
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 18),

                    // Live Waveform Bars
                    SizedBox(
                      height: 32,
                      child: isThinking
                          ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: accent,
                                  ),
                                ),
                              ],
                            )
                          : WaveformVisualizer(
                              isPlaying: isSpeaking || isListening,
                              barCount: 16,
                              height: 28,
                              color: accent,
                            ),
                    ),

                    const SizedBox(height: 10),

                    // Clean Single-Line Status Caption (no chat text clutter)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Text(
                        widget.statusText,
                        textAlign: TextAlign.center,
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Colors.white.withOpacity(0.9),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          if (widget.bottomControls != null) widget.bottomControls!,
        ],
      ),
    );
  }
}
