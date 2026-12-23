import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/l10n/app_strings.dart';
import '../core/models/scam_models.dart';
import '../theme/app_tokens.dart';
import 'pixel_icon.dart';

/// Sculptural Maalam-inspired floating concentric-notched pill dock with 4
/// symmetrical flanking tabs (`Check`, `Messages`, `Learn`, `Settings`), a
/// spring-sliding active pill indicator, and a raised circular `Call Guard`
/// center orb with live / alert pulse rings.
class FloatingPillNav extends StatelessWidget {
  const FloatingPillNav({
    super.key,
    required this.currentIndex,
    required this.onSelected,
    required this.onCenterOrbTap,
    this.callGuardActive = false,
    this.callGuardAlert = false,
    this.messagesBadgeCount = 0,
    this.hapticsEnabled = true,
    this.language = AppLanguage.english,
  });

  /// Active tab among the 4 flanking tabs:
  /// 0 = Check, 1 = Messages, 2 = Learn, 3 = Settings
  final int currentIndex;
  final ValueChanged<int> onSelected;
  final VoidCallback onCenterOrbTap;
  final bool callGuardActive;
  final bool callGuardAlert;
  final int messagesBadgeCount;
  final bool hapticsEnabled;
  final AppLanguage language;

  static const double _pillHeight = 64.0;
  static const double _orbSize = 64.0;
  static const double _notchGap = 6.0;
  static const double _notchSeat = 10.0;
  static const double _notchRadius = _orbSize / 2 + _notchGap; // 38.0
  static const double _shoulderFillet = 6.0;
  static const double _orbTopProtrusion = _orbSize / 2 - _notchSeat; // 22.0
  static const double _dockHeight = _pillHeight + _orbTopProtrusion; // 86.0

  static const double _horizontalMargin = 14.0;
  static const double _bottomGap = 10.0;
  static const double _maxDockWidth = 520.0;
  static const double _pillInnerPad = 5.0;
  static const double _indicatorInset = 5.0;
  static const double _centerSlotWidth = 82.0;

  /// Total vertical space occupied by the floating notched pill dock plus the
  /// device's bottom safe-area inset (`bottomInset + 96.0`).
  static double dockReservedHeight(BuildContext context) {
    return MediaQuery.paddingOf(context).bottom + _bottomGap + _dockHeight;
  }

  /// Base extra bottom padding for a right-aligned [Scaffold.floatingActionButton]
  /// above the 64dp pill dock (`_bottomGap` 10 + `_pillHeight` 64 + 12dp gap
  /// minus Scaffold's built-in 16dp bottom FAB margin = 70.0).
  static const double fabExtraBottomOffset = 70.0;

  /// Exact bottom padding for a right-aligned [Scaffold.floatingActionButton]
  /// inside a tab body under `Scaffold(extendBody: true)`.
  /// Outer `Scaffold(extendBody: true)` injects the full measured dock height
  /// (`bottomInset + _bottomGap + _dockHeight`) into `MediaQuery.padding.bottom`.
  /// Subtracting `_orbTopProtrusion` (22dp) gives the exact right-side pill top,
  /// and subtracting 2dp (`16dp` Scaffold FAB margin - `14dp` breathing gap)
  /// places the FAB cleanly 14dp above the right pill edge on every phone.
  static double fabBottomOffset(BuildContext context) {
    final dockHeight = MediaQuery.paddingOf(context).bottom;
    return math.max(
      fabExtraBottomOffset,
      dockHeight - _orbTopProtrusion - 2.0,
    );
  }

  /// Scrollable bottom padding so content clears the floating notched pill
  /// dock comfortably without colliding (`bottomInset + 120.0` by default).
  static double bottomClearance(BuildContext context, {double extra = 24.0}) {
    return dockReservedHeight(context) + extra;
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final strings = AppStrings.of(language);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final safeIndex = currentIndex.clamp(0, 3);

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.25,
      child: Stack(
        alignment: Alignment.bottomCenter,
        clipBehavior: Clip.none,
        children: [
          // Soft bottom canvas fade scrim so scrolled content melts cleanly
          // behind the floating dock instead of hard-clipping.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: IgnorePointer(
              child: Container(
                height: bottomInset + _bottomGap + _pillHeight + 28,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.36, 0.74, 1.0],
                    colors: [
                      palette.canvas.withValues(alpha: 0.0),
                      palette.canvas.withValues(alpha: 0.52),
                      palette.canvas.withValues(alpha: 0.90),
                      palette.canvas.withValues(alpha: 0.98),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Floating concentric-notched dock + raised center Call Guard orb.
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.only(
                left: _horizontalMargin,
                right: _horizontalMargin,
                bottom: _bottomGap,
              ),
              child: Center(
                heightFactor: 1,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxDockWidth),
                  child: SizedBox(
                    width: double.infinity,
                    height: _dockHeight,
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final pillWidth = constraints.maxWidth;
                        final innerWidth = math.max(
                          4.0,
                          pillWidth - _pillInnerPad * 2,
                        );
                        final centerSlot = math.min(
                          _centerSlotWidth,
                          innerWidth * 0.36,
                        );
                        final tabWidth = math.max(
                          1.0,
                          (innerWidth - centerSlot) / 4,
                        );

                        final double indicatorLeft = switch (safeIndex) {
                          0 => _pillInnerPad,
                          1 => _pillInnerPad + tabWidth,
                          2 => _pillInnerPad + tabWidth * 2 + centerSlot,
                          _ => _pillInnerPad + tabWidth * 3 + centerSlot,
                        };

                        final borderColor = palette.id == AppThemeId.araw
                            ? palette.lineStrong
                            : palette.line;

                        return Stack(
                          clipBehavior: Clip.none,
                          children: [
                            // Sculptural notched pill deck.
                            Positioned(
                              top: _orbTopProtrusion,
                              left: 0,
                              right: 0,
                              height: _pillHeight,
                              child: Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  // Elevation shadow + surface fill.
                                  Positioned.fill(
                                    child: CustomPaint(
                                      painter: _NotchedPillSurfacePainter(
                                        fillColor: palette.surface,
                                        shadowColor: palette.isDark
                                            ? Colors.black.withValues(
                                                alpha: 0.72,
                                              )
                                            : palette.ink.withValues(
                                                alpha: 0.22,
                                              ),
                                        elevation: palette.isDark ? 14.0 : 10.0,
                                        notchRadius: _notchRadius,
                                        notchSeat: _notchSeat,
                                        shoulderFillet: _shoulderFillet,
                                      ),
                                    ),
                                  ),

                                  // Spring-sliding active indicator pill,
                                  // clipped cleanly to the notched silhouette
                                  // so transitions across the center never
                                  // intrude into the concentric orb channel.
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      child: ClipPath(
                                        clipper: _NotchedPillClipper(
                                          notchRadius: _notchRadius,
                                          notchSeat: _notchSeat,
                                          shoulderFillet: _shoulderFillet,
                                        ),
                                        child: Stack(
                                          children: [
                                            AnimatedPositioned(
                                              duration: disableAnimations
                                                  ? Duration.zero
                                                  : const Duration(
                                                      milliseconds: 260,
                                                    ),
                                              curve: Curves.easeOutCubic,
                                              left: indicatorLeft,
                                              top: _indicatorInset,
                                              bottom: _indicatorInset,
                                              width: tabWidth,
                                              child: AnimatedContainer(
                                                duration: disableAnimations
                                                    ? Duration.zero
                                                    : const Duration(
                                                        milliseconds: 200,
                                                      ),
                                                curve: Curves.easeOutCubic,
                                                decoration: BoxDecoration(
                                                  color: palette.ctaFill,
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                    (_pillHeight -
                                                            _indicatorInset *
                                                                2) /
                                                        2,
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),

                                  // Crisp hairline border around the notched silhouette.
                                  Positioned.fill(
                                    child: IgnorePointer(
                                      child: CustomPaint(
                                        painter: _NotchedPillBorderPainter(
                                          borderColor: borderColor,
                                          strokeWidth: palette.cardBorderWidth,
                                          notchRadius: _notchRadius,
                                          notchSeat: _notchSeat,
                                          shoulderFillet: _shoulderFillet,
                                        ),
                                      ),
                                    ),
                                  ),

                                  // 2 + [CENTER NOTCH] + 2 flanking tabs.
                                  Positioned.fill(
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: _pillInnerPad,
                                      ),
                                      child: Row(
                                        children: [
                                          SizedBox(
                                            width: tabWidth,
                                            height: _pillHeight,
                                            child: _NavTabSlot(
                                              label: strings.tabCheck,
                                              iconName: 'shield-check',
                                              selected: safeIndex == 0,
                                              hapticsEnabled: hapticsEnabled,
                                              onTap: () => onSelected(0),
                                            ),
                                          ),
                                          SizedBox(
                                            width: tabWidth,
                                            height: _pillHeight,
                                            child: _NavTabSlot(
                                              label: strings.tabMessages,
                                              iconName: 'message-square',
                                              selected: safeIndex == 1,
                                              badgeCount: messagesBadgeCount,
                                              hapticsEnabled: hapticsEnabled,
                                              onTap: () => onSelected(1),
                                            ),
                                          ),
                                          SizedBox(width: centerSlot),
                                          SizedBox(
                                            width: tabWidth,
                                            height: _pillHeight,
                                            child: _NavTabSlot(
                                              label: strings.tabLearn,
                                              iconName: 'book-open',
                                              selected: safeIndex == 2,
                                              hapticsEnabled: hapticsEnabled,
                                              onTap: () => onSelected(2),
                                            ),
                                          ),
                                          SizedBox(
                                            width: tabWidth,
                                            height: _pillHeight,
                                            child: _NavTabSlot(
                                              label: strings.tabSettings,
                                              iconName: 'settings',
                                              selected: safeIndex == 3,
                                              hapticsEnabled: hapticsEnabled,
                                              onTap: () => onSelected(3),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Raised circular Call Guard center orb seated
                            // concentrically inside the top notch.
                            Positioned(
                              top: 0,
                              left: (pillWidth - _orbSize) / 2,
                              width: _orbSize,
                              height: _orbSize,
                              child: _CenterCallGuardOrb(
                                size: _orbSize,
                                active: callGuardActive,
                                alert: callGuardAlert,
                                hapticsEnabled: hapticsEnabled,
                                language: language,
                                onTap: onCenterOrbTap,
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
          ),
        ],
      ),
    );
  }
}

/// Flanking tab slot inside the floating pill with press scale (`0.94`),
/// selection icon hop (`1.1 -> 1.0`), smooth color inversion onto the sliding
/// pill, and optional crimson alert badge dot.
class _NavTabSlot extends StatefulWidget {
  const _NavTabSlot({
    required this.label,
    required this.iconName,
    required this.selected,
    required this.onTap,
    required this.hapticsEnabled,
    this.badgeCount = 0,
  });

  final String label;
  final String iconName;
  final bool selected;
  final VoidCallback onTap;
  final bool hapticsEnabled;
  final int badgeCount;

  @override
  State<_NavTabSlot> createState() => _NavTabSlotState();
}

class _NavTabSlotState extends State<_NavTabSlot> {
  bool _pressed = false;
  bool _hopping = false;
  Timer? _hopTimer;

  @override
  void didUpdateWidget(covariant _NavTabSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.selected && widget.selected) {
      _triggerIconHop();
    }
  }

  void _triggerIconHop() {
    _hopTimer?.cancel();
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) return;
    setState(() => _hopping = true);
    _hopTimer = Timer(const Duration(milliseconds: 115), () {
      if (mounted) {
        setState(() => _hopping = false);
      }
    });
  }

  @override
  void dispose() {
    _hopTimer?.cancel();
    super.dispose();
  }

  void _handleTap() {
    if (!widget.selected) {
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
    final targetColor = widget.selected ? palette.ctaInk : palette.muted;
    final badgeRingColor = widget.selected ? palette.ctaFill : palette.surface;
    final semanticLabel = widget.badgeCount > 0
        ? '${widget.label}, ${widget.badgeCount} alerts'
        : widget.label;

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
          borderRadius: AppRadius.borderPill,
          child: InkWell(
            borderRadius: AppRadius.borderPill,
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
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(end: targetColor),
                duration: disableAnimations
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                builder: (context, animatedColor, _) {
                  final inkColor = animatedColor ?? targetColor;
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          AnimatedScale(
                            scale: (_hopping && !disableAnimations) ? 1.10 : 1.0,
                            duration: disableAnimations
                                ? Duration.zero
                                : Duration(milliseconds: _hopping ? 110 : 180),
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
                              top: -3,
                              child: Container(
                                width: 8.5,
                                height: 8.5,
                                decoration: BoxDecoration(
                                  color: palette.riskHigh,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: badgeRingColor,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          widget.label,
                          maxLines: 1,
                          softWrap: false,
                          style: AppTypography.label.copyWith(
                            fontSize: 10.5,
                            height: 1.15,
                            letterSpacing: -0.1,
                            fontWeight: widget.selected
                                ? FontWeight.w700
                                : FontWeight.w500,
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

/// Raised circular center orb for Video Call Deepfake Shield (`Call Guard`),
/// featuring idle / live / deepfake-alert visual states, behind-orb expanding
/// [_PulseRing], tactile `0.93` press spring, and haptic detent.
class _CenterCallGuardOrb extends StatefulWidget {
  const _CenterCallGuardOrb({
    required this.size,
    required this.active,
    required this.alert,
    required this.hapticsEnabled,
    required this.language,
    required this.onTap,
  });

  final double size;
  final bool active;
  final bool alert;
  final bool hapticsEnabled;
  final AppLanguage language;
  final VoidCallback onTap;

  @override
  State<_CenterCallGuardOrb> createState() => _CenterCallGuardOrbState();
}

class _CenterCallGuardOrbState extends State<_CenterCallGuardOrb> {
  bool _pressed = false;

  void _handleTap() {
    if (widget.hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final isTaglish = widget.language == AppLanguage.taglish;

    final Color orbColor;
    final String iconName;
    final String shortLabel;
    final String semanticLabel;

    if (widget.alert) {
      orbColor = palette.riskHigh;
      iconName = 'shield-alert';
      shortLabel = 'Alert';
      semanticLabel = isTaglish
          ? 'Call Guard — May senyales ng deepfake'
          : 'Call Guard — Deepfake alert';
    } else if (widget.active) {
      orbColor = palette.id == AppThemeId.sage
          ? const Color(0xFF0E875B)
          : palette.riskLow;
      iconName = 'video';
      shortLabel = 'Live';
      semanticLabel =
          isTaglish ? 'Call Guard — Aktibo' : 'Call Guard — Active';
    } else {
      orbColor = palette.brand;
      iconName = 'video';
      shortLabel = 'Call';
      semanticLabel = 'Call Guard';
    }

    // Ensure WCAG AA+ foreground contrast on bright dark-mode accents as well
    // as deeper light/warm/high-contrast fills.
    final Color foregroundInk =
        orbColor.computeLuminance() > 0.28 ? palette.ctaInk : Colors.white;

    final bool pulsing = widget.alert || widget.active;

    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          if (pulsing)
            Positioned.fill(
              child: _PulseRing(
                color: orbColor,
                active: pulsing,
                period: widget.alert
                    ? const Duration(milliseconds: 1150)
                    : const Duration(milliseconds: 2200),
                maxScale: widget.alert ? 1.42 : 1.32,
                startOpacity: widget.alert ? 0.58 : 0.46,
              ),
            ),
          AnimatedScale(
            scale: (_pressed && !disableAnimations) ? 0.93 : 1.0,
            duration: disableAnimations ? Duration.zero : AppDurations.press,
            curve: Curves.easeOutCubic,
            child: AnimatedContainer(
              duration: disableAnimations
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              width: widget.size,
              height: widget.size,
              decoration: BoxDecoration(
                color: orbColor,
                shape: BoxShape.circle,
                border: Border.all(
                  color: palette.surface,
                  width: 2.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: orbColor.withValues(
                      alpha: palette.isDark ? 0.34 : 0.28,
                    ),
                    blurRadius: 16,
                    offset: const Offset(0, 6),
                  ),
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: palette.isDark ? 0.42 : 0.14,
                    ),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Material(
                color: Colors.transparent,
                shape: const CircleBorder(),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  customBorder: const CircleBorder(),
                  splashColor: foregroundInk.withValues(alpha: 0.16),
                  highlightColor: foregroundInk.withValues(alpha: 0.08),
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
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedSwitcher(
                          duration: disableAnimations
                              ? Duration.zero
                              : const Duration(milliseconds: 180),
                          switchInCurve: Curves.easeOutBack,
                          switchOutCurve: Curves.easeIn,
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                            opacity: animation,
                            child: ScaleTransition(
                              scale: Tween<double>(begin: 0.82, end: 1.0)
                                  .animate(animation),
                              child: child,
                            ),
                          ),
                          child: PixelIcon(
                            iconName,
                            key: ValueKey<String>(iconName),
                            size: 22,
                            color: foregroundInk,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              shortLabel,
                              maxLines: 1,
                              softWrap: false,
                              style: AppTypography.label.copyWith(
                                fontSize: 10,
                                height: 1.1,
                                letterSpacing: 0.1,
                                fontWeight: FontWeight.w700,
                                color: foregroundInk,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Expanding, fading concentric ring drawn behind the center orb to signal
/// live Video Call Guard monitoring or a deepfake alert. Stops immediately
/// when inactive or when system reduced-motion is enabled.
class _PulseRing extends StatefulWidget {
  const _PulseRing({
    required this.color,
    required this.active,
    required this.period,
    required this.maxScale,
    required this.startOpacity,
  });

  final Color color;
  final bool active;
  final Duration period;
  final double maxScale;
  final double startOpacity;

  @override
  State<_PulseRing> createState() => _PulseRingState();
}

class _PulseRingState extends State<_PulseRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.period,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  @override
  void didUpdateWidget(covariant _PulseRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.period != widget.period) {
      _controller.duration = widget.period;
      if (_controller.isAnimating) {
        _controller
          ..reset()
          ..repeat();
      }
    }
    _syncAnimation();
  }

  void _syncAnimation() {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final shouldRun = widget.active && !reduceMotion;
    if (shouldRun) {
      if (!_controller.isAnimating) {
        _controller.repeat();
      }
    } else if (_controller.isAnimating || _controller.value != 0.0) {
      _controller
        ..stop()
        ..value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active || MediaQuery.disableAnimationsOf(context)) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = Curves.easeOutQuad.transform(_controller.value);
          final scale = 1.0 + (widget.maxScale - 1.0) * t;
          final opacity = (widget.startOpacity * (1.0 - t)).clamp(0.0, 1.0);
          return Transform.scale(
            scale: scale,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color.withValues(alpha: opacity),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Builds the exact C1-continuous stadium pill path with a concentric circular
/// top notch wrapping smoothly around the raised center orb.
Path _buildNotchedPillPath(
  Size size, {
  required double notchRadius,
  required double notchSeat,
  required double shoulderFillet,
}) {
  final w = size.width;
  final h = size.height;
  if (w <= 0 || h <= 0) return Path();

  final corner = math.min(h / 2, w / 2);
  final cx = w / 2;
  final maxSpan = cx - corner - 2.0;

  // Fallback to a pure stadium pill on pathologically narrow containers.
  if (maxSpan <= 14.0) {
    return Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          Radius.circular(corner),
        ),
      );
  }

  final r = math.min(notchRadius, math.max(notchSeat + 4.0, maxSpan));
  double computeDx(double fillet) {
    final sum = r + fillet;
    final diff = notchSeat - fillet;
    return math.sqrt(math.max(1.0, sum * sum - diff * diff));
  }

  var f = shoulderFillet;
  var dx = computeDx(f);
  if (dx > maxSpan) {
    f = 0.0;
    dx = computeDx(0.0);
  }

  final path = Path()..moveTo(corner, 0);

  if (f > 0.01) {
    final alpha = math.atan2(notchSeat - f, dx);
    path.lineTo(cx - dx, 0);
    // Left smooth shoulder fillet into the concentric notch.
    path.arcTo(
      Rect.fromCircle(center: Offset(cx - dx, f), radius: f),
      -math.pi / 2,
      math.pi / 2 + alpha,
      false,
    );
    // Concentric circular notch wrapping past the orb's horizontal equator.
    path.arcTo(
      Rect.fromCircle(center: Offset(cx, notchSeat), radius: r),
      math.pi + alpha,
      -(math.pi + 2 * alpha),
      false,
    );
    // Right smooth shoulder fillet back onto the top flat edge.
    path.arcTo(
      Rect.fromCircle(center: Offset(cx + dx, f), radius: f),
      math.pi - alpha,
      math.pi / 2 + alpha,
      false,
    );
  } else {
    final entry = math.asin((notchSeat / r).clamp(-1.0, 1.0));
    path.lineTo(cx - dx, 0);
    path.arcTo(
      Rect.fromCircle(center: Offset(cx, notchSeat), radius: r),
      math.pi + entry,
      -(math.pi + 2 * entry),
      false,
    );
  }

  path.lineTo(w - corner, 0);
  path.arcTo(
    Rect.fromCircle(center: Offset(w - corner, corner), radius: corner),
    -math.pi / 2,
    math.pi,
    false,
  );
  path.lineTo(corner, h);
  path.arcTo(
    Rect.fromCircle(center: Offset(corner, corner), radius: corner),
    math.pi / 2,
    math.pi,
    false,
  );
  path.close();

  return path;
}

class _NotchedPillSurfacePainter extends CustomPainter {
  const _NotchedPillSurfacePainter({
    required this.fillColor,
    required this.shadowColor,
    required this.elevation,
    required this.notchRadius,
    required this.notchSeat,
    required this.shoulderFillet,
  });

  final Color fillColor;
  final Color shadowColor;
  final double elevation;
  final double notchRadius;
  final double notchSeat;
  final double shoulderFillet;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildNotchedPillPath(
      size,
      notchRadius: notchRadius,
      notchSeat: notchSeat,
      shoulderFillet: shoulderFillet,
    );

    canvas.drawShadow(
      path.shift(const Offset(0, 2)),
      shadowColor,
      elevation,
      false,
    );

    final fillPaint = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill
      ..isAntiAlias = true;
    canvas.drawPath(path, fillPaint);
  }

  @override
  bool shouldRepaint(covariant _NotchedPillSurfacePainter oldDelegate) {
    return fillColor != oldDelegate.fillColor ||
        shadowColor != oldDelegate.shadowColor ||
        elevation != oldDelegate.elevation ||
        notchRadius != oldDelegate.notchRadius ||
        notchSeat != oldDelegate.notchSeat ||
        shoulderFillet != oldDelegate.shoulderFillet;
  }
}

class _NotchedPillBorderPainter extends CustomPainter {
  const _NotchedPillBorderPainter({
    required this.borderColor,
    required this.strokeWidth,
    required this.notchRadius,
    required this.notchSeat,
    required this.shoulderFillet,
  });

  final Color borderColor;
  final double strokeWidth;
  final double notchRadius;
  final double notchSeat;
  final double shoulderFillet;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _buildNotchedPillPath(
      size,
      notchRadius: notchRadius,
      notchSeat: notchSeat,
      shoulderFillet: shoulderFillet,
    );
    final strokePaint = Paint()
      ..color = borderColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _NotchedPillBorderPainter oldDelegate) {
    return borderColor != oldDelegate.borderColor ||
        strokeWidth != oldDelegate.strokeWidth ||
        notchRadius != oldDelegate.notchRadius ||
        notchSeat != oldDelegate.notchSeat ||
        shoulderFillet != oldDelegate.shoulderFillet;
  }
}

class _NotchedPillClipper extends CustomClipper<Path> {
  const _NotchedPillClipper({
    required this.notchRadius,
    required this.notchSeat,
    required this.shoulderFillet,
  });

  final double notchRadius;
  final double notchSeat;
  final double shoulderFillet;

  @override
  Path getClip(Size size) {
    return _buildNotchedPillPath(
      size,
      notchRadius: notchRadius,
      notchSeat: notchSeat,
      shoulderFillet: shoulderFillet,
    );
  }

  @override
  bool shouldReclip(covariant _NotchedPillClipper oldClipper) {
    return notchRadius != oldClipper.notchRadius ||
        notchSeat != oldClipper.notchSeat ||
        shoulderFillet != oldClipper.shoulderFillet;
  }
}
