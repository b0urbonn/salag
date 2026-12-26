import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/scam_models.dart';
import '../core/pro/pro_entitlement.dart';
import '../theme/app_tokens.dart';
import 'pixel_icon.dart';

/// Alias for Guardia's flat, edge-to-edge 5-tab bottom navigation bar.
typedef GuardiaBottomNav = FloatingPillNav;

/// Clean, flat, edge-to-edge 5-destination bottom navigation bar:
/// `Home` · `Scam Check` · `Deepfake` · `SMS` · `Calls` (`Tawag` in Taglish).
/// All 5 tabs share identical proportions: crisp hairline top border,
/// `52×30` tinted active icon capsules, and `10.5px` labels, with subtle
/// live/alert status dots on `Deepfake` and `SMS`.
class FloatingPillNav extends StatelessWidget {
  const FloatingPillNav({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    this.onCenterOrbTap,
    this.callGuardActive = false,
    this.callGuardAlert = false,
    this.messagesBadgeCount = 0,
    this.hapticsEnabled = true,
    this.language = AppLanguage.english,
  });

  /// Active tab index (`0..4`):
  /// 0 = Home, 1 = Scam Check, 2 = Deepfake, 3 = SMS, 4 = CallBlock
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback? onCenterOrbTap;
  final bool callGuardActive;
  final bool callGuardAlert;
  final int messagesBadgeCount;
  final bool hapticsEnabled;
  final AppLanguage language;

  static const double _barHeight = 64.0;

  /// Zero protrusion — all 5 tabs sit completely flush and level.
  static const double centerFabProtrusion = 0.0;

  /// Total vertical space occupied by the flat docked bar plus bottom inset.
  static double dockReservedHeight(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return _barHeight + math.max(bottomInset, 6.0);
  }

  /// Extra bottom padding for a [Scaffold.floatingActionButton].
  /// Because the root [Scaffold] uses `extendBody: false`, Flutter places FABs
  /// cleanly 16dp above the docked bar automatically.
  static const double fabExtraBottomOffset = 0.0;

  static double fabBottomOffset(BuildContext context) => 0.0;

  /// Comfortable bottom scroll padding above the docked bar.
  static double bottomClearance(BuildContext context, {double extra = 24.0}) {
    return extra;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isTaglish = language == AppLanguage.taglish;
    final safeIndex = currentIndex.clamp(0, 4);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final double barBottomPad = math.max(bottomInset, 6.0);

    final Color topBorderColor =
        palette.id == AppThemeId.araw ? palette.lineStrong : palette.line;
    final double topBorderWidth = palette.id == AppThemeId.araw ? 1.25 : 0.75;

    final String deepfakeLabel;
    final String deepfakeSemanticLabel;
    if (callGuardAlert) {
      deepfakeLabel = isTaglish ? 'Babala' : 'Alert';
      deepfakeSemanticLabel = isTaglish
          ? 'Call Guard — May senyales ng deepfake'
          : 'Call Guard — Deepfake alert';
    } else if (callGuardActive) {
      deepfakeLabel = 'Live';
      deepfakeSemanticLabel =
          isTaglish ? 'Call Guard — Aktibo' : 'Call Guard — Active';
    } else {
      deepfakeLabel = 'Deepfake';
      deepfakeSemanticLabel = 'Call Guard';
    }

    final bool deepfakeHighlighted =
        safeIndex == 2 || callGuardActive || callGuardAlert;

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: palette.surface,
          border: Border(
            top: BorderSide(
              color: topBorderColor,
              width: topBorderWidth,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: palette.isDark
                  ? Colors.black.withValues(alpha: 0.34)
                  : palette.ink.withValues(alpha: 0.06),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(4, 6, 4, barBottomPad),
          child: SizedBox(
            height: _barHeight - 6,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: _UniformTabSlot(
                    label: 'Home',
                    iconName: 'home',
                    selected: safeIndex == 0,
                    hapticsEnabled: hapticsEnabled,
                    onTap: () => onSelected(0),
                  ),
                ),
                Expanded(
                  child: _UniformTabSlot(
                    label: 'Scam Check',
                    iconName: 'cpu-ai',
                    selected: safeIndex == 1,
                    hapticsEnabled: hapticsEnabled,
                    onTap: () => onSelected(1),
                  ),
                ),
                Expanded(
                  child: ListenableBuilder(
                    listenable: ProEntitlement.instance,
                    builder: (context, _) => _UniformTabSlot(
                      label: deepfakeLabel,
                      semanticLabelOverride: deepfakeSemanticLabel,
                      iconName:
                          callGuardAlert ? 'shield-alert' : 'scan-face',
                      showLock:
                          ProEntitlement.instance.deepfakeQuotaExhausted,
                      selected: deepfakeHighlighted,
                      accentColorOverride: callGuardAlert
                          ? palette.riskHigh
                          : (callGuardActive ? palette.riskLow : null),
                      accentTintOverride: callGuardAlert
                          ? palette.riskHighTint
                          : (callGuardActive ? palette.riskLowTint : null),
                      liveDotColor: callGuardAlert
                          ? palette.riskHigh
                          : (callGuardActive ? palette.riskLow : null),
                      pulsingDot: callGuardActive || callGuardAlert,
                      hapticsEnabled: hapticsEnabled,
                      allowRetap: true,
                      onTap: () {
                        onSelected(2);
                        onCenterOrbTap?.call();
                      },
                    ),
                  ),
                ),
                Expanded(
                  child: _UniformTabSlot(
                    label: 'SMS',
                    iconName: 'message-square',
                    selected: safeIndex == 3,
                    badgeCount: messagesBadgeCount,
                    hapticsEnabled: hapticsEnabled,
                    onTap: () => onSelected(3),
                  ),
                ),
                Expanded(
                  child: _UniformTabSlot(
                    label: isTaglish ? 'Tawag' : 'Calls',
                    iconName: 'phone-off',
                    selected: safeIndex == 4,
                    hapticsEnabled: hapticsEnabled,
                    onTap: () => onSelected(4),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Uniform docked tab cell: `52×30` rounded-15 tinted active icon capsule +
/// crisp `10.5px` semi-bold label, press spring, and optional alert/live dot.
class _UniformTabSlot extends StatefulWidget {
  const _UniformTabSlot({
    required this.label,
    required this.iconName,
    required this.selected,
    required this.onTap,
    required this.hapticsEnabled,
    this.badgeCount = 0,
    this.semanticLabelOverride,
    this.accentColorOverride,
    this.accentTintOverride,
    this.liveDotColor,
    this.pulsingDot = false,
    this.allowRetap = false,
    this.showLock = false,
  });

  final String label;
  final String iconName;
  final bool selected;
  final VoidCallback onTap;
  final bool hapticsEnabled;
  final int badgeCount;
  final String? semanticLabelOverride;
  final Color? accentColorOverride;
  final Color? accentTintOverride;
  final Color? liveDotColor;
  final bool pulsingDot;
  final bool allowRetap;
  final bool showLock;

  @override
  State<_UniformTabSlot> createState() => _UniformTabSlotState();
}

class _UniformTabSlotState extends State<_UniformTabSlot> {
  bool _pressed = false;
  bool _hopping = false;
  Timer? _hopTimer;

  @override
  void didUpdateWidget(covariant _UniformTabSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.selected && widget.selected) {
      _triggerIconHop();
    }
  }

  void _triggerIconHop() {
    _hopTimer?.cancel();
    if (!mounted || MediaQuery.disableAnimationsOf(context)) return;
    setState(() => _hopping = true);
    _hopTimer = Timer(const Duration(milliseconds: 110), () {
      if (mounted) setState(() => _hopping = false);
    });
  }

  @override
  void dispose() {
    _hopTimer?.cancel();
    super.dispose();
  }

  void _handleTap() {
    if (!widget.selected || widget.allowRetap) {
      if (widget.hapticsEnabled) {
        HapticFeedback.selectionClick();
      }
      widget.onTap();
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final Color activeColor = widget.accentColorOverride ?? palette.brand;
    final Color activePillFill = widget.accentTintOverride ??
        palette.brand.withValues(alpha: palette.isDark ? 0.20 : 0.12);
    final Color targetColor = widget.selected ? activeColor : palette.muted;

    final String semanticLabel = widget.semanticLabelOverride ??
        (widget.badgeCount > 0
            ? '${widget.label}, ${widget.badgeCount} alerts'
            : widget.label);

    return Semantics(
      button: true,
      selected: widget.selected,
      label: semanticLabel,
      excludeSemantics: true,
      child: AnimatedScale(
        scale: (_pressed && !disableAnimations) ? 0.94 : 1.0,
        duration: disableAnimations ? Duration.zero : AppDurations.press,
        curve: Curves.easeOutCubic,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: AppRadius.borderMd,
            splashColor: Colors.transparent,
            highlightColor: palette.ink.withValues(alpha: 0.04),
            onTap: _handleTap,
            onTapDown: (_) {
              if (!_pressed) setState(() => _pressed = true);
            },
            onTapUp: (_) {
              if (_pressed) setState(() => _pressed = false);
            },
            onTapCancel: () {
              if (_pressed) setState(() => _pressed = false);
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: targetColor),
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                builder: (context, animatedColor, _) {
                  final inkColor = animatedColor ?? targetColor;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      AnimatedContainer(
                        duration: disableAnimations
                            ? Duration.zero
                            : const Duration(milliseconds: 190),
                        curve: Curves.easeOutCubic,
                        width: 52,
                        height: 30,
                        decoration: BoxDecoration(
                          color: widget.selected
                              ? activePillFill
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        alignment: Alignment.center,
                        child: Stack(
                          clipBehavior: Clip.none,
                          alignment: Alignment.center,
                          children: [
                            AnimatedScale(
                              scale:
                                  (_hopping && !disableAnimations) ? 1.08 : 1.0,
                              duration: disableAnimations
                                  ? Duration.zero
                                  : Duration(
                                      milliseconds: _hopping ? 105 : 170,
                                    ),
                              curve: _hopping
                                  ? Curves.easeOutCubic
                                  : Curves.easeOutBack,
                              child: PixelIcon(
                                widget.iconName,
                                size: 20,
                                color: inkColor,
                              ),
                            ),
                            if (widget.badgeCount > 0)
                              Positioned(
                                right: -4,
                                top: -2,
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: palette.riskHigh,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: widget.selected
                                          ? palette.brandTint
                                          : palette.surface,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              )
                            else if (widget.liveDotColor != null)
                              Positioned(
                                right: -5,
                                top: -3,
                                child: _LiveStatusDot(
                                  color: widget.liveDotColor!,
                                  ringColor: widget.selected
                                      ? activePillFill
                                      : palette.surface,
                                  pulsing: widget.pulsingDot,
                                ),
                              ),
                            if (widget.showLock)
                              Positioned(
                                right: 3,
                                bottom: 1,
                                child: Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: widget.selected
                                        ? palette.surface
                                        : palette.canvas,
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: PixelIcon(
                                    'lock',
                                    size: 7,
                                    color: palette.muted,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 3),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          widget.label,
                          maxLines: 1,
                          softWrap: false,
                          style: AppTypography.label.copyWith(
                            fontSize: 10.5,
                            height: 1.15,
                            letterSpacing: -0.05,
                            fontWeight: FontWeight.w600,
                            color: inkColor,
                          ),
                        ),
                      ),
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

class _LiveStatusDot extends StatefulWidget {
  const _LiveStatusDot({
    required this.color,
    required this.ringColor,
    required this.pulsing,
  });

  final Color color;
  final Color ringColor;
  final bool pulsing;

  @override
  State<_LiveStatusDot> createState() => _LiveStatusDotState();
}

class _LiveStatusDotState extends State<_LiveStatusDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _LiveStatusDot oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (widget.pulsing && !reduced) {
      if (!_controller.isAnimating) {
        _controller.repeat(reverse: true);
      }
    } else if (_controller.isAnimating) {
      _controller
        ..stop()
        ..value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final alpha = 0.55 + _controller.value * 0.45;
        return Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: widget.color.withValues(alpha: alpha),
            shape: BoxShape.circle,
            border: Border.all(
              color: widget.ringColor,
              width: 1.5,
            ),
          ),
        );
      },
    );
  }
}
