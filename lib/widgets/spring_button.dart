// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_tokens.dart';
import 'pixel_icon.dart';

/// Tactile press-scale wrapper (`0.975` over `110ms` + light haptic feedback).
class SpringButton extends StatefulWidget {
  const SpringButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.enabled = true,
    this.borderRadius = AppRadius.borderMd,
    this.semanticLabel,
    this.haptic = true,
    this.scaleDown = 0.975,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final bool enabled;
  final BorderRadius borderRadius;
  final String? semanticLabel;
  final bool haptic;
  final double scaleDown;

  @override
  State<SpringButton> createState() => _SpringButtonState();
}

class _SpringButtonState extends State<SpringButton> {
  bool _pressed = false;

  bool get _isInteractive => widget.enabled && widget.onPressed != null;

  void _handleTapDown(TapDownDetails _) {
    if (!_isInteractive) return;
    setState(() => _pressed = true);
  }

  void _handleTapUp(TapUpDetails _) {
    if (_pressed) setState(() => _pressed = false);
  }

  void _handleTapCancel() {
    if (_pressed) setState(() => _pressed = false);
  }

  void _handleTap() {
    if (!_isInteractive) return;
    if (widget.haptic) {
      HapticFeedback.lightImpact();
    }
    widget.onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      enabled: _isInteractive,
      label: widget.semanticLabel,
      child: AnimatedScale(
        scale: (_pressed && !disableAnimations) ? widget.scaleDown : 1.0,
        duration: disableAnimations ? Duration.zero : AppDurations.press,
        curve: Curves.easeOutCubic,
        child: Material(
          color: Colors.transparent,
          borderRadius: widget.borderRadius,
          child: InkWell(
            onTap: _isInteractive ? _handleTap : null,
            onTapDown: _isInteractive ? _handleTapDown : null,
            onTapUp: _isInteractive ? _handleTapUp : null,
            onTapCancel: _isInteractive ? _handleTapCancel : null,
            borderRadius: widget.borderRadius,
            hoverColor: palette.ink.withValues(alpha: 0.03),
            focusColor: palette.brandTint,
            child: widget.child,
          ),
        ),
      ),
    );
  }
}

/// Single highest-emphasis dominant CTA (`palette.ctaFill`).
/// Disabled state uses solid fill + muted text (never opacity fade).
class PrimaryButton extends StatelessWidget {
  const PrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.minHeight = 56,
    this.isLoading = false,
    this.backgroundColor,
    this.foregroundColor,
    this.fullWidth = true,
    this.borderRadius = AppRadius.borderMd,
    this.elevated = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? leadingIcon;
  final String? trailingIcon;
  final double minHeight;
  final bool isLoading;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final bool fullWidth;
  final BorderRadius borderRadius;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final enabled = onPressed != null && !isLoading;
    final fill =
        enabled ? (backgroundColor ?? palette.ctaFill) : palette.disabledFill;
    final ink =
        enabled ? (foregroundColor ?? palette.ctaInk) : palette.disabledInk;

    final List<BoxShadow> buttonShadows = !enabled
        ? const []
        : (elevated
            ? palette.elevatedShadows
            : [
                BoxShadow(
                  color: fill.withValues(alpha: palette.isDark ? 0.12 : 0.09),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]);

    final content = AnimatedContainer(
      duration: disableAnimations ? Duration.zero : AppDurations.selection,
      curve: Curves.easeOutCubic,
      constraints: BoxConstraints(minHeight: minHeight),
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: borderRadius,
        boxShadow: buttonShadows,
      ),
      child: Row(
        mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isLoading) ...[
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                valueColor: AlwaysStoppedAnimation<Color>(ink),
              ),
            ),
            const SizedBox(width: 10),
          ] else if (leadingIcon != null) ...[
            PixelIcon(leadingIcon!, size: 19, color: ink),
            const SizedBox(width: 10),
          ],
          Flexible(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: AppTypography.button.copyWith(color: ink),
            ),
          ),
          if (!isLoading && trailingIcon != null) ...[
            const SizedBox(width: 10),
            PixelIcon(trailingIcon!, size: 19, color: ink),
          ],
        ],
      ),
    );

    return SpringButton(
      onPressed: enabled ? onPressed : null,
      enabled: enabled,
      borderRadius: borderRadius,
      child: content,
    );
  }
}

/// Secondary crisp surface button with refined hairline border.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.minHeight = 48,
    this.isLoading = false,
    this.fullWidth = true,
    this.borderColor,
    this.foregroundColor,
    this.backgroundColor,
    this.borderRadius = AppRadius.borderMd,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? leadingIcon;
  final String? trailingIcon;
  final double minHeight;
  final bool isLoading;
  final bool fullWidth;
  final Color? borderColor;
  final Color? foregroundColor;
  final Color? backgroundColor;
  final BorderRadius borderRadius;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final enabled = onPressed != null && !isLoading;
    final ink =
        enabled ? (foregroundColor ?? palette.ink) : palette.disabledInk;

    return SpringButton(
      onPressed: enabled ? onPressed : null,
      enabled: enabled,
      borderRadius: borderRadius,
      child: AnimatedContainer(
        duration: disableAnimations ? Duration.zero : AppDurations.selection,
        curve: Curves.easeOutCubic,
        constraints: BoxConstraints(minHeight: minHeight),
        width: fullWidth ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: enabled
              ? (backgroundColor ?? palette.surface)
              : palette.disabledFill,
          borderRadius: borderRadius,
          border: Border.all(
            color: enabled ? (borderColor ?? palette.lineStrong) : palette.line,
            width: palette.cardBorderWidth,
          ),
          boxShadow: enabled ? palette.cardShadows : const [],
        ),
        child: Row(
          mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isLoading) ...[
              SizedBox(
                width: 17,
                height: 17,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(ink),
                ),
              ),
              const SizedBox(width: 8),
            ] else if (leadingIcon != null) ...[
              PixelIcon(leadingIcon!, size: 18, color: ink),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: AppTypography.label.copyWith(
                  color: ink,
                  fontSize: 15,
                ),
              ),
            ),
            if (!isLoading && trailingIcon != null) ...[
              const SizedBox(width: 8),
              PixelIcon(trailingIcon!, size: 18, color: ink),
            ],
          ],
        ),
      ),
    );
  }
}

/// Minimal text-only ghost action button (supports destructive crimson variant).
class GhostButton extends StatelessWidget {
  const GhostButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.destructive = false,
    this.foregroundColor,
    this.minHeight = 48,
    this.fullWidth = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? leadingIcon;
  final String? trailingIcon;
  final bool destructive;
  final Color? foregroundColor;
  final double minHeight;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final enabled = onPressed != null;
    final Color color = !enabled
        ? palette.disabledInk
        : (foregroundColor ??
            (destructive ? palette.riskHigh : palette.inkSoft));

    return SpringButton(
      onPressed: onPressed,
      enabled: enabled,
      borderRadius: AppRadius.borderSm,
      child: Container(
        constraints: BoxConstraints(minHeight: minHeight),
        width: fullWidth ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: fullWidth ? MainAxisSize.max : MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (leadingIcon != null) ...[
              PixelIcon(leadingIcon!, size: 17, color: color),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: AppTypography.label.copyWith(
                  color: color,
                  fontSize: 14.5,
                ),
              ),
            ),
            if (trailingIcon != null) ...[
              const SizedBox(width: 6),
              PixelIcon(trailingIcon!, size: 17, color: color),
            ],
          ],
        ),
      ),
    );
  }
}
