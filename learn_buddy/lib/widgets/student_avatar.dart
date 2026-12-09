import 'package:flutter/material.dart';
import '../models/mock_data.dart';
import '../theme/app_theme.dart';
import 'three_d_icons.dart';

/// Circular 3D Pixar-style student character avatar with soft Lavender Cream
/// framing and automatic fallback to [ThreeDIconBadge] if an asset is absent.
class StudentAvatar extends StatelessWidget {
  final int avatarIndex;
  final double size;
  final bool showBorder;
  final Color? borderColor;

  const StudentAvatar({
    super.key,
    required this.avatarIndex,
    this.size = 46,
    this.showBorder = true,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final safeIndex = avatarIndex < 0 ? 0 : avatarIndex % avatarOptions.length;
    final avatar = avatarOptions[safeIndex];

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: avatar.gradient,
        ),
        border: showBorder
            ? Border.all(
                color: borderColor ?? AppColors.borderHighlight,
                width: (size * 0.045).clamp(1.5, 2.8),
              )
            : null,
        boxShadow: [
          BoxShadow(
            color: AppColors.deepLavender.withOpacity(0.18),
            blurRadius: size * 0.24,
            offset: Offset(0, size * 0.08),
          ),
        ],
      ),
      child: ClipOval(
        child: Image.asset(
          avatar.imagePath,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => ThreeDIconBadge(
            icon: avatar.icon,
            baseColor: avatar.gradient.first,
            secondaryColor: avatar.gradient.last,
            size: size,
            iconSize: size * 0.46,
            isCircle: true,
          ),
        ),
      ),
    );
  }
}
