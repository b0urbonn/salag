import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/pro/pro_entitlement.dart';
import '../theme/app_tokens.dart';
import '../widgets/face_region_overlay.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/segmented_risk_meter.dart';
import '../widgets/spring_button.dart';
import '../widgets/surface_card.dart';
import 'pro_paywall_screen.dart';

/// Dedicated on-device Video Call Deepfake Guard screen.
///
/// Follows a calm, single-focus detection layout:
/// - Clean minimal top bar (`Back` + `GuardiaLogo` + `"Video Call Guard"` + `History`)
/// - Unmistakable `188px` circular `Start Call Guard` detection orb on an airy
///   radar backdrop, plain-language explanation, and inline quick links
/// - Full-width hairline floating-button toggle row (`Switch.adaptive` + `ⓘ` primer)
/// - Open-canvas local `Recent Call & Photo Scans` history + interactive 4-step
///   `Quick Live Caller Tests` checklist
/// - Transitions smoothly into a live/photo forensic console powered by
///   [GuardiaVerdictHeader], [FaceRegionOverlay], [SegmentedRiskMeter], and
///   [BentoMetricStrip] when active.
class CallGuardScreen extends StatefulWidget {
  const CallGuardScreen({
    super.key,
    required this.settings,
    required this.androidBridge,
    this.initialStatus,
    this.initialUpdate,
    this.onRunningStateChanged,
    this.callGuardHistory = const [],
    this.onOpenHistory,
    this.onPhotoScanCompleted,
    this.onDeleteCallGuardEntry,
    this.showBackButton = true,
    this.onOpenSettings,
  });

  final AppSettings settings;
  final AndroidBridge androidBridge;
  final CallGuardStatus? initialStatus;
  final CallGuardUpdate? initialUpdate;
  final ValueChanged<bool>? onRunningStateChanged;
  final List<CallGuardHistoryEntry> callGuardHistory;
  final VoidCallback? onOpenHistory;
  final ValueChanged<CallGuardUpdate>? onPhotoScanCompleted;
  final ValueChanged<CallGuardHistoryEntry>? onDeleteCallGuardEntry;
  final bool showBackButton;
  final VoidCallback? onOpenSettings;

  @override
  State<CallGuardScreen> createState() => _CallGuardScreenState();
}

class _CallGuardScreenState extends State<CallGuardScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late CallGuardStatus _status;
  CallGuardUpdate? _latestUpdate;
  StreamSubscription<CallGuardUpdate>? _updateSubscription;
  late final AnimationController _orbPulseController;
  final GlobalKey _challengeSectionKey = GlobalKey();

  bool _isOneShotResult = false;
  bool _isTogglingGuard = false;
  bool _isScanningImage = false;
  bool _isRequestingOverlay = false;
  final Set<int> _checkedChallengeSteps = <int>{};

  bool get _isTaglish => widget.settings.language == AppLanguage.taglish;
  bool get _isRunning => _status.isRunning;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _status = widget.initialStatus ?? const CallGuardStatus();
    _latestUpdate = widget.initialUpdate;
    _orbPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _updateSubscription =
        widget.androidBridge.callGuardEventStream.listen(_handleStreamUpdate);
    unawaited(_refreshStatus());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncOrbAnimation();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshStatus());
    }
  }

  void _syncOrbAnimation() {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final showIdleOrb =
        !_isRunning && !(_isOneShotResult && _latestUpdate != null);
    if (showIdleOrb && !disableAnimations) {
      if (!_orbPulseController.isAnimating) {
        _orbPulseController.repeat();
      }
    } else if (_orbPulseController.isAnimating ||
        _orbPulseController.value != 0.0) {
      _orbPulseController
        ..stop()
        ..value = 0.0;
    }
  }

  Future<void> _refreshStatus() async {
    final status = await widget.androidBridge.getCallGuardStatus();
    if (!mounted) return;
    setState(() {
      _status = status;
      if (!status.isRunning && !_isOneShotResult) {
        _latestUpdate = null;
      }
    });
    _syncOrbAnimation();
  }

  void _handleStreamUpdate(CallGuardUpdate update) {
    if (!mounted) return;
    setState(() {
      _isOneShotResult = false;
      _status = CallGuardStatus(
        isRunning: update.isRunning,
        hasOverlayPermission: _status.hasOverlayPermission,
        modelReady: _status.modelReady,
      );
      if (!update.isRunning && update.verdict == 'idle') {
        _latestUpdate = null;
      } else {
        _latestUpdate = update;
      }
    });
    _syncOrbAnimation();
  }

  Future<void> _handleToggleCallGuard() async {
    if (_isTogglingGuard) return;
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
    setState(() => _isTogglingGuard = true);
    try {
      if (_isRunning) {
        await widget.androidBridge.stopCallGuard();
        if (!mounted) return;
        setState(() {
          _status = CallGuardStatus(
            isRunning: false,
            hasOverlayPermission: _status.hasOverlayPermission,
            modelReady: _status.modelReady,
          );
          _isOneShotResult = false;
          _latestUpdate = null;
        });
        _syncOrbAnimation();
        widget.onRunningStateChanged?.call(false);
      } else {
        final pro = ProEntitlement.instance;
        if (!pro.isPro) {
          await pro.ensureInitialized();
          if (!mounted) return;
        }
        if (!pro.canUseDeepfake &&
            !await showProPaywall(context, isTaglish: _isTaglish)) {
          if (mounted) setState(() => _isTogglingGuard = false);
          return;
        }
        if (!mounted) return;
        final started = await widget.androidBridge.startCallGuard();
        if (!mounted) return;
        if (started) {
          unawaited(pro.recordDeepfakeUse());
          setState(() {
            _status = CallGuardStatus(
              isRunning: true,
              hasOverlayPermission: _status.hasOverlayPermission,
              modelReady: _status.modelReady,
            );
            if (_isOneShotResult) {
              _isOneShotResult = false;
              _latestUpdate = null;
            }
          });
          _syncOrbAnimation();
          widget.onRunningStateChanged?.call(true);
        } else {
          await _refreshStatus();
          if (!mounted) return;
          _showSnackBar(
            _isTaglish
                ? 'Hindi nasimulan ang screen capture.'
                : 'Screen capture was not started.',
          );
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isTogglingGuard = false);
      }
    }
  }

  Future<void> _handlePickAndScanImage() async {
    if (_isScanningImage) return;
    final pro = ProEntitlement.instance;
    if (!pro.isPro) {
      await pro.ensureInitialized();
      if (!mounted) return;
    }
    if (!pro.canUseDeepfake &&
        !await showProPaywall(context, isTaglish: _isTaglish)) {
      return;
    }
    if (!mounted) return;
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    setState(() => _isScanningImage = true);
    try {
      final result = await widget.androidBridge.pickAndScanImage();
      if (!mounted) return;
      if (result == null) {
        _showSnackBar(
          _isTaglish
              ? 'Walang napiling larawan o hindi magamit ang scanner.'
              : 'No photo selected or scanner unavailable.',
        );
        return;
      }
      unawaited(pro.recordDeepfakeUse());
      setState(() {
        _latestUpdate = result;
        _isOneShotResult = !_isRunning;
      });
      _syncOrbAnimation();
      widget.onPhotoScanCompleted?.call(result);
    } finally {
      if (mounted) {
        setState(() => _isScanningImage = false);
      }
    }
  }

  Future<void> _handleRequestOverlayPermission() async {
    if (_isRequestingOverlay) return;
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    setState(() => _isRequestingOverlay = true);
    try {
      final granted = await widget.androidBridge.requestOverlayPermission();
      if (!mounted) return;
      if (granted) {
        setState(() {
          _status = CallGuardStatus(
            isRunning: _status.isRunning,
            hasOverlayPermission: true,
            modelReady: _status.modelReady,
          );
        });
      }
      await _refreshStatus();
    } finally {
      if (mounted) {
        setState(() => _isRequestingOverlay = false);
      }
    }
  }

  void _clearOneShotResult() {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    setState(() {
      _isOneShotResult = false;
      _latestUpdate = null;
    });
    _syncOrbAnimation();
  }

  void _toggleChallengeStep(int index) {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      if (_checkedChallengeSteps.contains(index)) {
        _checkedChallengeSteps.remove(index);
      } else {
        _checkedChallengeSteps.add(index);
      }
    });
  }

  void _resetChallengeSteps() {
    if (_checkedChallengeSteps.isEmpty) return;
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    setState(() => _checkedChallengeSteps.clear());
  }

  void _scrollToCallerTests() {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    final targetCtx = _challengeSectionKey.currentContext;
    if (targetCtx == null) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    unawaited(
      Scrollable.ensureVisible(
        targetCtx,
        duration:
            disableAnimations ? Duration.zero : const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
        alignment: 0.1,
      ),
    );
  }

  void _showFloatingButtonInfoSheet() {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    final palette = context.palette;
    final isTl = _isTaglish;

    unawaited(
      showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        backgroundColor: palette.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (sheetCtx) {
          final sp = sheetCtx.palette;
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: sp.lineStrong,
                        borderRadius: AppRadius.borderPill,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      TintedIconBadge(
                        iconName: 'layers',
                        size: 38,
                        tone: GuardiaTone.brand,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          isTl
                              ? 'Floating Pill sa Video Call'
                              : 'Floating Pill Over Calls',
                          style: AppTypography.title.copyWith(color: sp.ink),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isTl
                        ? 'Nagpapakita ng maliit na live deepfake indicator sa ibabaw ng Messenger, WhatsApp, Viber, o Zoom para makita mo agad ang status nang hindi lumalabas sa tawag. Walang nire-record o ina-upload na frame.'
                        : 'Displays a compact live deepfake status pill over Messenger, WhatsApp, Viber, or Zoom so you can monitor a call without leaving the app. Frames are analyzed in memory and never recorded.',
                    style: AppTypography.bodySoft.copyWith(
                      fontSize: 14,
                      height: 1.46,
                      color: sp.inkSoft,
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (!_status.hasOverlayPermission)
                    PrimaryButton(
                      label: isTl
                          ? 'Payagan ang Floating Pill'
                          : 'Enable Floating Pill',
                      minHeight: 48,
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        unawaited(_handleRequestOverlayPermission());
                      },
                    )
                  else
                    SecondaryButton(
                      label: isTl ? 'Sige' : 'Got it',
                      minHeight: 46,
                      onPressed: () => Navigator.of(sheetCtx).pop(),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _openEntryDetail(CallGuardHistoryEntry entry) {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    unawaited(
      showCallGuardEntryDetailSheet(
        context: context,
        entry: entry,
        isTaglish: _isTaglish,
        hapticsEnabled: widget.settings.hapticsEnabled,
        onDelete: widget.onDeleteCallGuardEntry,
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _updateSubscription?.cancel();
    _orbPulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final haptics = widget.settings.hapticsEnabled;
    final isTaglish = _isTaglish;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final showTelemetry =
        _isRunning || (_isOneShotResult && _latestUpdate != null);
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16.0;
    final recentScans =
        widget.callGuardHistory.take(4).toList(growable: false);
    final visual = showTelemetry
        ? CallGuardVerdictMeta.resolve(
            verdict: _latestUpdate?.verdict ?? 'no_face',
            palette: palette,
            isTaglish: isTaglish,
            isLiveRunning: _isRunning,
          )
        : null;
    final int syntheticPercent =
        (_latestUpdate?.syntheticPercent ?? 0).clamp(0, 100);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: palette.isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: palette.canvas,
        body: Column(
          children: [
            // 1. Clean Minimal Top Bar (Back or Tab Mode + GuardiaLogo + Video Call Guard + History + Settings)
            _MinimalCallGuardTopBar(
              backLabel: isTaglish ? 'Bumalik' : 'Back',
              title: isTaglish ? 'Bantay sa Video Call' : 'Video Call Guard',
              hapticsEnabled: haptics,
              hasHistory: widget.callGuardHistory.isNotEmpty,
              showBackButton: widget.showBackButton,
              onOpenHistory: widget.onOpenHistory,
              onOpenSettings: widget.onOpenSettings,
            ),

            // 2. Scrollable Body
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (!showTelemetry)
                      // Idle Centerpiece Hero: 188px circular Start Detection orb
                      // + 2-line explanation + inline links on airy surface stage
                      _IdleCenterpieceHero(
                        modelReady: _status.modelReady,
                        orbAnimation: _orbPulseController,
                        animated: !disableAnimations,
                        isTaglish: isTaglish,
                        isTogglingGuard: _isTogglingGuard,
                        isScanningImage: _isScanningImage,
                        hapticsEnabled: haptics,
                        checkedChallengeCount: _checkedChallengeSteps.length,
                        textScale: textScale,
                        onStartGuard: _handleToggleCallGuard,
                        onPickAndScanImage: _handlePickAndScanImage,
                        onTapCallerTests: _scrollToCallerTests,
                      )
                    else if (visual != null)
                      // Active Live / Photo Scan Forensic Console
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 640),
                            child: _ForensicVerdictConsole(
                              visual: visual,
                              isRunning: _isRunning,
                              isOneShotResult: _isOneShotResult,
                              syntheticPercent: syntheticPercent,
                              update: _latestUpdate,
                              isTaglish: isTaglish,
                              hapticsEnabled: haptics,
                              isTogglingGuard: _isTogglingGuard,
                              isScanningImage: _isScanningImage,
                              onToggleGuard: _handleToggleCallGuard,
                              onPickAndScanImage: _handlePickAndScanImage,
                              onClearOneShot: _clearOneShotResult,
                            ),
                          ),
                        ),
                      ),

                    // 3. Clean Full-Width Hairline Floating Button Toggle Row
                    _FloatingButtonHairlineRow(
                      hasOverlayPermission: _status.hasOverlayPermission,
                      isRequesting: _isRequestingOverlay,
                      isTaglish: isTaglish,
                      hapticsEnabled: haptics,
                      stackControls: textScale > 1.45,
                      onToggle: _handleRequestOverlayPermission,
                      onTapInfo: _showFloatingButtonInfoSheet,
                    ),

                    // 4. Open-Canvas History + Interactive 4-Step Live Caller Tests
                    SafeArea(
                      top: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(20, 18, 20, 44),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 640),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _RecentCallScansSection(
                                  entries: recentScans,
                                  isTaglish: isTaglish,
                                  onSeeAll: widget.onOpenHistory,
                                  onTapEntry: _openEntryDetail,
                                ),
                                const SizedBox(height: 24),
                                KeyedSubtree(
                                  key: _challengeSectionKey,
                                  child: _LiveCallerChallengeSection(
                                    isTaglish: isTaglish,
                                    hapticsEnabled: haptics,
                                    checkedSteps: _checkedChallengeSteps,
                                    onToggleStep: _toggleChallengeStep,
                                    onReset: _resetChallengeSteps,
                                  ),
                                ),
                                const SizedBox(height: 20),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                  ),
                                  child: Text(
                                    isTaglish
                                        ? '100% lokal sa phone mo · Offline ang video scan · Hindi nagre-record ng tawag.'
                                        : '100% on-device · Offline video analysis · Video calls are never recorded.',
                                    textAlign: TextAlign.center,
                                    style: AppTypography.meta.copyWith(
                                      fontSize: 12,
                                      color: palette.muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Clean minimal top bar (`Back` + `GuardiaLogo` + `"Video Call Guard"` + `History`)
/// separated from the hero stage by a crisp `1px` bottom hairline.
class _MinimalCallGuardTopBar extends StatelessWidget {
  const _MinimalCallGuardTopBar({
    required this.backLabel,
    required this.title,
    required this.hapticsEnabled,
    required this.hasHistory,
    this.showBackButton = true,
    this.onOpenHistory,
    this.onOpenSettings,
  });

  final String backLabel;
  final String title;
  final bool hapticsEnabled;
  final bool hasHistory;
  final bool showBackButton;
  final VoidCallback? onOpenHistory;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(
          bottom: BorderSide(
            color: palette.line,
            width: palette.cardBorderWidth,
          ),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Row(
                children: [
                  if (showBackButton) ...[
                    Tooltip(
                      message: backLabel,
                      child: SpringButton(
                        onPressed: () => Navigator.of(context).maybePop(),
                        haptic: hapticsEnabled,
                        borderRadius: AppRadius.borderPill,
                        semanticLabel: backLabel,
                        child: SizedBox(
                          width: 40,
                          height: 40,
                          child: Center(
                            child: PixelIcon(
                              'arrow-right',
                              size: 19,
                              color: palette.ink,
                              flipX: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                  ] else
                    const SizedBox(width: 6),
                  const GuardiaBrandMark(),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.h2.copyWith(
                        fontSize: 19,
                        letterSpacing: -0.4,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  if (onOpenSettings != null) ...[
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'Settings',
                      child: SpringButton(
                        onPressed: onOpenSettings,
                        haptic: hapticsEnabled,
                        borderRadius: BorderRadius.circular(11),
                        semanticLabel: 'Settings',
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: palette.lineStrong,
                              width: palette.cardBorderWidth,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: PixelIcon(
                            'settings',
                            size: 18,
                            color: palette.ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                  if (onOpenHistory != null) ...[
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'History',
                      child: SpringButton(
                        onPressed: onOpenHistory,
                        haptic: hapticsEnabled,
                        borderRadius: BorderRadius.circular(11),
                        semanticLabel: 'History',
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            color: palette.surface,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: palette.lineStrong,
                              width: palette.cardBorderWidth,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              PixelIcon(
                                'clock',
                                size: 18,
                                color: palette.inkSoft,
                              ),
                              if (hasHistory)
                                Positioned(
                                  right: -3,
                                  top: -3,
                                  child: Container(
                                    width: 8.5,
                                    height: 8.5,
                                    decoration: BoxDecoration(
                                      color: palette.brand,
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: palette.surface,
                                        width: 1.5,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Airy idle centerpiece hero featuring a single `188px` circular `Start Call Guard`
/// orb on a soft radar backdrop, followed by plain-language guidance and
/// inline quick-action links.
class _IdleCenterpieceHero extends StatelessWidget {
  const _IdleCenterpieceHero({
    required this.modelReady,
    required this.orbAnimation,
    required this.animated,
    required this.isTaglish,
    required this.isTogglingGuard,
    required this.isScanningImage,
    required this.hapticsEnabled,
    required this.checkedChallengeCount,
    required this.textScale,
    required this.onStartGuard,
    required this.onPickAndScanImage,
    required this.onTapCallerTests,
  });

  final bool modelReady;
  final Animation<double> orbAnimation;
  final bool animated;
  final bool isTaglish;
  final bool isTogglingGuard;
  final bool isScanningImage;
  final bool hapticsEnabled;
  final int checkedChallengeCount;
  final double textScale;
  final VoidCallback onStartGuard;
  final VoidCallback onPickAndScanImage;
  final VoidCallback onTapCallerTests;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final double orbDiameter =
        (188.0 * textScale.clamp(1.0, 1.16)).roundToDouble();

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.surface,
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.58, 1.0],
          colors: [
            Color.lerp(
              palette.surface,
              palette.brandTint,
              palette.isDark ? 0.34 : 0.42,
            )!,
            palette.surface,
            palette.surface,
          ],
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 1. Airy Radar Backdrop + 188px Circular Start Detection Orb
              SizedBox(
                height: orbDiameter + 34,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: IgnorePointer(
                        child: animated
                            ? AnimatedBuilder(
                                animation: orbAnimation,
                                builder: (context, _) {
                                  return CustomPaint(
                                    painter: _OrbBackdropPainter(
                                      palette: palette,
                                      progress: orbAnimation.value,
                                      orbRadius: orbDiameter / 2,
                                    ),
                                  );
                                },
                              )
                            : CustomPaint(
                                painter: _OrbBackdropPainter(
                                  palette: palette,
                                  progress: 0.25,
                                  orbRadius: orbDiameter / 2,
                                  staticMode: true,
                                ),
                              ),
                      ),
                    ),
                    _DetectionOrbButton(
                      diameter: orbDiameter,
                      label: isTaglish
                          ? 'Simulan ang Call Guard'
                          : 'Start Call Guard',
                      pillLabel: modelReady
                          ? (isTaglish ? 'On-Device' : 'On-Device')
                          : 'Preview',
                      isLoading: isTogglingGuard,
                      hapticsEnabled: hapticsEnabled,
                      onPressed: onStartGuard,
                    ),
                  ],
                ),
              ),

              // 2. Short Plain-Language Copy + Crisp Inline Link Actions
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isTaglish
                          ? 'Tukuyin ang deepfake sa video call'
                          : 'Detect deepfakes during video calls',
                      style: AppTypography.title.copyWith(
                        fontSize: 17,
                        height: 1.28,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      isTaglish
                          ? 'Suriin kung gumagamit ng AI face-swap ang kausap mo sa Messenger, WhatsApp, Viber, o Zoom. Nasa memory lang ang frame at hindi nire-record.'
                          : 'Check if the person on your video call is using an AI face-swap. Frames stay in memory and are never recorded.',
                      style: AppTypography.bodySoft.copyWith(
                        fontSize: 14.5,
                        height: 1.44,
                        color: palette.inkSoft,
                      ),
                    ),
                    ListenableBuilder(
                      listenable: ProEntitlement.instance,
                      builder: (context, _) {
                        final pro = ProEntitlement.instance;
                        if (pro.isPro) return const SizedBox.shrink();
                        final cap = ProEntitlement.deepfakeDailyCapFree;
                        final remaining = pro.deepfakeRemainingToday;
                        final exhausted = remaining <= 0;
                        final accent =
                            exhausted ? palette.riskHigh : palette.brand;
                        final accentTint =
                            exhausted ? palette.riskHighTint : palette.brandTint;
                        final isLargeText =
                            MediaQuery.textScalerOf(context).scale(14) >= 20;
                        final unlockBtn = SecondaryButton(
                          label: 'Unlock',
                          leadingIcon: 'sparkles',
                          minHeight: 36,
                          fullWidth: isLargeText,
                          onPressed: () => unawaited(showProPaywall(
                            context,
                            isTaglish: isTaglish,
                          )),
                        );
                        return Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: SurfaceCard(
                            radius: AppRadius.md,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 32,
                                      height: 32,
                                      decoration: BoxDecoration(
                                        color: accentTint,
                                        borderRadius: BorderRadius.circular(9),
                                      ),
                                      alignment: Alignment.center,
                                      child: PixelIcon(
                                        'sparkles',
                                        size: 16,
                                        color: accent,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            exhausted
                                                ? (isTaglish
                                                    ? 'Naubos na ang $cap libreng scan ngayong araw'
                                                    : 'Today\'s $cap free scans are used up')
                                                : (isTaglish
                                                    ? '$remaining/$cap libreng scan na lang ngayon'
                                                    : '$remaining of $cap free scans left today'),
                                            style: AppTypography.label.copyWith(
                                              fontSize: 13.5,
                                              color: palette.ink,
                                            ),
                                          ),
                                          const SizedBox(height: 1),
                                          Text(
                                            isTaglish
                                                ? 'Lifetime = unlimited'
                                                : 'Lifetime = unlimited scans',
                                            style: AppTypography.meta.copyWith(
                                              fontSize: 11.5,
                                              color: palette.muted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!isLargeText) ...[
                                      const SizedBox(width: 8),
                                      unlockBtn,
                                    ],
                                  ],
                                ),
                                if (isLargeText) ...[
                                  const SizedBox(height: 10),
                                  unlockBtn,
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 13),
                    Row(
                      children: [
                        Expanded(
                          child: SecondaryButton(
                            label: isScanningImage
                                ? (isTaglish
                                    ? 'Sinusuri...'
                                    : 'Scanning...')
                                : (isTaglish
                                    ? 'I-scan ang Screenshot'
                                    : 'Scan a Screenshot'),
                            leadingIcon: 'camera',
                            minHeight: 46,
                            onPressed:
                                isScanningImage ? null : onPickAndScanImage,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SecondaryButton(
                            label: isTaglish
                                ? 'Caller Tests ($checkedChallengeCount/4)'
                                : 'Caller Tests ($checkedChallengeCount/4)',
                            leadingIcon: 'list-checks',
                            minHeight: 46,
                            onPressed: onTapCallerTests,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Large `188px` circular centerpiece detection button encircled by a vibrant
/// brand-hue gradient ring with an inner emblem, bold CTA title, and soft
/// status capsule (`On-Device` / `Preview`).
class _DetectionOrbButton extends StatelessWidget {
  const _DetectionOrbButton({
    required this.diameter,
    required this.label,
    required this.pillLabel,
    required this.isLoading,
    required this.hapticsEnabled,
    required this.onPressed,
  });

  final double diameter;
  final String label;
  final String pillLabel;
  final bool isLoading;
  final bool hapticsEnabled;
  final VoidCallback onPressed;

  List<Color> _ringGradientColors(AppPalette palette) {
    return switch (palette.id) {
      AppThemeId.sage => const [
          Color(0xFF121316),
          Color(0xFF454852),
          Color(0xFFD4D2CB),
          Color(0xFF1E2026),
          Color(0xFF121316),
        ],
      AppThemeId.manila => const [
          Color(0xFF231F1D),
          Color(0xFF57504B),
          Color(0xFFD7CCC0),
          Color(0xFF2E2926),
          Color(0xFF231F1D),
        ],
      AppThemeId.gabi => const [
          Color(0xFFFAFAFA),
          Color(0xFF7A7A86),
          Color(0xFF24242B),
          Color(0xFFD0D0DA),
          Color(0xFFFAFAFA),
        ],
      AppThemeId.araw => const [
          Color(0xFF000000),
          Color(0xFF666670),
          Color(0xFF000000),
        ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final ringColors = _ringGradientColors(palette);
    final pillTextColor =
        palette.isDark ? palette.brandLight : palette.brandDark;

    return SpringButton(
      onPressed: isLoading ? null : onPressed,
      enabled: !isLoading,
      haptic: hapticsEnabled,
      scaleDown: 0.965,
      borderRadius: AppRadius.borderPill,
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          color: palette.surface,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: palette.brand.withValues(
                alpha: palette.isDark ? 0.24 : 0.14,
              ),
              blurRadius: 24,
              spreadRadius: 1,
              offset: const Offset(0, 8),
            ),
            ...palette.elevatedShadows,
          ],
          border: Border.all(
            color: palette.isDark ? palette.lineStrong : Colors.white,
            width: 3.5,
          ),
        ),
        child: CustomPaint(
          painter: _OrbRingPainter(
            colors: ringColors,
            strokeWidth: 5.5,
            inset: 4.5,
          ),
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 146),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isLoading)
                        SizedBox(
                          width: 32,
                          height: 32,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.6,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              palette.brand,
                            ),
                          ),
                        )
                      else
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: palette.brandTint.withValues(
                              alpha: palette.isDark ? 0.9 : 0.72,
                            ),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: PixelIcon(
                            'scan-face',
                            size: 25,
                            color: palette.brand,
                          ),
                        ),
                      const SizedBox(height: 10),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: AppTypography.h2.copyWith(
                          fontSize: 16.5,
                          height: 1.18,
                          letterSpacing: -0.35,
                          color: palette.ink,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 11,
                          vertical: 3.5,
                        ),
                        decoration: BoxDecoration(
                          color: palette.brandTint,
                          borderRadius: AppRadius.borderPill,
                          border: palette.showDefaultCardBorder
                              ? Border.all(
                                  color: palette.brandBorder,
                                  width: 0.75,
                                )
                              : null,
                        ),
                        child: Text(
                          pillLabel,
                          style: AppTypography.label.copyWith(
                            fontSize: 11.5,
                            height: 1.15,
                            color: pillTextColor,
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
      ),
    );
  }
}

class _OrbRingPainter extends CustomPainter {
  const _OrbRingPainter({
    required this.colors,
    required this.strokeWidth,
    required this.inset,
  });

  final List<Color> colors;
  final double strokeWidth;
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - inset;
    if (radius <= 4) return;

    final rect = Rect.fromCircle(center: center, radius: radius);
    final paint = Paint()
      ..shader = SweepGradient(
        colors: colors,
        transform: const GradientRotation(-math.pi / 2),
      ).createShader(rect)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..isAntiAlias = true;

    canvas.drawCircle(center, radius, paint);
  }

  @override
  bool shouldRepaint(covariant _OrbRingPainter oldDelegate) {
    return oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.inset != inset ||
        oldDelegate.colors != colors;
  }
}

/// Delicate concentric sonar rings and soft architectural micro-accents around
/// the centered detection orb (zero visual clutter, reduced-motion safe).
class _OrbBackdropPainter extends CustomPainter {
  const _OrbBackdropPainter({
    required this.palette,
    required this.progress,
    required this.orbRadius,
    this.staticMode = false,
  });

  final AppPalette palette;
  final double progress;
  final double orbRadius;
  final bool staticMode;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);

    // 1. Gentle breathing sonar pulse ring outside the circular medallion
    for (var i = 0; i < 2; i++) {
      final phase =
          staticMode ? (0.28 + i * 0.34) : ((progress + i * 0.5) % 1.0);
      final eased = Curves.easeOutCubic.transform(phase);
      final radius = orbRadius + 8 + (38 * eased);
      final alpha = staticMode
          ? (0.14 - i * 0.05)
          : ((1.0 - eased) * (palette.isDark ? 0.24 : 0.18)).clamp(0.0, 0.24);

      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = palette.brand.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..isAntiAlias = true,
      );
    }

    // 2. Subtle floating soft-tinted geometric micro-tiles flanking the orb
    if (size.width >= 300) {
      final tileAlpha = palette.isDark ? 0.14 : 0.55;
      final accentAlpha = palette.isDark ? 0.12 : 0.14;
      final softFill =
          Paint()..color = palette.brandTint.withValues(alpha: tileAlpha);
      final warmAccentFill =
          Paint()..color = palette.brand.withValues(alpha: accentAlpha);

      // Left cluster
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx - orbRadius - 36, center.dy - 14),
            width: 30,
            height: 24,
          ),
          const Radius.circular(7),
        ),
        softFill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx - orbRadius - 20, center.dy + 34),
            width: 16,
            height: 16,
          ),
          const Radius.circular(5),
        ),
        warmAccentFill,
      );

      // Right cluster
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx + orbRadius + 34, center.dy - 24),
            width: 22,
            height: 22,
          ),
          const Radius.circular(6),
        ),
        softFill,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(center.dx + orbRadius + 28, center.dy + 26),
            width: 26,
            height: 20,
          ),
          const Radius.circular(6),
        ),
        warmAccentFill,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OrbBackdropPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.orbRadius != orbRadius ||
        oldDelegate.staticMode != staticMode ||
        oldDelegate.palette != palette;
  }
}

/// Active Live / One-Shot Photo Forensic Console:
/// Two-tone [GuardiaVerdictHeader] + biometric [FaceRegionOverlay] viewfinder +
/// [SegmentedRiskMeter] + 3-column [BentoMetricStrip] + Stop/Scan actions.
class _ForensicVerdictConsole extends StatelessWidget {
  const _ForensicVerdictConsole({
    required this.visual,
    required this.isRunning,
    required this.isOneShotResult,
    required this.syntheticPercent,
    required this.update,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.isTogglingGuard,
    required this.isScanningImage,
    required this.onToggleGuard,
    required this.onPickAndScanImage,
    required this.onClearOneShot,
  });

  final CallGuardVerdictMeta visual;
  final bool isRunning;
  final bool isOneShotResult;
  final int syntheticPercent;
  final CallGuardUpdate? update;
  final bool isTaglish;
  final bool hapticsEnabled;
  final bool isTogglingGuard;
  final bool isScanningImage;
  final VoidCallback onToggleGuard;
  final VoidCallback onPickAndScanImage;
  final VoidCallback onClearOneShot;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final onDangerInk = palette.isDark ? palette.canvas : Colors.white;
    final framesCount = update?.framesAnalyzed ?? 0;

    final String eyebrow = isRunning
        ? '${isTaglish ? 'LIVE NA BANTAY' : 'LIVE GUARD'}'
            '${framesCount > 0 ? ' · $framesCount ${framesCount == 1 ? 'FRAME' : 'FRAMES'}' : ''}'
        : (isTaglish ? 'SURI NG LARAWAN' : 'PHOTO SCAN');

    final Widget? clearTrailing = (isOneShotResult && !isRunning)
        ? SpringButton(
            onPressed: onClearOneShot,
            haptic: hapticsEnabled,
            borderRadius: AppRadius.borderPill,
            semanticLabel: isTaglish ? 'Burahin' : 'Clear',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: AppRadius.borderPill,
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.26),
                  width: 0.75,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const PixelIcon(
                    'x-circle',
                    size: 13,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    isTaglish ? 'Burahin' : 'Clear',
                    style: AppTypography.label.copyWith(
                      fontSize: 12,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          )
        : null;

    return SurfaceCard(
      padding: EdgeInsets.zero,
      elevated: true,
      radius: AppRadius.xl,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GuardiaVerdictHeader(
            color: visual.bannerColor,
            eyebrow: eyebrow,
            title: visual.label,
            scoreLabel: visual.hasReading ? '$syntheticPercent%' : null,
            iconName: visual.iconName,
            trailing: clearTrailing,
            topRadius: AppRadius.xl,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Full-width Biometric Neural Face Viewfinder
                FaceRegionOverlay(
                  verdict: update?.verdict ?? 'no_face',
                  faceDetected: update?.faceDetected ?? false,
                  syntheticPercent: syntheticPercent,
                  faceBox: update?.faceBox,
                  cropBox: update?.cropBox,
                  imageWidth: update?.imageWidth ?? 0,
                  imageHeight: update?.imageHeight ?? 0,
                  regionLabel: update?.regionLabel ?? '',
                  captureScope: update?.captureScope ??
                      (isRunning ? '' : 'Photo / Screenshot'),
                  previewImagePath: update?.previewImagePath,
                  isLive: isRunning,
                  isTaglish: isTaglish,
                  maxHeight: 208,
                ),
                const SizedBox(height: 14),

                Text(
                  visual.guidance,
                  style: AppTypography.bodySoft.copyWith(
                    fontSize: 13.5,
                    height: 1.44,
                    color: palette.inkSoft,
                  ),
                ),
                const SizedBox(height: 14),

                if (visual.hasReading)
                  SegmentedRiskMeter(
                    label: isTaglish ? 'PANGANIB NA PEKE' : 'SYNTHETIC RISK',
                    score: syntheticPercent,
                    riskLevel: visual.riskLevel,
                    compact: true,
                  )
                else
                  _LiveStandbyMeter(
                    label: isTaglish ? 'PANGANIB NA PEKE' : 'SYNTHETIC RISK',
                    accent: visual.accent,
                  ),
                const SizedBox(height: 14),

                BentoMetricStrip(
                  tinted: true,
                  radius: AppRadius.md,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  animateCountUp: false,
                  items: [
                    BentoMetricItem(
                      label: 'Face Deepfake',
                      value: update != null
                          ? '${update!.faceDeepfakePercent}%'
                          : '--',
                      tone: (update?.faceDeepfakePercent ?? 0) >= 60
                          ? GuardiaTone.danger
                          : ((update?.faceDeepfakePercent ?? 0) >= 35
                              ? GuardiaTone.warning
                              : null),
                    ),
                    BentoMetricItem(
                      label: 'AI Video',
                      value:
                          update != null ? '${update!.aiVideoPercent}%' : '--',
                      tone: (update?.aiVideoPercent ?? 0) >= 60
                          ? GuardiaTone.danger
                          : ((update?.aiVideoPercent ?? 0) >= 35
                              ? GuardiaTone.warning
                              : null),
                    ),
                    BentoMetricItem(
                      label: isTaglish ? 'Bilis' : 'Latency',
                      value: update != null ? '${update!.latencyMs} ms' : '--',
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                PrimaryButton(
                  label: isRunning
                      ? (isTaglish
                          ? 'Ihinto ang Call Guard'
                          : 'Stop Call Guard')
                      : (isTaglish
                          ? 'Simulan ang Call Guard'
                          : 'Start Call Guard'),
                  leadingIcon: isRunning ? 'x-circle' : 'video',
                  minHeight: 50,
                  isLoading: isTogglingGuard,
                  backgroundColor: isRunning ? palette.riskHigh : null,
                  foregroundColor: isRunning ? onDangerInk : null,
                  onPressed: onToggleGuard,
                ),
                const SizedBox(height: 9),

                SecondaryButton(
                  label: isScanningImage
                      ? (isTaglish
                          ? 'Sinusuri ang larawan...'
                          : 'Scanning photo...')
                      : (isTaglish
                          ? 'I-scan ang Screenshot'
                          : 'Scan a Screenshot'),
                  leadingIcon: 'camera',
                  minHeight: 44,
                  onPressed: isScanningImage ? null : onPickAndScanImage,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveStandbyMeter extends StatelessWidget {
  const _LiveStandbyMeter({
    required this.label,
    required this.accent,
  });

  final String label;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      label: '$label waiting for face reading',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                label.toUpperCase(),
                style: AppTypography.eyebrow.copyWith(color: accent),
              ),
              Text(
                '--%',
                style: AppTypography.monoScore.copyWith(
                  fontSize: 19,
                  color: palette.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: List.generate(10, (index) {
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: index < 9 ? 3.5 : 0),
                  child: Container(
                    height: 5.5,
                    decoration: BoxDecoration(
                      color: accent.withValues(
                        alpha: palette.isDark ? 0.20 : 0.14,
                      ),
                      borderRadius: AppRadius.borderPill,
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

/// Clean full-width hairline row (zero boxy card!) with label + `ⓘ` primer
/// button on the left and compact status chip + native `Switch.adaptive` on
/// the right.
class _FloatingButtonHairlineRow extends StatelessWidget {
  const _FloatingButtonHairlineRow({
    required this.hasOverlayPermission,
    required this.isRequesting,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.stackControls,
    required this.onToggle,
    required this.onTapInfo,
  });

  final bool hasOverlayPermission;
  final bool isRequesting;
  final bool isTaglish;
  final bool hapticsEnabled;
  final bool stackControls;
  final VoidCallback onToggle;
  final VoidCallback onTapInfo;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    final Widget labelCluster = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            isTaglish
                ? 'Floating Pill sa Video Call'
                : 'Floating Pill Over Calls',
            style: AppTypography.label.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: palette.ink,
            ),
          ),
        ),
        const SizedBox(width: 4),
        Tooltip(
          message: isTaglish
              ? 'Tungkol sa floating pill'
              : 'About floating button',
          child: SpringButton(
            onPressed: onTapInfo,
            haptic: hapticsEnabled,
            borderRadius: AppRadius.borderPill,
            semanticLabel: isTaglish
                ? 'Impormasyon sa floating pill'
                : 'Floating pill info',
            child: SizedBox(
              width: 32,
              height: 32,
              child: Center(
                child: PixelIcon(
                  'info',
                  size: 16,
                  color: palette.muted,
                ),
              ),
            ),
          ),
        ),
      ],
    );

    final Widget statusAction = hasOverlayPermission
        ? ProtectionStatusPill(
            label: isTaglish ? 'Naka-on' : 'Enabled',
            iconName: 'check',
            tone: GuardiaTone.success,
            showDot: false,
            compact: true,
          )
        : SpringButton(
            onPressed: isRequesting ? null : onToggle,
            enabled: !isRequesting,
            haptic: hapticsEnabled,
            borderRadius: AppRadius.borderPill,
            semanticLabel: isTaglish ? 'Payagan' : 'Allow',
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: palette.brandTint,
                borderRadius: AppRadius.borderPill,
              ),
              child: Text(
                isTaglish ? 'Payagan' : 'Allow',
                style: AppTypography.label.copyWith(
                  fontSize: 12,
                  color:
                      palette.isDark ? palette.brandLight : palette.brandDark,
                ),
              ),
            ),
          );

    final Widget switchControl = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        statusAction,
        const SizedBox(width: 6),
        SizedBox(
          height: 36,
          child: Switch.adaptive(
            value: hasOverlayPermission,
            onChanged: isRequesting ? null : (_) => onToggle(),
          ),
        ),
      ],
    );

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border.symmetric(
          horizontal: BorderSide(
            color: palette.line,
            width: palette.cardBorderWidth,
          ),
        ),
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: stackControls
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      labelCluster,
                      const SizedBox(height: 6),
                      switchControl,
                    ],
                  )
                : Row(
                    children: [
                      Expanded(child: labelCluster),
                      const SizedBox(width: 10),
                      switchControl,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Open-canvas history section showing recent Call & Photo scans, or a calm
/// lightweight empty state when no scans have been recorded yet.
class _RecentCallScansSection extends StatelessWidget {
  const _RecentCallScansSection({
    required this.entries,
    required this.isTaglish,
    required this.onTapEntry,
    this.onSeeAll,
  });

  final List<CallGuardHistoryEntry> entries;
  final bool isTaglish;
  final ValueChanged<CallGuardHistoryEntry> onTapEntry;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        EditorialSectionHeader(
          title: isTaglish
              ? 'Mga Huling Call at Photo Scan'
              : 'Recent Call & Photo Scans',
          actionLabel: (entries.isNotEmpty && onSeeAll != null)
              ? (isTaglish ? 'Tingnan lahat' : 'See all')
              : null,
          onAction: entries.isNotEmpty ? onSeeAll : null,
        ),
        const SizedBox(height: 10),
        if (entries.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2),
            child: Row(
              children: [
                PixelIcon(
                  'clock',
                  size: 16,
                  color: palette.muted,
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    isTaglish
                        ? 'Wala pang na-save na call o photo scan sa phone na ito.'
                        : 'No call or photo scans yet. Past detections appear here locally.',
                    style: AppTypography.meta.copyWith(
                      fontSize: 13,
                      color: palette.muted,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          SurfaceCard(
            padding: EdgeInsets.zero,
            radius: AppRadius.lg,
            child: ClipRRect(
              borderRadius: AppRadius.borderLg,
              child: Column(
                children: [
                  for (var i = 0; i < entries.length; i++) ...[
                    if (i > 0)
                      Divider(
                        height: 1,
                        indent: 74,
                        color: palette.line,
                      ),
                    _RecentCallScanRow(
                      entry: entries[i],
                      isTaglish: isTaglish,
                      onTap: () => onTapEntry(entries[i]),
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _RecentCallScanRow extends StatelessWidget {
  const _RecentCallScanRow({
    required this.entry,
    required this.isTaglish,
    required this.onTap,
  });

  final CallGuardHistoryEntry entry;
  final bool isTaglish;
  final VoidCallback onTap;

  String _relativeTime(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return isTaglish ? 'Ngayon' : 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16.0;
    final stackBadge = textScale > 1.45;
    final meta = CallGuardVerdictMeta.resolve(
      verdict: entry.verdict,
      palette: palette,
      isTaglish: isTaglish,
      isLiveRunning: false,
    );
    final subtitleText = entry.regionLabel.isNotEmpty
        ? entry.regionLabel
        : (entry.captureScope.isNotEmpty ? entry.captureScope : meta.label);
    final badgeText = meta.hasReading
        ? '${entry.syntheticPercent.clamp(0, 100)}%'
        : meta.shortBadge;
    final timeText = _relativeTime(entry.timestamp);

    final verdictPill = ProtectionStatusPill(
      label: badgeText,
      tone: meta.tone,
      showDot: true,
      compact: true,
    );

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              FaceRegionThumbnail(entry: entry, size: 48),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatCallGuardSourceTitle(entry, isTaglish: isTaglish),
                      maxLines: stackBadge ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label.copyWith(
                        fontSize: 14,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$subtitleText · $timeText',
                      maxLines: stackBadge ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.meta.copyWith(
                        fontSize: 12.5,
                        color: palette.muted,
                      ),
                    ),
                    if (stackBadge) ...[
                      const SizedBox(height: 6),
                      verdictPill,
                    ],
                  ],
                ),
              ),
              if (!stackBadge) ...[
                const SizedBox(width: 8),
                verdictPill,
              ],
              const SizedBox(width: 4),
              PixelIcon(
                'chevron-right',
                size: 15,
                color: palette.muted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChallengeStepData {
  const _ChallengeStepData({
    required this.icon,
    required this.title,
    required this.body,
  });

  final String icon;
  final String title;
  final String body;
}

/// Interactive, tappable anti-deepfake verification checklist with crisp
/// split-aligned header (left eyebrow + right tabular count) and an airy
/// whisper-shadow grouped checklist card.
class _LiveCallerChallengeSection extends StatelessWidget {
  const _LiveCallerChallengeSection({
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.checkedSteps,
    required this.onToggleStep,
    required this.onReset,
  });

  final bool isTaglish;
  final bool hapticsEnabled;
  final Set<int> checkedSteps;
  final ValueChanged<int> onToggleStep;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final scaledFontSize = MediaQuery.textScalerOf(context).scale(14.0);
    final isLargeText = scaledFontSize >= 19.5;

    final steps = <_ChallengeStepData>[
      _ChallengeStepData(
        icon: 'scan-face',
        title: isTaglish ? 'Subok ng Pagkaway' : 'Hand-Wave Test',
        body: isTaglish
            ? 'Ipakaway nang mabagal ang kamay sa harap ng mukha at ilong — kumukurap o lumalabo ang live face-swap.'
            : 'Ask them to slowly wave a hand across their face and nose — real-time face-swaps glitch or blur.',
      ),
      _ChallengeStepData(
        icon: 'refresh-cw',
        title: isTaglish ? 'Subok ng Paglingon (90°)' : 'Side-Profile Test',
        body: isTaglish
            ? 'Ipalingon nang buo patagilid (90°) at lumingon sa balikat — nasisira ang panga at tainga ng AI mask.'
            : 'Ask them to turn 90° fully sideways and look over their shoulder — AI masks lose jaw & ear alignment.',
      ),
      _ChallengeStepData(
        icon: 'eye',
        title: isTaglish ? 'Subok ng Ilaw o Bagay' : 'Lighting / Object Check',
        body: isTaglish
            ? 'Magpahawak ng tasa o daliri sa tapat ng baba — nagwa-warp o humihiwalay ang gilid ng pekeng mukha.'
            : 'Ask them to hold up a cup or finger in front of their chin — synthetic edges warp around real objects.',
      ),
      _ChallengeStepData(
        icon: 'phone-call',
        title: isTaglish ? 'Lihim na Tanong at Callback' : 'Secret Question',
        body: isTaglish
            ? 'Magtanong ng lihim na sila lang ang nakakaalam, saka ibaba at tawagan sa saved number bago magpadala ng pera.'
            : 'Ask something only they know, then hang up and call back on their saved number before sending any money.',
      ),
    ];

    final checkedCount = checkedSteps.length;
    final allDone = checkedCount == steps.length;
    final headerTitle = (isTaglish
            ? 'Mabilis na Test sa Video Call'
            : 'Quick Live Caller Tests')
        .toUpperCase();
    final progressLabel = isTaglish
        ? '$checkedCount / ${steps.length} nasuri'
        : '$checkedCount / ${steps.length} checked';

    final Widget titleWidget = Text(
      headerTitle,
      style: AppTypography.eyebrow.copyWith(color: palette.muted),
    );
    final Widget countWidget = Text(
      progressLabel,
      style: AppTypography.monoSmall.copyWith(
        fontSize: 11.5,
        color: allDone ? palette.riskLow : palette.muted,
        fontWeight: allDone ? FontWeight.w700 : FontWeight.w600,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            if (isLargeText || constraints.maxWidth < 290) {
              return Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [titleWidget, countWidget],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: titleWidget),
                const SizedBox(width: 12),
                countWidget,
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        SurfaceCard(
          padding: EdgeInsets.zero,
          radius: AppRadius.lg,
          child: ClipRRect(
            borderRadius: AppRadius.borderLg,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 15, 16, 13),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (allDone)
                            ProtectionStatusPill(
                              label: isTaglish
                                  ? 'Kumpleto ang 4 na live check'
                                  : 'All 4 live checks completed',
                              iconName: 'shield-check',
                              tone: GuardiaTone.success,
                              showDot: false,
                              compact: true,
                            )
                          else
                            Text(
                              isTaglish
                                  ? 'I-tap ang bawat test habang kausap mo sila'
                                  : 'Tap each challenge as you test the caller live',
                              style: AppTypography.meta.copyWith(
                                fontSize: 12.5,
                                color: palette.muted,
                              ),
                            ),
                          if (checkedCount > 0)
                            SpringButton(
                              onPressed: onReset,
                              haptic: hapticsEnabled,
                              borderRadius: AppRadius.borderPill,
                              semanticLabel:
                                  isTaglish ? 'I-reset ang checklist' : 'Reset',
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4.5,
                                ),
                                decoration: BoxDecoration(
                                  color: palette.surfaceMuted,
                                  borderRadius: AppRadius.borderPill,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    PixelIcon(
                                      'refresh-cw',
                                      size: 12,
                                      color: palette.inkSoft,
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      isTaglish ? 'I-reset' : 'Reset',
                                      style: AppTypography.label.copyWith(
                                        fontSize: 12,
                                        color: palette.inkSoft,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 11),
                      Row(
                        children: List.generate(steps.length, (i) {
                          final filled = i < checkedCount;
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsets.only(
                                right: i < steps.length - 1 ? 5 : 0,
                              ),
                              child: AnimatedContainer(
                                duration: disableAnimations
                                    ? Duration.zero
                                    : AppDurations.selection,
                                curve: Curves.easeOutCubic,
                                height: 4.5,
                                decoration: BoxDecoration(
                                  color: filled
                                      ? palette.riskLow
                                      : palette.tintStrong,
                                  borderRadius: AppRadius.borderPill,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: palette.line),

                for (var i = 0; i < steps.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: 64,
                      color: palette.line,
                    ),
                  _ChallengeStepRow(
                    step: steps[i],
                    checked: checkedSteps.contains(i),
                    onTap: () => onToggleStep(i),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ChallengeStepRow extends StatelessWidget {
  const _ChallengeStepRow({
    required this.step,
    required this.checked,
    required this.onTap,
  });

  final _ChallengeStepData step;
  final bool checked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final checkInk = palette.isDark ? palette.canvas : Colors.white;

    return Semantics(
      checked: checked,
      button: true,
      label: '${step.title}: ${step.body}',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: AnimatedContainer(
            duration:
                disableAnimations ? Duration.zero : AppDurations.selection,
            curve: Curves.easeOutCubic,
            color: checked
                ? palette.riskLowTint.withValues(
                    alpha: palette.isDark ? 0.42 : 0.48,
                  )
                : Colors.transparent,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TintedIconBadge(
                  iconName: checked ? 'check' : step.icon,
                  size: 36,
                  tone: checked ? GuardiaTone.success : GuardiaTone.brand,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.title,
                        style: AppTypography.label.copyWith(
                          fontSize: 14.5,
                          color: checked ? palette.riskLow : palette.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        step.body,
                        style: AppTypography.meta.copyWith(
                          fontSize: 13,
                          height: 1.42,
                          color: checked ? palette.inkSoft : palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: AnimatedContainer(
                    duration: disableAnimations
                        ? Duration.zero
                        : AppDurations.selection,
                    curve: Curves.easeOutCubic,
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: checked ? palette.riskLow : Colors.transparent,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: checked ? palette.riskLow : palette.lineStrong,
                        width: 1.75,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: checked
                        ? PixelIcon(
                            'check',
                            size: 13,
                            color: checkInk,
                          )
                        : null,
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
