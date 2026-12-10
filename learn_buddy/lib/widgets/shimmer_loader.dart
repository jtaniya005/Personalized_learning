import 'package:flutter/material.dart';
import '../theme/app_theme.dart';

class ShimmerLoader extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const ShimmerLoader({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 8.0,
  });

  @override
  State<ShimmerLoader> createState() => _ShimmerLoaderState();
}

class _ShimmerLoaderState extends State<ShimmerLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final baseColor = AppColors.lavenderSurface;
    final highlightColor = AppColors.paperCard;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              colors: [
                baseColor,
                highlightColor,
                baseColor,
              ],
              stops: const [0.1, 0.5, 0.9],
              begin: const Alignment(-1.0, -0.3),
              end: const Alignment(1.0, 0.3),
              transform: _SlidingGradientTransform(
                slidePercent: _controller.value,
              ),
            ).createShader(bounds);
          },
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: baseColor,
              borderRadius: BorderRadius.circular(widget.borderRadius),
            ),
          ),
        );
      },
    );
  }
}

/// Reusable skeleton card matching Lavender Cream card proportions.
/// Adapts spacing cleanly to any height so it never overflows even in compact lists.
class ShimmerCardSkeleton extends StatelessWidget {
  final double height;
  final double borderRadius;

  const ShimmerCardSkeleton({
    super.key,
    this.height = 112,
    this.borderRadius = 20,
  });

  @override
  Widget build(BuildContext context) {
    final isCompact = height < 92;
    final pad = isCompact ? 12.0 : 16.0;
    final iconBox = isCompact ? 38.0 : 46.0;

    return Container(
      height: height,
      padding: EdgeInsets.all(pad),
      decoration: BoxDecoration(
        color: AppColors.paperCard,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Row(
        children: [
          ShimmerLoader(width: iconBox, height: iconBox, borderRadius: 12),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                ShimmerLoader(width: 110, height: isCompact ? 10 : 12, borderRadius: 6),
                SizedBox(height: isCompact ? 6 : 8),
                ShimmerLoader(width: double.infinity, height: isCompact ? 12 : 15, borderRadius: 6),
                if (!isCompact) ...[
                  const SizedBox(height: 8),
                  const ShimmerLoader(width: 160, height: 10, borderRadius: 6),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Vertical stack of shimmer skeletons for list/analytics loading states.
class ShimmerListSkeleton extends StatelessWidget {
  final int itemCount;
  final double itemHeight;
  final bool includeHero;

  const ShimmerListSkeleton({
    super.key,
    this.itemCount = 3,
    this.itemHeight = 104,
    this.includeHero = true,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (includeHero) ...[
          const ShimmerLoader(
            width: double.infinity,
            height: 156,
            borderRadius: 22,
          ),
          const SizedBox(height: 14),
        ],
        for (int i = 0; i < itemCount; i++) ...[
          ShimmerCardSkeleton(height: itemHeight),
          if (i < itemCount - 1) const SizedBox(height: 12),
        ],
      ],
    );
  }
}

class _SlidingGradientTransform extends GradientTransform {
  final double slidePercent;

  const _SlidingGradientTransform({required this.slidePercent});

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) {
    return Matrix4.translationValues(
      bounds.width * (slidePercent * 2 - 1),
      0.0,
      0.0,
    );
  }
}
