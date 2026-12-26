import 'package:flutter/widgets.dart';

import '../theme/app_tokens.dart';

/// Clean elevated surface card with crisp Apple/Linear tonal discipline:
/// pure white/elevated surface over tinted canvas, whisper shadow, and a
/// subtle `0.75px` hairline on Light/Warm themes (upgraded to crisp `1px`/`1.5px`
/// structural borders on Dark and High-Contrast themes).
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
    this.gradient,
    this.elevated = false,
    this.accentTopBorder,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final Color? color;
  final Color? borderColor;
  final double? borderWidth;
  final List<BoxShadow>? shadows;
  final bool noBorder;

  /// Optional gradient fill (e.g. `palette.brandHeroGradient`). Overrides [color].
  final Gradient? gradient;

  /// Uses [AppPalette.elevatedShadows] instead of whisper [AppPalette.cardShadows]
  /// when [shadows] is not explicitly supplied.
  final bool elevated;

  /// Optional semantic accent color. Rendered cleanly as a restrained `1px`
  /// tinted hairline border (when [borderColor] is unset) rather than a heavy
  /// top stripe.
  final Color? accentTopBorder;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final Color? effectiveBorder;
    final double effectiveBorderWidth;
    if (noBorder) {
      effectiveBorder = null;
      effectiveBorderWidth = 0;
    } else if (borderColor != null) {
      effectiveBorder = borderColor;
      effectiveBorderWidth = borderWidth ?? palette.cardBorderWidth;
    } else if (accentTopBorder != null) {
      effectiveBorder = accentTopBorder!.withValues(
        alpha: palette.isDark ? 0.34 : 0.24,
      );
      effectiveBorderWidth = borderWidth ??
          (palette.showDefaultCardBorder ? palette.cardBorderWidth : 1.0);
    } else if (palette.showDefaultCardBorder) {
      effectiveBorder = palette.line;
      effectiveBorderWidth = borderWidth ?? palette.cardBorderWidth;
    } else if (gradient == null) {
      effectiveBorder = palette.line.withValues(alpha: 0.75);
      effectiveBorderWidth = borderWidth ?? 0.75;
    } else {
      effectiveBorder = null;
      effectiveBorderWidth = 0;
    }

    final effectiveShadows = shadows ??
        (elevated ? palette.elevatedShadows : palette.cardShadows);

    return AnimatedContainer(
      duration: disableAnimations ? Duration.zero : AppDurations.selection,
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        color: gradient == null ? (color ?? palette.surface) : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: effectiveBorder == null
            ? null
            : Border.all(
                color: effectiveBorder,
                width: effectiveBorderWidth,
              ),
        boxShadow: effectiveShadows,
      ),
      padding: padding,
      child: child,
    );
  }
}
