import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/bubble/deepfake_bubble_controller.dart';
import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../core/pro/pro_entitlement.dart';
import '../theme/app_tokens.dart';
import '../widgets/bubble_disclosure_dialog.dart';
import '../widgets/face_region_overlay.dart';
import '../widgets/guardia_ui_kit.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/segmented_risk_meter.dart';
import '../widgets/spring_button.dart';
import '../widgets/surface_card.dart';
import 'pro_paywall_screen.dart';

/// Dedicated on-device Video Call Deepfake Guard screen.
///
/// Unified single-tone theme surface (Light / Warm / OLED Dark / High-Contrast):
/// - Pinned minimal top bar (`Back` or `GuardiaBrandMark` + `"Video Call Guard"`
///   + `History` + `Settings`) on `palette.canvas`
/// - Idle Hero Card: centered animated sonar-pulse detection orb (`Start Call
///   Guard`) as the single dominant CTA, calm centered copy, hairline secondary
///   `Scan a Screenshot` button, and a whisper-quiet daily quota strip
/// - Active Live / Photo Scan Card: crisp status strip, ambient-framed
///   [FaceRegionOverlay], single bold `%` verdict header, 10-segment risk bar,
///   non-truncating 3-column metrics, and Start/Stop + Screenshot controls
/// - Clean grouped `Floating Bubble` card, local `Recent Call & Photo Scans`,
///   and interactive 4-step `Quick Live Caller Tests` checklist.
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
    this.autoStartNonce = 0,
    this.alertDetailNonce = 0,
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

  /// Incremented by the host when the Floating Deepfake Bubble's "Start
  /// detection" action routes here — triggers the normal guarded start flow
  /// (quota check -> paywall -> MediaProjection consent). Never bypasses it.
  final int autoStartNonce;

  /// Incremented by the host when the Floating Deepfake Bubble's "Show
  /// alert result" action routes here — opens the detail sheet of the most
  /// recent detected deepfake/caution entry (never a `natural` result).
  final int alertDetailNonce;

  @override
  State<CallGuardScreen> createState() => _CallGuardScreenState();
}

class _CallGuardScreenState extends State<CallGuardScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late CallGuardStatus _status;
  late DeepfakeBubbleController _bubbleController;
  CallGuardUpdate? _latestUpdate;
  StreamSubscription<CallGuardUpdate>? _updateSubscription;
  late final AnimationController _orbPulseController;

  bool _isOneShotResult = false;
  bool _isTogglingGuard = false;
  bool _isScanningImage = false;
  bool _togglingBubble = false;
  final Set<int> _checkedChallengeSteps = <int>{};

  bool get _isTaglish => widget.settings.language == AppLanguage.taglish;
  bool get _isRunning => _status.isRunning;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _status = widget.initialStatus ?? const CallGuardStatus();
    _bubbleController = DeepfakeBubbleController(bridge: widget.androidBridge);
    _bubbleController.addListener(_onBubbleChanged);
    unawaited(_bubbleController.refresh());
    _latestUpdate = widget.initialUpdate;
    _orbPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    );
    _updateSubscription =
        widget.androidBridge.callGuardEventStream.listen(_handleStreamUpdate);
    unawaited(_refreshStatus());
    if (widget.autoStartNonce != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _maybeAutoStartScan();
      });
    }
    if (widget.alertDetailNonce != 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _maybeOpenLatestAlertDetail();
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncOrbAnimation();
  }

  @override
  void didUpdateWidget(covariant CallGuardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.androidBridge != widget.androidBridge) {
      unawaited(_updateSubscription?.cancel());
      _updateSubscription =
          widget.androidBridge.callGuardEventStream.listen(_handleStreamUpdate);
      _bubbleController.removeListener(_onBubbleChanged);
      _bubbleController.dispose();
      _bubbleController =
          DeepfakeBubbleController(bridge: widget.androidBridge);
      _bubbleController.addListener(_onBubbleChanged);
      unawaited(_bubbleController.refresh());
      unawaited(_refreshStatus());
    }
    if (widget.autoStartNonce != oldWidget.autoStartNonce) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _maybeAutoStartScan();
      });
    }
    if (widget.alertDetailNonce != oldWidget.alertDetailNonce) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _maybeOpenLatestAlertDetail();
      });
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

  /// Bubble "Show alert result": surface the newest chronological detected
  /// entry (`deepfake_alert` or `caution`). `natural` and `no_face` results
  /// are never auto-opened.
  void _maybeOpenLatestAlertDetail() {
    if (!mounted) return;
    CallGuardHistoryEntry? latest;
    for (final candidate in widget.callGuardHistory) {
      if (candidate.verdict != 'deepfake_alert' &&
          candidate.verdict != 'caution') {
        continue;
      }
      if (latest == null || candidate.timestamp.isAfter(latest.timestamp)) {
        latest = candidate;
      }
    }
    if (latest == null) return;
    _openEntryDetail(latest);
  }

  /// Bubble "Start detection" entry point. Reuses [_handleToggleCallGuard]
  /// verbatim so quota gating (free 10/day -> paywall) and the per-session
  /// MediaProjection consent flow stay identical to an in-app tap.
  void _maybeAutoStartScan() {
    if (!mounted || _isRunning || _isTogglingGuard || _isScanningImage) {
      return;
    }
    unawaited(_handleToggleCallGuard());
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshStatus());
      unawaited(_bubbleController.refresh());
      unawaited(ProEntitlement.instance.refreshDeepfakeQuota());
    }
  }

  void _onBubbleChanged() {
    if (mounted) setState(() {});
  }

  /// Floating Bubble toggle: disclosure -> overlay permission -> enable flow.
  /// If enabled while overlay permission was revoked, re-requests overlay
  /// permission (and offers a clean disable action if declined).
  /// Disabling stops the bubble service completely.
  Future<void> _toggleBubble() async {
    if (_togglingBubble) return;
    _togglingBubble = true;
    if (mounted) setState(() {});
    try {
      if (widget.settings.hapticsEnabled) {
        HapticFeedback.selectionClick();
      }
      final bubble = _bubbleController;
      final isTl = _isTaglish;
      if (!bubble.loaded) {
        await bubble.refresh();
        if (!mounted) return;
      }
      if (bubble.enabled) {
        if (!bubble.hasOverlayPermission) {
          final granted = await widget.androidBridge.requestOverlayPermission();
          await bubble.refresh();
          if (!mounted) return;
          if (!granted && !bubble.hasOverlayPermission) {
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    isTl
                        ? 'Kailangan ng "Appear on top" permission para gumana ang bubble.'
                        : 'The "Appear on top" permission is required for the bubble.',
                  ),
                  action: SnackBarAction(
                    label: isTl ? 'I-off' : 'Turn off',
                    onPressed: () => unawaited(_bubbleController.disable()),
                  ),
                ),
              );
            return;
          }
          final ok = await bubble.enable();
          if (!mounted) return;
          if (!ok) {
            _showSnackBar(
              isTl
                  ? 'Hindi masimulan ang bubble sa device na ito.'
                  : 'The bubble could not be started on this device.',
            );
          }
          return;
        }
        await bubble.disable();
        return;
      }
      final consented = await showBubbleDisclosureDialog(
        context: context,
        isTaglish: isTl,
      );
      if (!consented || !mounted) return;
      final granted = await widget.androidBridge.requestOverlayPermission();
      await bubble.refresh();
      if (!mounted) return;
      if (!granted && !bubble.hasOverlayPermission) {
        _showSnackBar(
          isTl
              ? 'Kailangan ng "Appear on top" permission para gumana ang bubble.'
              : 'The "Appear on top" permission is required for the bubble.',
        );
        return;
      }
      final ok = await bubble.enable();
      if (!mounted) return;
      if (!ok) {
        _showSnackBar(
          isTl
              ? 'Hindi masimulan ang bubble sa device na ito.'
              : 'The bubble could not be started on this device.',
        );
      }
    } finally {
      _togglingBubble = false;
      if (mounted) setState(() {});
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
          await pro.refreshDeepfakeQuota();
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
      await pro.refreshDeepfakeQuota();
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

  void _showFloatingButtonInfoSheet() {
    if (widget.settings.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
    final palette = context.palette;
    final isTl = _isTaglish;

    unawaited(
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        backgroundColor: palette.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (sheetCtx) {
          final sp = sheetCtx.palette;
          return SafeArea(
            top: false,
            child: SingleChildScrollView(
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
                      const TintedIconBadge(
                        iconName: 'layers',
                        size: 38,
                        tone: GuardiaTone.brand,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Floating Bubble',
                          style: AppTypography.title.copyWith(color: sp.ink),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    isTl
                        ? 'Maliit na bubble na lumulutang sa ibabaw ng ibang apps — puwede kang mag-start ng Deepfake detection, mag-scan ng text, o tingnan ang alert result nang hindi umaalis sa tawag. Live ang % at may stop control. Walang nire-record o ina-upload na frame.'
                        : 'A small bubble that floats over other apps — start Deepfake detection, scan suspicious text, or view the alert result without leaving the call. Live percentage and stop control included. Frames are analyzed on-device and never recorded.',
                    style: AppTypography.bodySoft.copyWith(
                      fontSize: 14,
                      height: 1.46,
                      color: sp.inkSoft,
                    ),
                  ),
                  const SizedBox(height: 18),
                  if (!_bubbleController.enabled ||
                      !_bubbleController.hasOverlayPermission)
                    PrimaryButton(
                      label: isTl ? 'I-enable ang Bubble' : 'Enable Bubble',
                      minHeight: 48,
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        unawaited(_toggleBubble());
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
    _bubbleController.removeListener(_onBubbleChanged);
    _bubbleController.dispose();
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
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16.0;
    final showTelemetry =
        _isRunning || (_isOneShotResult && _latestUpdate != null);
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
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Unified Pinned Minimal Top Bar on palette.canvas
            _CallGuardTopBar(
              backLabel: isTaglish ? 'Bumalik' : 'Back',
              title: isTaglish ? 'Bantay sa Video Call' : 'Video Call Guard',
              showBackButton: widget.showBackButton,
              hasHistory: widget.callGuardHistory.isNotEmpty,
              hapticsEnabled: haptics,
              onOpenHistory: widget.onOpenHistory,
              onOpenSettings: widget.onOpenSettings,
            ),

            // 2. Unified Single-Tone Canvas Scroll Body
            Expanded(
              child: SingleChildScrollView(
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 36),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 640),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (!showTelemetry)
                              _IdleSonarHeroCard(
                                modelReady: _status.modelReady,
                                orbAnimation: _orbPulseController,
                                animated: !disableAnimations,
                                textScale: textScale,
                                isTaglish: isTaglish,
                                isTogglingGuard: _isTogglingGuard,
                                isScanningImage: _isScanningImage,
                                hapticsEnabled: haptics,
                                onStartGuard: _handleToggleCallGuard,
                                onPickAndScanImage: _handlePickAndScanImage,
                              )
                            else if (visual != null)
                              _ActiveScanCard(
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
                            const SizedBox(height: 14),

                            // Floating Bubble Shortcut Control
                            _FloatingBubbleCard(
                              enabled: _bubbleController.enabled,
                              hidden: _bubbleController.hidden,
                              hasOverlayPermission:
                                  _bubbleController.hasOverlayPermission,
                              busy: _bubbleController.busy || _togglingBubble,
                              isTaglish: isTaglish,
                              hapticsEnabled: haptics,
                              onToggle: _toggleBubble,
                              onTapInfo: _showFloatingButtonInfoSheet,
                            ),
                            const SizedBox(height: 20),

                            // Local Call & Photo Scan History
                            _RecentCallScansSection(
                              entries: recentScans,
                              isTaglish: isTaglish,
                              onSeeAll: widget.onOpenHistory,
                              onTapEntry: _openEntryDetail,
                            ),
                            const SizedBox(height: 20),

                            // Interactive 4-Step Anti-Deepfake Caller Checklist
                            _LiveCallerChallengeSection(
                              isTaglish: isTaglish,
                              hapticsEnabled: haptics,
                              checkedSteps: _checkedChallengeSteps,
                              onToggleStep: _toggleChallengeStep,
                              onReset: _resetChallengeSteps,
                            ),
                            const SizedBox(height: 18),

                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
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
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Clean pinned top bar flush with `palette.canvas` (matches CallBlock & Messages).
class _CallGuardTopBar extends StatelessWidget {
  const _CallGuardTopBar({
    required this.backLabel,
    required this.title,
    required this.showBackButton,
    required this.hasHistory,
    required this.hapticsEnabled,
    this.onOpenHistory,
    this.onOpenSettings,
  });

  final String backLabel;
  final String title;
  final bool showBackButton;
  final bool hasHistory;
  final bool hapticsEnabled;
  final VoidCallback? onOpenHistory;
  final VoidCallback? onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Container(
      color: palette.canvas,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (showBackButton) ...[
                    _TopBarIconButton(
                      iconName: 'arrow-right',
                      flipX: true,
                      tooltip: backLabel,
                      hapticsEnabled: hapticsEnabled,
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                    const SizedBox(width: 10),
                  ] else ...[
                    const GuardiaBrandMark(size: 26),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.h1.copyWith(
                        fontSize: 21,
                        letterSpacing: -0.5,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  if (onOpenHistory != null) ...[
                    const SizedBox(width: 8),
                    _TopBarIconButton(
                      iconName: 'clock',
                      tooltip: 'History',
                      showIndicatorDot: hasHistory,
                      hapticsEnabled: hapticsEnabled,
                      onPressed: onOpenHistory!,
                    ),
                  ],
                  if (onOpenSettings != null) ...[
                    const SizedBox(width: 8),
                    _TopBarIconButton(
                      iconName: 'settings',
                      tooltip: 'Settings',
                      hapticsEnabled: hapticsEnabled,
                      onPressed: onOpenSettings!,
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

class _TopBarIconButton extends StatelessWidget {
  const _TopBarIconButton({
    required this.iconName,
    required this.tooltip,
    required this.hapticsEnabled,
    required this.onPressed,
    this.flipX = false,
    this.showIndicatorDot = false,
  });

  final String iconName;
  final String tooltip;
  final bool hapticsEnabled;
  final VoidCallback onPressed;
  final bool flipX;
  final bool showIndicatorDot;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Tooltip(
      message: tooltip,
      child: SpringButton(
        onPressed: onPressed,
        haptic: hapticsEnabled,
        borderRadius: AppRadius.borderPill,
        semanticLabel: tooltip,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: palette.surface,
            shape: BoxShape.circle,
            border: Border.all(
              color: palette.showDefaultCardBorder
                  ? palette.lineStrong
                  : palette.line.withValues(alpha: 0.9),
              width: palette.cardBorderWidth,
            ),
            boxShadow: palette.cardShadows,
          ),
          alignment: Alignment.center,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              PixelIcon(
                iconName,
                size: 17.5,
                color: palette.ink,
                flipX: flipX,
              ),
              if (showIndicatorDot)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: palette.riskLow,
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
    );
  }
}

/// Symmetrical, calm idle hero card centered around the animated sonar
/// detection orb (`Start Call Guard` as the single dominant CTA), followed by
/// balanced copy, a clean hairline secondary `Scan a Screenshot` button, and a
/// whisper-quiet free-tier quota strip.
class _IdleSonarHeroCard extends StatelessWidget {
  const _IdleSonarHeroCard({
    required this.modelReady,
    required this.orbAnimation,
    required this.animated,
    required this.textScale,
    required this.isTaglish,
    required this.isTogglingGuard,
    required this.isScanningImage,
    required this.hapticsEnabled,
    required this.onStartGuard,
    required this.onPickAndScanImage,
  });

  final bool modelReady;
  final Animation<double> orbAnimation;
  final bool animated;
  final double textScale;
  final bool isTaglish;
  final bool isTogglingGuard;
  final bool isScanningImage;
  final bool hapticsEnabled;
  final VoidCallback onStartGuard;
  final VoidCallback onPickAndScanImage;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final double orbDiameter =
        (164.0 * textScale.clamp(1.0, 1.14)).roundToDouble();

    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      radius: AppRadius.xl,
      elevated: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Clean top hardware-style posture strip
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ProtectionStatusPill(
                label: modelReady ? 'On-Device' : 'Preview',
                tone: modelReady ? GuardiaTone.success : GuardiaTone.warning,
                showDot: true,
                compact: true,
              ),
              Text(
                isTaglish
                    ? 'Offline · Walang record'
                    : 'Offline · Never recorded',
                style: AppTypography.meta.copyWith(
                  fontSize: 12,
                  color: palette.muted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // 2. Animated Concentric Sonar Stage + Solid Carbon Primary Orb
          SizedBox(
            height: orbDiameter + 44,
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
                                painter: _SonarPulsePainter(
                                  palette: palette,
                                  progress: orbAnimation.value,
                                  orbRadius: orbDiameter / 2,
                                ),
                              );
                            },
                          )
                        : CustomPaint(
                            painter: _SonarPulsePainter(
                              palette: palette,
                              progress: 0.35,
                              orbRadius: orbDiameter / 2,
                              staticMode: true,
                            ),
                          ),
                  ),
                ),
                _SonarOrbButton(
                  diameter: orbDiameter,
                  label:
                      isTaglish ? 'Simulan ang Call Guard' : 'Start Call Guard',
                  hintLabel: isTaglish ? 'I-tap para bantayan' : 'Tap to scan',
                  animation: orbAnimation,
                  animated: animated,
                  isLoading: isTogglingGuard,
                  hapticsEnabled: hapticsEnabled,
                  onPressed: onStartGuard,
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),

          // 3. Symmetrical centered headline & concise 2-line caption
          Text(
            isTaglish
                ? 'Tukuyin ang deepfake sa video call'
                : 'Detect deepfakes during video calls',
            textAlign: TextAlign.center,
            style: AppTypography.title.copyWith(
              fontSize: 17.5,
              letterSpacing: -0.4,
              height: 1.22,
              color: palette.ink,
            ),
          ),
          const SizedBox(height: 5),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: Text(
                isTaglish
                    ? 'Suriin ang AI face-swap sa Messenger, WhatsApp, Viber, o Zoom. Nasa memory lang ang frame.'
                    : 'Spots AI face-swaps on Messenger, WhatsApp, Viber, or Zoom. Frames stay in memory.',
                textAlign: TextAlign.center,
                style: AppTypography.meta.copyWith(
                  fontSize: 13,
                  height: 1.44,
                  color: palette.muted,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // 4. Clean hairline secondary CTA (never competes with the primary orb)
          SecondaryButton(
            label: isScanningImage
                ? (isTaglish ? 'Sinusuri...' : 'Scanning...')
                : (isTaglish ? 'I-scan ang Screenshot' : 'Scan a Screenshot'),
            leadingIcon: 'camera',
            minHeight: 46,
            isLoading: isScanningImage,
            onPressed: isScanningImage ? null : onPickAndScanImage,
          ),

          // 5. Whisper-quiet daily quota strip for free-tier users
          ListenableBuilder(
            listenable: ProEntitlement.instance,
            builder: (context, _) {
              final pro = ProEntitlement.instance;
              if (pro.isPro) return const SizedBox.shrink();
              return _QuotaFooterStrip(
                remaining: pro.deepfakeRemainingToday,
                cap: ProEntitlement.deepfakeDailyCapFree,
                isTaglish: isTaglish,
                hapticsEnabled: hapticsEnabled,
                onUnlock: () => unawaited(
                  showProPaywall(context, isTaglish: isTaglish),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Crisp, tactile circular centerpiece CTA (`palette.ctaFill`) with a subtle
/// rotating scanner arc inside the rim — clean monochrome authority, zero pink
/// blobs or neon halos.
class _SonarOrbButton extends StatelessWidget {
  const _SonarOrbButton({
    required this.diameter,
    required this.label,
    required this.hintLabel,
    required this.animation,
    required this.animated,
    required this.isLoading,
    required this.hapticsEnabled,
    required this.onPressed,
  });

  final double diameter;
  final String label;
  final String hintLabel;
  final Animation<double> animation;
  final bool animated;
  final bool isLoading;
  final bool hapticsEnabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return SpringButton(
      onPressed: isLoading ? null : onPressed,
      enabled: !isLoading,
      haptic: hapticsEnabled,
      scaleDown: 0.96,
      borderRadius: AppRadius.borderPill,
      child: Container(
        width: diameter,
        height: diameter,
        decoration: BoxDecoration(
          color: palette.ctaFill,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: palette.isDark
                  ? Colors.black.withValues(alpha: 0.45)
                  : palette.ink.withValues(alpha: 0.18),
              blurRadius: 24,
              spreadRadius: -2,
              offset: const Offset(0, 10),
            ),
            ...palette.cardShadows,
          ],
          border: Border.all(
            color: palette.isDark
                ? Colors.white.withValues(alpha: 0.16)
                : palette.surface,
            width: 3,
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Precision animated scanner sweep arc inset cleanly inside the orb
            Positioned.fill(
              child: IgnorePointer(
                child: animated
                    ? AnimatedBuilder(
                        animation: animation,
                        builder: (context, _) {
                          return CustomPaint(
                            painter: _OrbScannerArcPainter(
                              inkColor: palette.ctaInk,
                              progress: animation.value,
                            ),
                          );
                        },
                      )
                    : CustomPaint(
                        painter: _OrbScannerArcPainter(
                          inkColor: palette.ctaInk,
                          progress: 0.15,
                        ),
                      ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 132),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (isLoading)
                        SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(palette.ctaInk),
                          ),
                        )
                      else
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: palette.ctaInk.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: PixelIcon(
                            'scan-face',
                            size: 22,
                            color: palette.ctaInk,
                          ),
                        ),
                      const SizedBox(height: 10),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: AppTypography.h2.copyWith(
                          fontSize: 15.5,
                          height: 1.16,
                          letterSpacing: -0.35,
                          color: palette.ctaInk,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        hintLabel,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: AppTypography.meta.copyWith(
                          fontSize: 11,
                          height: 1.2,
                          color: palette.ctaInk.withValues(alpha: 0.65),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Subtle inset scanner rim + smooth rotating arc inside the detection orb.
class _OrbScannerArcPainter extends CustomPainter {
  const _OrbScannerArcPainter({
    required this.inkColor,
    required this.progress,
  });

  final Color inkColor;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) / 2) - 8.5;
    if (radius <= 6) return;

    // Ultra-fine static calibration track
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = inkColor.withValues(alpha: 0.12)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..isAntiAlias = true,
    );

    // Smooth rotating scanner arc (1 full rotation per 2.8s cycle)
    final startAngle = (progress * math.pi * 2) - (math.pi / 2);
    const sweepAngle = math.pi * 0.42;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      rect,
      startAngle,
      sweepAngle,
      false,
      Paint()
        ..color = inkColor.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.75
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(covariant _OrbScannerArcPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.inkColor != inkColor;
  }
}

/// Clean concentric breathing sonar rings radiating smoothly from the orb
/// (zero decorative rectangles or confetti clutter).
class _SonarPulsePainter extends CustomPainter {
  const _SonarPulsePainter({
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
    final maxExpand =
        math.min(size.width, size.height) / 2 - orbRadius - 4;
    final expand = maxExpand.clamp(18.0, 44.0);

    // Subtle steady resting ring just outside the orb
    canvas.drawCircle(
      center,
      orbRadius + 7,
      Paint()
        ..color = palette.brand.withValues(
          alpha: palette.isDark ? 0.14 : 0.08,
        )
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..isAntiAlias = true,
    );

    // 2 staggered smooth expanding sonar rings
    for (var i = 0; i < 2; i++) {
      final phase =
          staticMode ? (0.30 + i * 0.40) : ((progress + i * 0.5) % 1.0);
      final eased = Curves.easeOutCubic.transform(phase);
      final radius = orbRadius + 6 + (expand * eased);
      final baseAlpha = palette.isDark ? 0.28 : 0.22;
      final alpha = staticMode
          ? (baseAlpha * (1.0 - phase) * 0.9)
          : ((1.0 - eased) * baseAlpha).clamp(0.0, baseAlpha);

      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..color = palette.brand.withValues(alpha: alpha)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.35
          ..isAntiAlias = true,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SonarPulsePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.orbRadius != orbRadius ||
        oldDelegate.staticMode != staticMode ||
        oldDelegate.palette != palette;
  }
}

class _QuotaFooterStrip extends StatelessWidget {
  const _QuotaFooterStrip({
    required this.remaining,
    required this.cap,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onUnlock,
  });

  final int remaining;
  final int cap;
  final bool isTaglish;
  final bool hapticsEnabled;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final exhausted = remaining <= 0;
    final clamped = remaining.clamp(0, cap);
    final accent = exhausted ? palette.riskHigh : palette.riskLow;
    final labelText = exhausted
        ? (isTaglish
            ? 'Naubos na ang $cap libreng scan ngayon'
            : '$cap of $cap free scans used today')
        : (isTaglish
            ? '$clamped / $cap libreng scan na lang ngayon'
            : '$clamped / $cap free scans left today');

    final unlockChip = SpringButton(
      onPressed: onUnlock,
      haptic: hapticsEnabled,
      borderRadius: AppRadius.borderPill,
      semanticLabel: 'Unlock Lifetime',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: exhausted ? palette.riskHighTint : palette.tint,
          borderRadius: AppRadius.borderPill,
          border: Border.all(
            color: exhausted ? palette.riskHighBorder : palette.line,
            width: palette.cardBorderWidth,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            PixelIcon(
              'sparkles',
              size: 12.5,
              color: exhausted ? palette.riskHigh : palette.ink,
            ),
            const SizedBox(width: 5),
            Text(
              'Unlock',
              style: AppTypography.label.copyWith(
                fontSize: 12,
                color: exhausted ? palette.riskHigh : palette.ink,
              ),
            ),
          ],
        ),
      ),
    );

    final statusColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          labelText,
          style: AppTypography.meta.copyWith(
            fontSize: 12,
            color: exhausted ? palette.riskHigh : palette.muted,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: 148,
          child: Row(
            children: List.generate(cap, (index) {
              final filled = index < clamped;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: index < cap - 1 ? 3 : 0),
                  child: Container(
                    height: 3.5,
                    decoration: BoxDecoration(
                      color: filled ? accent : palette.tintStrong,
                      borderRadius: AppRadius.borderPill,
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        padding: const EdgeInsets.only(top: 12),
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: palette.line, width: 1),
          ),
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isLargeText =
                MediaQuery.textScalerOf(context).scale(14) >= 19.5;
            if (isLargeText || constraints.maxWidth < 260) {
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [statusColumn, unlockChip],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: statusColumn),
                const SizedBox(width: 12),
                unlockChip,
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Clean unified Active Live / Photo Scan card on `palette.surface`:
/// status strip + ambient-framed [FaceRegionOverlay] + crisp verdict header +
/// 10-segment risk meter + non-truncating 3-column metrics + actions.
class _ActiveScanCard extends StatelessWidget {
  const _ActiveScanCard({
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
    final isLargeText = MediaQuery.textScalerOf(context).scale(14) >= 20;
    final framesCount = update?.framesAnalyzed ?? 0;

    final String statusText = isRunning
        ? '${isTaglish ? 'LIVE NA BANTAY' : 'LIVE GUARD'}'
            '${framesCount > 0 ? ' · $framesCount ${framesCount == 1 ? 'FRAME' : 'FRAMES'}' : ''}'
        : (isTaglish ? 'SURI NG LARAWAN' : 'PHOTO SCAN');

    final previewPath = update?.previewImagePath?.trim();
    final hasPreview = previewPath != null && previewPath.isNotEmpty;
    final clearLabel = isTaglish ? 'Burahin' : 'Clear';

    final titleColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          visual.label,
          style: AppTypography.h2.copyWith(
            fontSize: 20,
            letterSpacing: -0.45,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          isRunning
              ? (isTaglish ? 'Live na pagsusuri' : 'Live video analysis')
              : (isTaglish ? 'Resulta ng larawan' : 'Photo scan result'),
          style: AppTypography.meta.copyWith(
            fontSize: 12,
            color: palette.muted,
          ),
        ),
      ],
    );

    final Widget? scoreText = visual.hasReading
        ? Text(
            '$syntheticPercent%',
            style: AppTypography.monoScore.copyWith(
              fontSize: 24,
              color: visual.accent,
            ),
          )
        : null;

    return SurfaceCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      radius: AppRadius.xl,
      elevated: true,
      accentTopBorder: visual.hasReading ? visual.accent : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Top status eyebrow + contextual Clear action
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ProtectionStatusPill(
                label: statusText,
                tone: isRunning || visual.hasReading
                    ? visual.tone
                    : GuardiaTone.neutral,
                pulsing: isRunning,
                showDot: true,
                compact: true,
              ),
              if (isOneShotResult && !isRunning)
                SpringButton(
                  onPressed: onClearOneShot,
                  haptic: hapticsEnabled,
                  borderRadius: AppRadius.borderPill,
                  semanticLabel: clearLabel,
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
                          'x-circle',
                          size: 12.5,
                          color: palette.inkSoft,
                        ),
                        const SizedBox(width: 4.5),
                        Text(
                          clearLabel,
                          style: AppTypography.label.copyWith(
                            fontSize: 12,
                            color: palette.inkSoft,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                Text(
                  isTaglish ? 'Lokal · On-Device' : 'On-Device',
                  style: AppTypography.monoSmall.copyWith(
                    fontSize: 10.5,
                    letterSpacing: 0.25,
                    color: palette.muted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),

          // 2. Clean ambient-framed biometric face viewfinder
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
            maxHeight: 184,
            onImageTap: hasPreview
                ? () => showCallGuardFullscreenImage(
                      context: context,
                      imagePath: previewPath,
                      caption: '${visual.label} · $statusText',
                    )
                : null,
          ),
          const SizedBox(height: 12),

          // 3. Crisp editorial verdict row (single bold % readout, no banner slop)
          if (isLargeText)
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    TintedIconBadge(
                      iconName: visual.iconName,
                      size: 38,
                      iconSize: 19,
                      tone: visual.tone,
                    ),
                    const SizedBox(width: 11),
                    Expanded(child: titleColumn),
                  ],
                ),
                if (scoreText != null) ...[
                  const SizedBox(height: 8),
                  scoreText,
                ],
              ],
            )
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                TintedIconBadge(
                  iconName: visual.iconName,
                  size: 40,
                  iconSize: 19,
                  tone: visual.tone,
                ),
                const SizedBox(width: 11),
                Expanded(child: titleColumn),
                if (scoreText != null) ...[
                  const SizedBox(width: 10),
                  scoreText,
                ],
              ],
            ),
          const SizedBox(height: 8),

          Text(
            visual.guidance,
            style: AppTypography.bodySoft.copyWith(
              fontSize: 13.5,
              height: 1.42,
              color: palette.inkSoft,
            ),
          ),
          const SizedBox(height: 12),

          // 4. Clean 10-segment risk bar without duplicated score number
          if (visual.hasReading)
            SegmentedRiskMeter(
              label: isTaglish ? 'PANGANIB NA PEKE' : 'SYNTHETIC RISK',
              score: syntheticPercent,
              riskLevel: visual.riskLevel,
              compact: true,
              showScore: false,
              trailingLabel: visual.shortBadge,
            )
          else
            _LiveStandbyMeter(
              label: isTaglish ? 'PANGANIB NA PEKE' : 'SYNTHETIC RISK',
              accent: visual.accent,
            ),
          const SizedBox(height: 12),

          // 5. Crisp 3-column metrics with zero label truncation
          BentoMetricStrip(
            tinted: true,
            radius: AppRadius.md,
            padding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 10,
            ),
            animateCountUp: false,
            items: [
              BentoMetricItem(
                label: isTaglish ? 'Mukha AI' : 'Face Swap',
                value: update != null ? '${update!.faceDeepfakePercent}%' : '--',
                tone: (update?.faceDeepfakePercent ?? 0) >= 60
                    ? GuardiaTone.danger
                    : ((update?.faceDeepfakePercent ?? 0) >= 35
                        ? GuardiaTone.warning
                        : null),
              ),
              BentoMetricItem(
                label: 'AI Video',
                value: update != null ? '${update!.aiVideoPercent}%' : '--',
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
          const SizedBox(height: 14),

          // 6. Balanced Primary + Secondary action controls
          PrimaryButton(
            label: isRunning
                ? (isTaglish ? 'Ihinto ang Call Guard' : 'Stop Call Guard')
                : (isTaglish ? 'Simulan ang Call Guard' : 'Start Call Guard'),
            leadingIcon: isRunning ? 'stop-circle' : 'video',
            minHeight: 48,
            isLoading: isTogglingGuard,
            backgroundColor: isRunning ? palette.riskHigh : null,
            foregroundColor: isRunning ? onDangerInk : null,
            onPressed: onToggleGuard,
          ),
          const SizedBox(height: 8),
          SecondaryButton(
            label: isScanningImage
                ? (isTaglish ? 'Sinusuri ang larawan...' : 'Scanning photo...')
                : (isTaglish ? 'I-scan ang Screenshot' : 'Scan a Screenshot'),
            leadingIcon: 'camera',
            minHeight: 44,
            isLoading: isScanningImage,
            onPressed: isScanningImage ? null : onPickAndScanImage,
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
                style: AppTypography.eyebrow.copyWith(color: palette.muted),
              ),
              Text(
                '--%',
                style: AppTypography.monoScore.copyWith(
                  fontSize: 18,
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

/// Clean grouped card for enabling the Floating Deepfake Bubble shortcut.
/// Single clear toggle control (no redundant Allow chip beside an off switch).
class _FloatingBubbleCard extends StatelessWidget {
  const _FloatingBubbleCard({
    required this.enabled,
    required this.hidden,
    required this.hasOverlayPermission,
    required this.busy,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onToggle,
    required this.onTapInfo,
  });

  final bool enabled;
  final bool hidden;
  final bool hasOverlayPermission;
  final bool busy;
  final bool isTaglish;
  final bool hapticsEnabled;
  final VoidCallback onToggle;
  final VoidCallback onTapInfo;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16.0;
    final stackControls = textScale > 1.5;

    final bool needsPermission = enabled && !hasOverlayPermission;
    final bool isActiveOverlay = enabled && hasOverlayPermission && !hidden;

    final infoLabel =
        isTaglish ? 'Tungkol sa floating bubble' : 'About the floating bubble';
    final String subtitle;
    if (needsPermission) {
      subtitle = isTaglish
          ? 'Kailangan ng overlay permission — i-tap para payagan'
          : 'Overlay permission required — tap to allow';
    } else if (enabled && hidden) {
      subtitle = isTaglish
          ? 'Nakatago · I-tap ang notification para ipakita'
          : 'Hidden · Tap notification to show';
    } else if (enabled) {
      subtitle = isTaglish
          ? 'Aktibo sa ibabaw ng ibang apps · I-tap ang bubble'
          : 'Active over other apps · Tap bubble during a call';
    } else {
      subtitle = isTaglish
          ? 'Mabilisang shortcut sa ibabaw ng Messenger, WhatsApp, o Zoom'
          : 'Quick-scan shortcut floating over video calls';
    }

    final GuardiaTone badgeTone = needsPermission
        ? GuardiaTone.warning
        : (isActiveOverlay ? GuardiaTone.success : GuardiaTone.brand);

    final titleRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            'Floating Bubble',
            style: AppTypography.label.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: palette.ink,
            ),
          ),
        ),
        const SizedBox(width: 2),
        Tooltip(
          message: infoLabel,
          child: SpringButton(
            onPressed: onTapInfo,
            haptic: hapticsEnabled,
            borderRadius: AppRadius.borderPill,
            semanticLabel: infoLabel,
            child: SizedBox(
              width: 30,
              height: 30,
              child: Center(
                child: PixelIcon(
                  'info',
                  size: 15,
                  color: palette.muted,
                ),
              ),
            ),
          ),
        ),
      ],
    );

    final switchWidget = Switch.adaptive(
      value: enabled && hasOverlayPermission,
      onChanged: busy ? null : (_) => onToggle(),
    );

    final cardContent = Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
      child: stackControls
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    TintedIconBadge(
                      iconName: 'layers',
                      size: 40,
                      iconSize: 19,
                      tone: badgeTone,
                    ),
                    const SizedBox(width: 12),
                    Expanded(child: titleRow),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  style: AppTypography.meta.copyWith(
                    fontSize: 12.5,
                    color: palette.muted,
                  ),
                ),
                const SizedBox(height: 6),
                Align(
                  alignment: Alignment.centerLeft,
                  child: switchWidget,
                ),
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                TintedIconBadge(
                  iconName: 'layers',
                  size: 40,
                  iconSize: 19,
                  tone: badgeTone,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      titleRow,
                      Text(
                        subtitle,
                        style: AppTypography.meta.copyWith(
                          fontSize: 12.5,
                          height: 1.35,
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                switchWidget,
              ],
            ),
    );

    return SurfaceCard(
      padding: EdgeInsets.zero,
      radius: AppRadius.lg,
      child: ClipRRect(
        borderRadius: AppRadius.borderLg,
        child: needsPermission
            ? Material(
                color: Colors.transparent,
                child: InkWell(
                  onTap: busy ? null : onToggle,
                  child: cardContent,
                ),
              )
            : cardContent,
      ),
    );
  }
}

/// Recent Call & Photo scans section with designed empty and populated cards.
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
          count: entries.isNotEmpty ? entries.length : null,
          actionLabel: (entries.isNotEmpty && onSeeAll != null)
              ? (isTaglish ? 'Tingnan lahat' : 'See all')
              : null,
          onAction: entries.isNotEmpty ? onSeeAll : null,
        ),
        const SizedBox(height: 10),
        if (entries.isEmpty)
          SurfaceCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            radius: AppRadius.lg,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const TintedIconBadge(
                  iconName: 'clock',
                  size: 38,
                  iconSize: 18,
                  radius: 11,
                  tone: GuardiaTone.neutral,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isTaglish ? 'Wala pang scan' : 'No scans yet',
                        style: AppTypography.label.copyWith(
                          fontSize: 14,
                          color: palette.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isTaglish
                            ? 'Lilitaw dito ang mga na-save na call o photo scan sa phone mo.'
                            : 'Live call alerts and photo scans appear here locally.',
                        style: AppTypography.meta.copyWith(
                          fontSize: 12.5,
                          height: 1.38,
                          color: palette.muted,
                        ),
                      ),
                    ],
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

/// Interactive, tappable anti-deepfake verification checklist with split
/// header, segmented 4-step bar, and tactile check rows.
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
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 13),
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
                      const SizedBox(height: 10),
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
                      indent: 62,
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
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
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
                    width: 22,
                    height: 22,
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
                            size: 12,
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
