import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../widgets/lavender_widgets.dart';
import '../widgets/confetti_overlay.dart';

class GameResultsOverlay extends StatelessWidget {
  final int score;
  final String title;
  final String message;
  final VoidCallback onPlayAgain;
  final VoidCallback onBackToGames;

  const GameResultsOverlay({
    super.key,
    required this.score,
    required this.title,
    required this.message,
    required this.onPlayAgain,
    required this.onBackToGames,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.paper.withOpacity(0.92),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.85, end: 1.0),
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutBack,
        builder: (context, scale, child) {
          return Transform.scale(
            scale: scale,
            child: Opacity(
              opacity: ((scale - 0.85) / 0.15).clamp(0.0, 1.0),
              child: child,
            ),
          );
        },
        child: Stack(
          alignment: Alignment.center,
          children: [
            LavenderCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: GoogleFonts.poppins(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryAction,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    message,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 28),
                  LavenderButton(
                    label: 'Play Again',
                    showArrow: false,
                    height: 50,
                    onTap: onPlayAgain,
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton(
                      onPressed: onBackToGames,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: AppColors.paper,
                        foregroundColor: AppColors.textDark,
                        side: BorderSide(color: AppColors.borderHighlight),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        'Back to games',
                        style: GoogleFonts.poppins(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ConfettiOverlay(
              isPlaying: score > 0 ||
                  title.contains('won') ||
                  title.contains('Incredible'),
            ),
          ],
        ),
      ),
    );
  }
}
