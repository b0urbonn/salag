// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_tokens.dart';
import 'pixel_icon.dart';

/// Tactile press-scale wrapper (`0.98` over `120ms` + light haptic feedback).
class SpringButton extends StatefulWidget {
  const SpringButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.enabled = true,
    this.borderRadius = AppRadius.borderMd,
    this.semanticLabel,
    this.haptic = true,
  });

  final Widget child;
  final VoidCallback? onPressed;
  final bool enabled;
  final BorderRadius borderRadius;
  final String? semanticLabel;
  final bool haptic;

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
        scale: (_pressed && !disableAnimations) ? 0.97 : 1.0,
        duration: AppDurations.press,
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

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final enabled = onPressed != null && !isLoading;
    final fill =
        enabled ? (backgroundColor ?? palette.ctaFill) : palette.disabledFill;
    final ink =
        enabled ? (foregroundColor ?? palette.ctaInk) : palette.disabledInk;

    final content = AnimatedContainer(
      duration: AppDurations.selection,
      curve: Curves.easeOutCubic,
      constraints: BoxConstraints(minHeight: minHeight),
      width: fullWidth ? double.infinity : null,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: AppRadius.borderMd,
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
      borderRadius: AppRadius.borderMd,
      child: content,
    );
  }
}

/// Secondary crisp surface button with hairline border.
class SecondaryButton extends StatelessWidget {
  const SecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.leadingIcon,
    this.trailingIcon,
    this.minHeight = 48,
    this.fullWidth = true,
    this.borderColor,
    this.foregroundColor,
    this.backgroundColor,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? leadingIcon;
  final String? trailingIcon;
  final double minHeight;
  final bool fullWidth;
  final Color? borderColor;
  final Color? foregroundColor;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final enabled = onPressed != null;
    final ink =
        enabled ? (foregroundColor ?? palette.ink) : palette.disabledInk;

    return SpringButton(
      onPressed: onPressed,
      enabled: enabled,
      borderRadius: AppRadius.borderMd,
      child: AnimatedContainer(
        duration: AppDurations.selection,
        curve: Curves.easeOutCubic,
        constraints: BoxConstraints(minHeight: minHeight),
        width: fullWidth ? double.infinity : null,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: enabled ? (backgroundColor ?? palette.surface) : palette.tint,
          borderRadius: AppRadius.borderMd,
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
            if (leadingIcon != null) ...[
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
            if (trailingIcon != null) ...[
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
    this.destructive = false,
    this.minHeight = 48,
    this.fullWidth = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? leadingIcon;
  final bool destructive;
  final double minHeight;
  final bool fullWidth;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = destructive ? palette.riskHigh : palette.muted;
    return SpringButton(
      onPressed: onPressed,
      enabled: onPressed != null,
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
          ],
        ),
      ),
    );
  }
}
