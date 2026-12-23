import 'package:flutter/widgets.dart';

import '../theme/app_tokens.dart';

/// Theme-reactive elevated surface card with whisper shadow and hairline border.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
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
    final effectiveBorder = noBorder ? null : (borderColor ?? palette.line);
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
