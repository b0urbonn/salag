// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import 'pixel_icon.dart';
import 'spring_button.dart';
import 'surface_card.dart';

/// Semantic tone tokens shared across Guardia's flagship UI kit primitives.
enum GuardiaTone {
  brand,
  neutral,
  success,
  warning,
  danger,
}

@immutable
class _ResolvedTone {
  const _ResolvedTone({
    required this.dot,
    required this.ink,
    required this.tint,
    required this.border,
  });

  final Color dot;
  final Color ink;
  final Color tint;
  final Color border;

  static _ResolvedTone resolve(GuardiaTone tone, AppPalette palette) {
    return switch (tone) {
      GuardiaTone.brand => _ResolvedTone(
          dot: palette.brand,
          ink: palette.isDark ? palette.brandLight : palette.brandDark,
          tint: palette.brandTint,
          border: palette.brandBorder,
        ),
      GuardiaTone.neutral => _ResolvedTone(
          dot: palette.muted,
          ink: palette.inkSoft,
          tint: palette.tint,
          border: palette.lineStrong,
        ),
      GuardiaTone.success => _ResolvedTone(
          dot: palette.riskLow,
          ink: palette.riskLow,
          tint: palette.riskLowTint,
          border: palette.riskLowBorder,
        ),
      GuardiaTone.warning => _ResolvedTone(
          dot: palette.riskMedium,
          ink: palette.riskMedium,
          tint: palette.riskMediumTint,
          border: palette.riskMediumBorder,
        ),
      GuardiaTone.danger => _ResolvedTone(
          dot: palette.riskHigh,
          ink: palette.riskHigh,
          tint: palette.riskHighTint,
          border: palette.riskHighBorder,
        ),
    };
  }
}

/// Compact pill badge with optional live pulsing/static status dot and icon
/// (e.g., `"Offline Shield"`, `"Live SMS Shield"`, `"LiteRT Ready"`).
/// Respects system reduced motion and scales cleanly up to 200% font size.
class ProtectionStatusPill extends StatefulWidget {
  const ProtectionStatusPill({
    super.key,
    required this.label,
    this.iconName,
    this.tone = GuardiaTone.brand,
    this.pulsing = false,
    this.showDot = true,
    this.compact = false,
    this.inverted = false,
    this.onTap,
    this.semanticLabel,
  });

  final String label;
  final String? iconName;
  final GuardiaTone tone;
  final bool pulsing;
  final bool showDot;
  final bool compact;

  /// When `true`, renders a crisp translucent badge designed for solid
  /// `palette.brandHeroGradient` or dark hero banners using `palette.onBrand`.
  final bool inverted;
  final VoidCallback? onTap;
  final String? semanticLabel;

  @override
  State<ProtectionStatusPill> createState() => _ProtectionStatusPillState();
}

class _ProtectionStatusPillState extends State<ProtectionStatusPill>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulse();
  }

  @override
  void didUpdateWidget(covariant ProtectionStatusPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPulse();
  }

  void _syncPulse() {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final shouldAnimate = widget.pulsing && widget.showDot && !reduceMotion;
    if (shouldAnimate) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat();
      }
    } else if (_pulseController.isAnimating || _pulseController.value != 0.0) {
      _pulseController
        ..stop()
        ..value = 0.0;
    }
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final resolved = _ResolvedTone.resolve(widget.tone, palette);
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final insideCanopy = widget.inverted && GuardiaHeroCanopy.isInside(context);
    final Color invertedInk = insideCanopy ? GuardiaHeroCanopy.ink : palette.onBrand;

    final Color bgColor = widget.inverted
        ? (insideCanopy
            ? GuardiaHeroCanopy.glassFill
            : invertedInk.withValues(alpha: 0.14))
        : resolved.tint.withValues(alpha: palette.isDark ? 0.92 : 0.84);
    final Color fgColor = widget.inverted ? invertedInk : resolved.ink;
    final Color dotColor = widget.inverted ? invertedInk : resolved.dot;
    final Color borderColor = widget.inverted
        ? (insideCanopy
            ? GuardiaHeroCanopy.glassBorder
            : invertedInk.withValues(alpha: 0.20))
        : (palette.showDefaultCardBorder
            ? resolved.border
            : resolved.border.withValues(alpha: 0.55));

    final double hPad = widget.compact ? 8.0 : 10.0;
    final double vPad = widget.compact ? 3.5 : 5.0;
    final double dotSize = widget.compact ? 5.5 : 6.5;

    final pill = AnimatedContainer(
      duration: reduceMotion ? Duration.zero : AppDurations.selection,
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: AppRadius.borderPill,
        border: Border.all(
          color: borderColor,
          width: widget.inverted
              ? 0.75
              : (palette.showDefaultCardBorder ? palette.cardBorderWidth : 0.75),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.showDot) ...[
            SizedBox(
              width: dotSize + 3,
              height: dotSize + 3,
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  if (widget.pulsing && !reduceMotion)
                    AnimatedBuilder(
                      animation: _pulseController,
                      builder: (context, _) {
                        final t = Curves.easeOutCubic
                            .transform(_pulseController.value);
                        final scale = 1.0 + (1.25 * t);
                        final opacity = (0.38 * (1.0 - t)).clamp(0.0, 1.0);
                        return Transform.scale(
                          scale: scale,
                          child: Container(
                            width: dotSize,
                            height: dotSize,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: dotColor.withValues(alpha: opacity),
                            ),
                          ),
                        );
                      },
                    ),
                  Container(
                    width: dotSize,
                    height: dotSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: dotColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4.5),
          ],
          if (widget.iconName != null) ...[
            PixelIcon(
              widget.iconName!,
              size: widget.compact ? 12 : 13,
              color: fgColor,
            ),
            const SizedBox(width: 4.5),
          ],
          Flexible(
            child: Text(
              widget.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.label.copyWith(
                fontSize: widget.compact ? 11.0 : 12.0,
                height: 1.2,
                letterSpacing: 0.0,
                fontWeight: FontWeight.w600,
                color: fgColor,
              ),
            ),
          ),
        ],
      ),
    );

    if (widget.onTap != null) {
      return SpringButton(
        onPressed: widget.onTap,
        borderRadius: AppRadius.borderPill,
        semanticLabel: widget.semanticLabel ?? widget.label,
        child: pill,
      );
    }

    return Semantics(
      label: widget.semanticLabel ?? widget.label,
      child: pill,
    );
  }
}

/// Data model for a single telemetry cell inside [BentoMetricStrip].
@immutable
class BentoMetricItem {
  const BentoMetricItem({
    required this.label,
    required this.value,
    this.numericValue,
    this.valuePrefix = '',
    this.valueSuffix = '',
    this.caption,
    this.tone,
    this.accentColor,
    this.onTap,
  });

  final String label;
  final String value;

  /// Optional numeric target for smooth tabular count-up animation.
  /// When provided (and `animateCountUp` is true), animates from 0 to
  /// [numericValue] wrapped in [valuePrefix] and [valueSuffix].
  final int? numericValue;
  final String valuePrefix;
  final String valueSuffix;
  final String? caption;
  final GuardiaTone? tone;
  final Color? accentColor;
  final VoidCallback? onTap;
}

/// Clean horizontal 2-or-3-cell telemetry strip (anti-slop replacement for bulky
/// card soup). Separates metrics with crisp hairlines inside one unified
/// [SurfaceCard] or tinted capsule, and switches cleanly to a vertical hairline
/// stack at high OS text scales (200%) or narrow widths so it NEVER overflows.
class BentoMetricStrip extends StatelessWidget {
  const BentoMetricStrip({
    super.key,
    required this.items,
    this.tinted = false,
    this.elevated = false,
    this.radius = AppRadius.lg,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    this.animateCountUp = true,
  });

  final List<BentoMetricItem> items;
  final bool tinted;
  final bool elevated;
  final double radius;
  final EdgeInsetsGeometry padding;
  final bool animateCountUp;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final scaledFontSize = MediaQuery.textScalerOf(context).scale(14.0);
    final isLargeText = scaledFontSize >= 20.0; // >= ~1.43x text scale

    return SurfaceCard(
      padding: padding,
      radius: radius,
      color: tinted ? palette.surfaceMuted : palette.surface,
      elevated: !tinted && elevated,
      shadows: tinted ? const [] : null,
      noBorder: tinted && !palette.showDefaultCardBorder,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final useVerticalStack =
              isLargeText || constraints.maxWidth < items.length * 96;

          if (useVerticalStack) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Container(height: 1, color: palette.line),
                    ),
                  _BentoMetricCell(
                    item: items[i],
                    animateCountUp: animateCountUp && !disableAnimations,
                    horizontalLayout: true,
                    availableWidth: constraints.maxWidth,
                  ),
                ],
              ],
            );
          }

          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0)
                    Container(
                      width: 1,
                      margin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 2,
                      ),
                      color: palette.line,
                    ),
                  Expanded(
                    child: _BentoMetricCell(
                      item: items[i],
                      animateCountUp: animateCountUp && !disableAnimations,
                      horizontalLayout: false,
                      availableWidth: constraints.maxWidth / items.length,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BentoMetricCell extends StatelessWidget {
  const _BentoMetricCell({
    required this.item,
    required this.animateCountUp,
    required this.horizontalLayout,
    required this.availableWidth,
  });

  final BentoMetricItem item;
  final bool animateCountUp;
  final bool horizontalLayout;
  final double availableWidth;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final Color valueColor = item.accentColor ??
        (item.tone != null
            ? _ResolvedTone.resolve(item.tone!, palette).ink
            : palette.ink);

    Widget buildValueText(String text) {
      return Text(
        text,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: AppTypography.monoScore.copyWith(
          fontSize: 20,
          height: 1.15,
          color: valueColor,
        ),
      );
    }

    final Widget valueWidget =
        (item.numericValue != null && animateCountUp)
            ? TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  begin: 0,
                  end: item.numericValue!.toDouble(),
                ),
                duration: AppDurations.countUp,
                curve: Curves.easeOutCubic,
                builder: (context, val, _) => buildValueText(
                  '${item.valuePrefix}${val.round()}${item.valueSuffix}',
                ),
              )
            : buildValueText(item.value);

    final bool stackValueBelowLabel = horizontalLayout && availableWidth < 210;

    final Widget content;
    if (horizontalLayout && !stackValueBelowLabel) {
      content = Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  item.label.toUpperCase(),
                  style: AppTypography.eyebrow.copyWith(
                    fontSize: 10.5,
                    color: palette.muted,
                  ),
                ),
                if (item.caption != null && item.caption!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    item.caption!,
                    style: AppTypography.meta.copyWith(
                      fontSize: 12,
                      color: palette.muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            flex: 2,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: valueWidget,
            ),
          ),
        ],
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            item.label.toUpperCase(),
            maxLines: stackValueBelowLabel ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.eyebrow.copyWith(
              fontSize: 10,
              letterSpacing: 0.65,
              color: palette.muted,
            ),
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: valueWidget,
          ),
          if (item.caption != null && item.caption!.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(
              item.caption!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.meta.copyWith(
                fontSize: 11.5,
                height: 1.3,
                color: palette.muted,
              ),
            ),
          ],
        ],
      );
    }

    if (item.onTap != null) {
      return SpringButton(
        onPressed: item.onTap,
        borderRadius: AppRadius.borderSm,
        semanticLabel: '${item.label}: ${item.value}',
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
          child: content,
        ),
      );
    }

    return Semantics(
      label: '${item.label}: ${item.value}'
          '${item.caption != null ? ', ${item.caption}' : ''}',
      child: content,
    );
  }
}

/// Consistent editorial section header with tracked uppercase [eyebrow] title
/// on the left and optional tabular mono count or ghost action link (`See all >`)
/// on the right. Wraps cleanly under 200% OS text scaling.
class EditorialSectionHeader extends StatelessWidget {
  const EditorialSectionHeader({
    super.key,
    required this.title,
    this.count,
    this.countLabel,
    this.actionLabel,
    this.onAction,
    this.leadingIcon,
    this.padding = EdgeInsets.zero,
  });

  final String title;
  final int? count;
  final String? countLabel;
  final String? actionLabel;
  final VoidCallback? onAction;
  final String? leadingIcon;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final badgeText = countLabel ?? (count != null ? '$count' : null);
    final scaledFontSize = MediaQuery.textScalerOf(context).scale(14.0);
    final isLargeText = scaledFontSize >= 19.5;

    final Widget? badgeWidget = badgeText == null
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: palette.tint,
              borderRadius: AppRadius.borderPill,
            ),
            child: Text(
              badgeText,
              style: AppTypography.monoSmall.copyWith(
                fontSize: 10.5,
                color: palette.inkSoft,
              ),
            ),
          );

    final Widget titleCluster = isLargeText
        ? Wrap(
            spacing: 7,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (leadingIcon != null)
                PixelIcon(leadingIcon!, size: 13.5, color: palette.muted),
              Text(
                title.toUpperCase(),
                style: AppTypography.eyebrow.copyWith(
                  color: palette.muted,
                ),
              ),
              ?badgeWidget,
            ],
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leadingIcon != null) ...[
                PixelIcon(leadingIcon!, size: 13.5, color: palette.muted),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  title.toUpperCase(),
                  style: AppTypography.eyebrow.copyWith(
                    color: palette.muted,
                  ),
                ),
              ),
              if (badgeWidget != null) ...[
                const SizedBox(width: 7),
                badgeWidget,
              ],
            ],
          );

    final Color actionColor =
        palette.isDark ? palette.brandLight : palette.brandDark;

    final Widget? actionWidget = (actionLabel != null && onAction != null)
        ? SpringButton(
            onPressed: onAction,
            borderRadius: AppRadius.borderSm,
            semanticLabel: actionLabel,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      actionLabel!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label.copyWith(
                        fontSize: 13,
                        color: actionColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  PixelIcon(
                    'chevron-right',
                    size: 14,
                    color: actionColor,
                  ),
                ],
              ),
            ),
          )
        : null;

    return Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final useWrap =
              actionWidget != null && (isLargeText || constraints.maxWidth < 290);
          if (useWrap) {
            return SizedBox(
              width: double.infinity,
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  titleCluster,
                  actionWidget,
                ],
              ),
            );
          }

          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(child: titleCluster),
              if (actionWidget != null) ...[
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: constraints.maxWidth * 0.48,
                  ),
                  child: actionWidget,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Consistent squircle (`radius 12` or `14`) icon container with soft tint
/// background and brand/semantic icon (commonly `size: 36`, `40`, or `44`).
class TintedIconBadge extends StatelessWidget {
  const TintedIconBadge({
    super.key,
    required this.iconName,
    this.size = 40,
    this.iconSize,
    this.tone = GuardiaTone.brand,
    this.backgroundColor,
    this.iconColor,
    this.borderColor,
    this.radius,
    this.circular = false,
  });

  final String iconName;
  final double size;
  final double? iconSize;
  final GuardiaTone tone;
  final Color? backgroundColor;
  final Color? iconColor;
  final Color? borderColor;
  final double? radius;
  final bool circular;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final resolved = _ResolvedTone.resolve(tone, palette);
    final effectiveBg = backgroundColor ??
        (palette.showDefaultCardBorder
            ? resolved.tint
            : resolved.tint.withValues(alpha: 0.82));
    final effectiveIconColor = iconColor ?? resolved.dot;
    final effectiveRadius =
        circular ? AppRadius.pill : (radius ?? (size >= 44 ? 12.0 : 10.0));
    final effectiveBorder = borderColor ??
        (palette.showDefaultCardBorder ? resolved.border : null);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: effectiveBg,
        borderRadius: BorderRadius.circular(effectiveRadius),
        border: effectiveBorder == null
            ? null
            : Border.all(
                color: effectiveBorder,
                width: palette.cardBorderWidth,
              ),
      ),
      alignment: Alignment.center,
      child: PixelIcon(
        iconName,
        size: iconSize ?? (size * 0.46),
        color: effectiveIconColor,
      ),
    );
  }
}

/// Designed empty state with centered tinted concentric icon halo, crisp title,
/// concise muted description, and optional single dominant CTA.
class GuardiaEmptyState extends StatelessWidget {
  const GuardiaEmptyState({
    super.key,
    required this.iconName,
    required this.title,
    required this.description,
    this.tone = GuardiaTone.brand,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    this.compact = false,
    this.framed = false,
  });

  final String iconName;
  final String title;
  final String description;
  final GuardiaTone tone;
  final String? actionLabel;
  final String? actionIcon;
  final VoidCallback? onAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;
  final bool compact;
  final bool framed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final resolved = _ResolvedTone.resolve(tone, palette);
    final double outerSize = compact ? 56 : 68;
    final double innerSize = compact ? 44 : 52;

    final body = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: framed ? 6 : 20,
        vertical: compact ? 16 : 28,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: outerSize,
            height: outerSize,
            decoration: BoxDecoration(
              color: resolved.tint.withValues(alpha: palette.isDark ? 0.55 : 0.6),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Container(
              width: innerSize,
              height: innerSize,
              decoration: BoxDecoration(
                color: resolved.tint,
                shape: BoxShape.circle,
                border: palette.showDefaultCardBorder
                    ? Border.all(
                        color: resolved.border,
                        width: palette.cardBorderWidth,
                      )
                    : null,
              ),
              alignment: Alignment.center,
              child: PixelIcon(
                iconName,
                size: compact ? 20 : 24,
                color: resolved.dot,
              ),
            ),
          ),
          SizedBox(height: compact ? 12 : 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: (compact ? AppTypography.title : AppTypography.h2).copyWith(
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 320),
            child: Text(
              description,
              textAlign: TextAlign.center,
              style: AppTypography.bodyMuted.copyWith(
                fontSize: compact ? 13.5 : 14.5,
                height: 1.48,
                color: palette.muted,
              ),
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            SizedBox(height: compact ? 16 : 20),
            PrimaryButton(
              label: actionLabel!,
              leadingIcon: actionIcon,
              minHeight: 48,
              fullWidth: false,
              onPressed: onAction,
            ),
          ],
          if (secondaryActionLabel != null && onSecondaryAction != null) ...[
            const SizedBox(height: 6),
            GhostButton(
              label: secondaryActionLabel!,
              minHeight: 42,
              onPressed: onSecondaryAction,
            ),
          ],
        ],
      ),
    );

    if (framed) {
      return SurfaceCard(
        padding: const EdgeInsets.all(16),
        radius: AppRadius.lg,
        child: Center(child: body),
      );
    }

    return Center(child: body);
  }
}

/// Unified tactile pill search bar (`minHeight: 48`, `radius: 999`, animated
/// `2px` brand focus ring, instant clear button) shared across Messages,
/// History, and the Verified PH Directory.
class GuardiaSearchPill extends StatefulWidget {
  const GuardiaSearchPill({
    super.key,
    required this.controller,
    required this.hintText,
    this.focusNode,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
    this.clearSemanticLabel = 'Clear search',
    this.hapticsEnabled = true,
    this.autofocus = false,
    this.trailing,
  });

  final TextEditingController controller;
  final String hintText;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;
  final String clearSemanticLabel;
  final bool hapticsEnabled;
  final bool autofocus;
  final Widget? trailing;

  @override
  State<GuardiaSearchPill> createState() => _GuardiaSearchPillState();
}

class _GuardiaSearchPillState extends State<GuardiaSearchPill> {
  FocusNode? _ownedFocusNode;
  bool _focused = false;
  bool _hasText = false;

  FocusNode get _effectiveFocus => widget.focusNode ?? _ownedFocusNode!;

  @override
  void initState() {
    super.initState();
    if (widget.focusNode == null) {
      _ownedFocusNode = FocusNode();
    }
    _focused = _effectiveFocus.hasFocus;
    _hasText = widget.controller.text.isNotEmpty;
    _effectiveFocus.addListener(_handleFocusChange);
    widget.controller.addListener(_handleTextChange);
  }

  @override
  void didUpdateWidget(covariant GuardiaSearchPill oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode != widget.focusNode) {
      (oldWidget.focusNode ?? _ownedFocusNode)
          ?.removeListener(_handleFocusChange);
      if (widget.focusNode != null) {
        _ownedFocusNode?.dispose();
        _ownedFocusNode = null;
      } else {
        _ownedFocusNode ??= FocusNode();
      }
      _focused = _effectiveFocus.hasFocus;
      _effectiveFocus.addListener(_handleFocusChange);
    }
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleTextChange);
      _hasText = widget.controller.text.isNotEmpty;
      widget.controller.addListener(_handleTextChange);
    }
  }

  void _handleFocusChange() {
    final next = _effectiveFocus.hasFocus;
    if (mounted && next != _focused) {
      setState(() => _focused = next);
    }
  }

  void _handleTextChange() {
    final next = widget.controller.text.isNotEmpty;
    if (mounted && next != _hasText) {
      setState(() => _hasText = next);
    }
  }

  void _clear() {
    widget.controller.clear();
    widget.onChanged?.call('');
    widget.onClear?.call();
  }

  @override
  void dispose() {
    _effectiveFocus.removeListener(_handleFocusChange);
    widget.controller.removeListener(_handleTextChange);
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final Color borderColor = _focused
        ? palette.brand
        : (palette.showDefaultCardBorder
            ? palette.line
            : palette.line.withValues(alpha: 0.75));

    final List<BoxShadow> shadows = _focused
        ? [
            BoxShadow(
              color: palette.brand.withValues(
                alpha: palette.isDark ? 0.16 : 0.10,
              ),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ]
        : palette.cardShadows;

    return AnimatedContainer(
      duration: disableAnimations ? Duration.zero : AppDurations.selection,
      curve: Curves.easeOutCubic,
      constraints: const BoxConstraints(minHeight: 48),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: AppRadius.borderPill,
        border: Border.all(
          color: borderColor,
          width: _focused
              ? 1.75
              : (palette.showDefaultCardBorder
                  ? palette.cardBorderWidth
                  : 0.75),
        ),
        boxShadow: shadows,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 16, right: 8),
            child: Icon(
              Icons.search_rounded,
              size: 20,
              color: _focused ? palette.brand : palette.muted,
            ),
          ),
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _effectiveFocus,
              autofocus: widget.autofocus,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              textInputAction: TextInputAction.search,
              style: AppTypography.body.copyWith(
                fontSize: 16,
                color: palette.ink,
              ),
              decoration: InputDecoration(
                hintText: widget.hintText,
                hintStyle: AppTypography.bodyMuted.copyWith(
                  fontSize: 15,
                  color: palette.muted,
                ),
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
          if (_hasText)
            SpringButton(
              onPressed: _clear,
              borderRadius: AppRadius.borderPill,
              haptic: widget.hapticsEnabled,
              semanticLabel: widget.clearSemanticLabel,
              child: SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: PixelIcon(
                    'x-circle',
                    size: 18,
                    color: palette.muted,
                  ),
                ),
              ),
            )
          else if (widget.trailing != null)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: widget.trailing!,
            )
          else
            const SizedBox(width: 14),
        ],
      ),
    );
  }
}

/// Inherited marker so inverted controls (e.g. [ProtectionStatusPill]) placed
/// inside a [GuardiaHeroCanopy] automatically render crisp white-on-glass styling
/// across all 4 themes, including Dark (`gabi`).
class _GuardiaCanopyScope extends InheritedWidget {
  const _GuardiaCanopyScope({required super.child});

  @override
  bool updateShouldNotify(covariant _GuardiaCanopyScope oldWidget) => false;
}

/// Full-bleed curved brand canopy header designed for top-of-screen flagship
/// hero zones (Check, Onboarding, Messages Setup, Call Guard, Settings).
///
/// Foreground copy inside [GuardiaHeroCanopy] should use crisp [ink] (`#FFFFFF`)
/// and [inkMuted] (`78% white`), with [glassFill] + [glassBorder] (`0.75px`)
/// for translucent top-bar buttons and pills. Any `ProtectionStatusPill(inverted: true)`
/// placed inside automatically adapts to white-on-glass on all 4 themes.
class GuardiaHeroCanopy extends StatelessWidget {
  const GuardiaHeroCanopy({
    super.key,
    required this.child,
    this.obsidian = false,
    this.solidColor,
    this.showRadarRings = true,
    this.radarCenter = const Alignment(0.75, -0.35),
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 44),
    this.bottomRadius = 28,
    this.includeSafeAreaTop = true,
  });

  final Widget child;

  /// Uses a deep cinematic smoked obsidian-emerald gradient (`#0B1412 -> #122721`)
  /// ideal for Video Call Guard even in light mode.
  final bool obsidian;

  /// When set, paints a flat [solidColor] fill instead of the theme gradient.
  final Color? solidColor;

  /// Draws crisp `1px` concentric radar arcs radiating gently from [radarCenter]
  /// at 7%–11% white opacity (zero blur, reduced-motion safe).
  final bool showRadarRings;
  final Alignment radarCenter;
  final EdgeInsetsGeometry padding;
  final double bottomRadius;
  final bool includeSafeAreaTop;

  /// Crisp primary white ink for text and icons inside [GuardiaHeroCanopy].
  static const Color ink = Color(0xFFFFFFFF);

  /// Secondary muted white ink (78% opacity) for subtitles inside [GuardiaHeroCanopy].
  static const Color inkMuted = Color(0xC7FFFFFF);

  /// Frosted translucent pill fill (14% white) for top-bar actions on the canopy.
  static const Color glassFill = Color(0x24FFFFFF);

  /// Subtle `0.75px` frosted pill border (22% white) for top-bar actions on the canopy.
  static const Color glassBorder = Color(0x38FFFFFF);

  /// Returns `true` when [context] sits inside a [GuardiaHeroCanopy].
  static bool isInside(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_GuardiaCanopyScope>() !=
        null;
  }

  List<Color> _gradientColors(AppPalette palette) {
    if (obsidian) {
      return const [
        Color(0xFF0D0E10),
        Color(0xFF121316),
        Color(0xFF18191D),
      ];
    }
    return switch (palette.id) {
      AppThemeId.sage => const [
          Color(0xFF1A1B1F),
          Color(0xFF121316),
          Color(0xFF0B0C0E),
        ],
      AppThemeId.manila => const [
          Color(0xFF282320),
          Color(0xFF1D1917),
          Color(0xFF14110F),
        ],
      AppThemeId.gabi => const [
          Color(0xFF17171C),
          Color(0xFF101014),
          Color(0xFF09090B),
        ],
      AppThemeId.araw => const [
          Color(0xFF111114),
          Color(0xFF08080A),
          Color(0xFF000000),
        ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final radius = BorderRadius.vertical(
      bottom: Radius.circular(bottomRadius),
    );
    final colors = _gradientColors(palette);

    Widget content = Padding(
      padding: padding,
      child: child,
    );
    if (includeSafeAreaTop) {
      content = SafeArea(
        bottom: false,
        child: content,
      );
    }

    final canopy = _GuardiaCanopyScope(
      child: ClipRRect(
        borderRadius: radius,
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: solidColor,
            gradient: solidColor == null
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    stops: const [0.0, 0.52, 1.0],
                    colors: colors,
                  )
                : null,
            border: palette.isDark
                ? Border(
                    bottom: BorderSide(
                      color: palette.brandBorder.withValues(alpha: 0.45),
                      width: 0.75,
                    ),
                  )
                : null,
          ),
          child: Stack(
            children: [
              if (showRadarRings)
                Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _CanopyRadarPainter(center: radarCenter),
                    ),
                  ),
                ),
              DefaultTextStyle.merge(
                style: const TextStyle(color: ink),
                child: content,
              ),
            ],
          ),
        ),
      ),
    );

    if (!includeSafeAreaTop) return canopy;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: canopy,
    );
  }
}

class _CanopyRadarPainter extends CustomPainter {
  const _CanopyRadarPainter({required this.center});

  final Alignment center;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    final origin = center.alongSize(size);
    final base = size.width;
    final radii = <double>[
      base * 0.14,
      base * 0.27,
      base * 0.42,
      base * 0.58,
    ];
    const alphas = <double>[0.11, 0.095, 0.08, 0.07];

    for (var i = 0; i < radii.length; i++) {
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: alphas[i])
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..isAntiAlias = true;
      canvas.drawCircle(origin, radii[i], paint);
    }

    final anchorPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.10)
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawCircle(origin, 2.5, anchorPaint);
  }

  @override
  bool shouldRepaint(covariant _CanopyRadarPainter oldDelegate) {
    return oldDelegate.center != center;
  }
}

/// Bold solid-color verdict header band meant to sit flush at the top of a
/// rounded `SurfaceCard(padding: EdgeInsets.zero)` while clean white/surface
/// details continue smoothly underneath.
///
/// Automatically deepens high-luminance dark-mode semantic tokens so bold white
/// display typography maintains crisp WCAG AA+ contrast across all 4 themes,
/// and stacks gracefully at 200% OS font scaling.
class GuardiaVerdictHeader extends StatelessWidget {
  const GuardiaVerdictHeader({
    super.key,
    required this.color,
    required this.title,
    this.eyebrow,
    this.scoreLabel,
    this.iconName = 'alert-circle',
    this.trailing,
    this.topRadius = AppRadius.xl,
  });

  final Color color;
  final String title;
  final String? eyebrow;
  final String? scoreLabel;
  final String iconName;
  final Widget? trailing;
  final double topRadius;

  /// Ensures bright dark-mode semantic colors (`luminance > 0.24`) deepen into
  /// a rich authoritative banner tone so white foreground typography stays AA+.
  Color _resolvedBannerColor(Color raw) {
    if (raw.computeLuminance() <= 0.24) return raw;
    final hsl = HSLColor.fromColor(raw);
    return hsl
        .withLightness(hsl.lightness.clamp(0.24, 0.34))
        .withSaturation((hsl.saturation * 0.92).clamp(0.45, 0.88))
        .toColor();
  }

  @override
  Widget build(BuildContext context) {
    final bannerColor = _resolvedBannerColor(color);
    final deeperShade = Color.lerp(bannerColor, Colors.black, 0.16)!;
    final scaledFontSize = MediaQuery.textScalerOf(context).scale(14.0);
    final isLargeText = scaledFontSize >= 20.0;
    final borderRadius = BorderRadius.vertical(
      top: Radius.circular(topRadius),
    );

    final Widget iconBadge = Container(
      width: 42,
      height: 42,
      decoration: const BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Color(0x1C000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: PixelIcon(
        iconName,
        size: 21,
        color: bannerColor,
      ),
    );

    final Widget titleColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (eyebrow != null && eyebrow!.trim().isNotEmpty) ...[
          Text(
            eyebrow!.toUpperCase(),
            style: AppTypography.eyebrow.copyWith(
              fontSize: 10.5,
              letterSpacing: 1.15,
              color: Colors.white.withValues(alpha: 0.78),
            ),
          ),
          const SizedBox(height: 3),
        ],
        Text(
          title,
          style: AppTypography.h1.copyWith(
            fontSize: 22.5,
            letterSpacing: -0.6,
            height: 1.12,
            color: Colors.white,
          ),
        ),
      ],
    );

    final Widget? scorePill = scoreLabel == null
        ? null
        : Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: AppRadius.borderPill,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.26),
                width: 0.75,
              ),
            ),
            child: Text(
              scoreLabel!,
              style: AppTypography.mono.copyWith(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          );

    final bool hasRightContent = scorePill != null || trailing != null;

    return ClipRRect(
      borderRadius: borderRadius,
      child: Container(
        width: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [bannerColor, deeperShade],
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: _VerdictFacetPainter(),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final stackRight = hasRightContent &&
                      (isLargeText || constraints.maxWidth < 280);

                  if (stackRight) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            iconBadge,
                            const SizedBox(width: 13),
                            Expanded(child: titleColumn),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            ?scorePill,
                            ?trailing,
                          ],
                        ),
                      ],
                    );
                  }

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      iconBadge,
                      const SizedBox(width: 13),
                      Expanded(child: titleColumn),
                      if (hasRightContent) ...[
                        const SizedBox(width: 10),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ?scorePill,
                            if (scorePill != null && trailing != null)
                              const SizedBox(width: 8),
                            ?trailing,
                          ],
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VerdictFacetPainter extends CustomPainter {
  const _VerdictFacetPainter();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;

    // Primary crisp diagonal architectural facet on the right side (9% white)
    final primaryFacet = Path()
      ..moveTo(size.width * 0.64, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width * 0.48, size.height)
      ..close();

    canvas.drawPath(
      primaryFacet,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.09)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );

    // Secondary crisp upper-right bevel facet (6% white)
    final secondaryFacet = Path()
      ..moveTo(size.width * 0.78, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height * 0.72)
      ..lineTo(size.width * 0.66, size.height * 0.72)
      ..close();

    canvas.drawPath(
      secondaryFacet,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.06)
        ..style = PaintingStyle.fill
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _VerdictFacetPainter oldDelegate) => false;
}

/// Segment item descriptor for [GuardiaSegmentedControl].
@immutable
class GuardiaSegment<T> {
  const GuardiaSegment({
    required this.value,
    required this.label,
    this.badgeCount,
  });

  final T value;
  final String label;
  final int? badgeCount;
}

/// Tactile animated sliding segmented control with two refined modes:
/// - `darkActivePill: false` (default): crisp `surface` sliding pill with
///   whisper shadow inside a soft recessed `tint` track (`r12` inside `r14`).
/// - `darkActivePill: true`: full-pill (`r999`) high-contrast `ctaFill` active
///   pill with `ctaInk` text inside a soft recessed `tint` track.
///
/// Scales labels cleanly with `FittedBox(fit: BoxFit.scaleDown)` so multi-tab
/// controls never overflow even at 200% OS font scaling.
class GuardiaSegmentedControl<T> extends StatelessWidget {
  const GuardiaSegmentedControl({
    super.key,
    required this.segments,
    required this.selected,
    required this.onChanged,
    this.darkActivePill = false,
    this.hapticsEnabled = true,
  });

  final List<GuardiaSegment<T>> segments;
  final T selected;
  final ValueChanged<T> onChanged;
  final bool darkActivePill;
  final bool hapticsEnabled;

  @override
  Widget build(BuildContext context) {
    if (segments.isEmpty) return const SizedBox.shrink();

    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    var selectedIndex = segments.indexWhere((s) => s.value == selected);
    if (selectedIndex < 0) selectedIndex = 0;

    final double trackRadius = darkActivePill ? AppRadius.pill : 14.0;
    final double pillRadius = darkActivePill ? AppRadius.pill : 12.0;
    final double trackPad = darkActivePill ? 3.0 : 3.5;

    final Color activeFill =
        darkActivePill ? palette.ctaFill : palette.surface;
    final Color activeInk =
        darkActivePill ? palette.ctaInk : palette.ink;
    final Color inactiveInk =
        darkActivePill ? palette.inkSoft : palette.muted;

    final Color trackBorder = palette.showDefaultCardBorder
        ? palette.line
        : palette.line.withValues(alpha: 0.55);

    final Color? pillBorder = darkActivePill
        ? null
        : (palette.showDefaultCardBorder
            ? palette.lineStrong
            : palette.line.withValues(alpha: 0.6));

    final List<BoxShadow> pillShadows = darkActivePill
        ? (palette.isDark
            ? const []
            : const [
                BoxShadow(
                  color: Color(0x100F1512),
                  blurRadius: 4,
                  offset: Offset(0, 1),
                ),
              ])
        : palette.cardShadows;

    return Container(
      constraints: const BoxConstraints(minHeight: 44),
      padding: EdgeInsets.all(trackPad),
      decoration: BoxDecoration(
        color: palette.tint,
        borderRadius: BorderRadius.circular(trackRadius),
        border: Border.all(
          color: trackBorder,
          width: palette.showDefaultCardBorder
              ? palette.cardBorderWidth
              : 0.75,
        ),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segWidth = constraints.maxWidth / segments.length;

          return Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(
                  child: Stack(
                    children: [
                      AnimatedPositioned(
                        duration: disableAnimations
                            ? Duration.zero
                            : const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        left: selectedIndex * segWidth,
                        top: 0,
                        bottom: 0,
                        width: segWidth,
                        child: AnimatedContainer(
                          duration: disableAnimations
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                          curve: Curves.easeOutCubic,
                          decoration: BoxDecoration(
                            color: activeFill,
                            borderRadius: BorderRadius.circular(pillRadius),
                            border: pillBorder == null
                                ? null
                                : Border.all(
                                    color: pillBorder,
                                    width: palette.showDefaultCardBorder
                                        ? palette.cardBorderWidth
                                        : 0.75,
                                  ),
                            boxShadow: pillShadows,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < segments.length; i++)
                    Expanded(
                      child: _SegmentedControlSlot<T>(
                        segment: segments[i],
                        selected: i == selectedIndex,
                        activeInk: activeInk,
                        inactiveInk: inactiveInk,
                        darkActivePill: darkActivePill,
                        pillRadius: pillRadius,
                        hapticsEnabled: hapticsEnabled,
                        onTap: () {
                          if (i != selectedIndex) {
                            if (hapticsEnabled) {
                              HapticFeedback.selectionClick();
                            }
                            onChanged(segments[i].value);
                          }
                        },
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SegmentedControlSlot<T> extends StatelessWidget {
  const _SegmentedControlSlot({
    required this.segment,
    required this.selected,
    required this.activeInk,
    required this.inactiveInk,
    required this.darkActivePill,
    required this.pillRadius,
    required this.hapticsEnabled,
    required this.onTap,
  });

  final GuardiaSegment<T> segment;
  final bool selected;
  final Color activeInk;
  final Color inactiveInk;
  final bool darkActivePill;
  final double pillRadius;
  final bool hapticsEnabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final hasBadge = segment.badgeCount != null && segment.badgeCount! > 0;
    final targetColor = selected ? activeInk : inactiveInk;
    final semanticLabel = hasBadge
        ? '${segment.label}, ${segment.badgeCount}'
        : segment.label;

    final Color badgeBg = selected
        ? (darkActivePill
            ? activeInk.withValues(alpha: 0.18)
            : palette.tint)
        : palette.surface.withValues(alpha: palette.isDark ? 0.45 : 0.75);
    final Color badgeFg = selected
        ? (darkActivePill ? activeInk : palette.inkSoft)
        : palette.muted;

    return Semantics(
      button: true,
      selected: selected,
      label: semanticLabel,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(pillRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(pillRadius),
          splashColor: Colors.transparent,
          highlightColor: palette.ink.withValues(alpha: 0.04),
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 38),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: targetColor),
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                builder: (context, animatedColor, _) {
                  final textColor = animatedColor ?? targetColor;
                  return Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        segment.label,
                        maxLines: 1,
                        softWrap: false,
                        style: AppTypography.label.copyWith(
                          fontSize: 13.5,
                          height: 1.15,
                          letterSpacing: -0.1,
                          fontWeight:
                              selected ? FontWeight.w600 : FontWeight.w500,
                          color: textColor,
                        ),
                      ),
                      if (hasBadge) ...[
                        const SizedBox(width: 5),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5.5,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: badgeBg,
                            borderRadius: AppRadius.borderPill,
                          ),
                          child: Text(
                            '${segment.badgeCount}',
                            style: AppTypography.monoSmall.copyWith(
                              fontSize: 10.5,
                              height: 1.1,
                              color: badgeFg,
                            ),
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact pill filter chip shared by inbox-style screens (SMS, CallBlock).
class GuardiaFilterChip extends StatelessWidget {
  const GuardiaFilterChip({
    super.key,
    required this.iconName,
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    this.hapticsEnabled = true,
    this.alert = false,
  });

  final String iconName;
  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;
  final bool hapticsEnabled;
  final bool alert;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final brandTextInk =
        palette.isDark ? palette.brandLight : palette.brandDark;
    final hasAlerts = alert && count > 0;
    final fg = selected
        ? brandTextInk
        : (hasAlerts ? palette.riskHigh : palette.inkSoft);

    return GestureDetector(
      onTap: () {
        if (hapticsEnabled) HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 160),
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: selected ? palette.brandTint : palette.surface,
          borderRadius: AppRadius.borderPill,
          border: Border.all(
            color: selected ? palette.brandBorder : palette.line,
            width: palette.cardBorderWidth,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelIcon(iconName, size: 14, color: fg),
            const SizedBox(width: 6),
            Text(
              label,
              maxLines: 1,
              style: AppTypography.label.copyWith(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: selected ? brandTextInk : palette.ink,
              ),
            ),
            if (count > 0) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 1,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? brandTextInk.withValues(alpha: 0.16)
                      : palette.tint,
                  borderRadius: AppRadius.borderPill,
                ),
                child: Text(
                  '$count',
                  style: AppTypography.monoSmall.copyWith(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? brandTextInk : palette.muted,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
