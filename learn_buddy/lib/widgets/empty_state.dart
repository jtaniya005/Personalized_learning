import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import 'lavender_widgets.dart';
import 'three_d_icons.dart';

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final String? buttonText;
  final VoidCallback? onAction;
  final Color? accentColor;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.buttonText,
    this.onAction,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final badgeColor = accentColor ?? AppColors.primaryAction;

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: LavenderCard(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: AppColors.lavenderTint,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.borderHighlight.withOpacity(0.65),
                  ),
                ),
                child: Center(
                  child: ThreeDIconBadge(
                    icon: icon,
                    baseColor: badgeColor,
                    size: 46,
                    iconSize: 23,
                    isCircle: true,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: GoogleFonts.inter(
                  fontSize: 13,
                  color: AppColors.textMuted,
                  height: 1.45,
                ),
              ),
              if (buttonText != null && onAction != null) ...[
                const SizedBox(height: 20),
                LavenderButton(
                  label: buttonText!,
                  onTap: onAction!,
                  height: 46,
                  showArrow: true,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
