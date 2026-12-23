import 'package:flutter/widgets.dart';

import '../theme/app_tokens.dart';

/// Clean elevated surface card. Uses pure canvas-vs-surface contrast + whisper
/// shadow on Light/Warm themes (no clunky borders everywhere), and crisp
/// structural borders on Dark and High-Contrast themes.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.radius = AppRadius.lg,
    this.color,
    this.borderColor,
    this.borderWidth,
    this.shadows,
    this.noBorder = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final double? borderWidth;
  final List<BoxShadow>? shadows;
  final bool noBorder;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final Color? effectiveBorder = noBorder
        ? null
        : (borderColor ?? (palette.showDefaultCardBorder ? palette.line : null));

    return AnimatedContainer(
      duration: AppDurations.selection,
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: color ?? palette.surface,
        borderRadius: BorderRadius.circular(radius),
        border: effectiveBorder == null
            ? null
            : Border.all(
                color: effectiveBorder,
                width: borderWidth ?? palette.cardBorderWidth,
              ),
        boxShadow: shadows ?? palette.cardShadows,
      ),
      padding: padding,
      child: child,
    );
  }
}
