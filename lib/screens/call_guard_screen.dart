import 'dart:async';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/models/scam_models.dart';
import '../core/platform/android_bridge.dart';
import '../theme/app_tokens.dart';
import '../widgets/face_region_overlay.dart';
import '../widgets/pixel_icon.dart';
import '../widgets/spring_button.dart';
import '../widgets/staggered_blur_reveal.dart';
import '../widgets/surface_card.dart';

/// Dedicated on-device Video Call Deepfake Guard screen.
/// Starts Android MediaProjection capture + floating live HUD pill in 1 tap,
/// streams live `CallGuardUpdate` telemetry with annotated face-region overlay,
/// supports one-shot screenshot/photo scans, shows recent call & photo scans,
/// and provides live caller verification prompts.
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

  @override
  State<CallGuardScreen> createState() => _CallGuardScreenState();
}

class _CallGuardScreenState extends State<CallGuardScreen>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late CallGuardStatus _status;
  CallGuardUpdate? _latestUpdate;
  StreamSubscription<CallGuardUpdate>? _updateSubscription;
  late final AnimationController _pulseController;

  bool _isOneShotResult = false;
  bool _isTogglingGuard = false;
  bool _isScanningImage = false;
  bool _isRequestingOverlay = false;

  bool get _isTaglish => widget.settings.language == AppLanguage.taglish;
  bool get _isRunning => _status.isRunning;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _status = widget.initialStatus ?? const CallGuardStatus();
    _latestUpdate = widget.initialUpdate;
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    _updateSubscription =
        widget.androidBridge.callGuardEventStream.listen(_handleStreamUpdate);
    unawaited(_refreshStatus());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPulseAnimation();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshStatus());
    }
  }

  void _syncPulseAnimation() {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (_isRunning && !disableAnimations) {
      if (!_pulseController.isAnimating) {
        _pulseController.repeat(reverse: true);
      }
    } else if (_pulseController.isAnimating) {
      _pulseController.stop();
      _pulseController.value = 0.0;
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
    _syncPulseAnimation();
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
    _syncPulseAnimation();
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
        _syncPulseAnimation();
        widget.onRunningStateChanged?.call(false);
      } else {
        final started = await widget.androidBridge.startCallGuard();
        if (!mounted) return;
        if (started) {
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
          _syncPulseAnimation();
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
      setState(() {
        _latestUpdate = result;
        _isOneShotResult = !_isRunning;
      });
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
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final haptics = widget.settings.hapticsEnabled;
    final isTaglish = _isTaglish;
    final showTelemetry =
        _isRunning || (_isOneShotResult && _latestUpdate != null);
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16.0;
    final recentScans =
        widget.callGuardHistory.take(3).toList(growable: false);

    return Scaffold(
      backgroundColor: palette.canvas,
      body: SafeArea(
        child: Column(
          children: [
            _CallGuardTopBar(
              backLabel: isTaglish ? 'Bumalik' : 'Back',
              title: isTaglish ? 'Bantay sa Video Call' : 'Video Call Guard',
              hapticsEnabled: haptics,
              hasHistory: widget.callGuardHistory.isNotEmpty,
              onOpenHistory: widget.onOpenHistory,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 48),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // 1. Live Deepfake Monitor Hero Card
                        StaggeredBlurReveal(
                          index: 0,
                          child: _MonitorHeroCard(
                            isRunning: _isRunning,
                            isOneShotResult: _isOneShotResult,
                            showTelemetry: showTelemetry,
                            update: _latestUpdate,
                            pulseAnimation: _pulseController,
                            isTaglish: isTaglish,
                            isTogglingGuard: _isTogglingGuard,
                            isScanningImage: _isScanningImage,
                            hapticsEnabled: haptics,
                            onToggleGuard: _handleToggleCallGuard,
                            onPickAndScanImage: _handlePickAndScanImage,
                            onClearOneShot: _clearOneShotResult,
                          ),
                        ),
                        const SizedBox(height: 16),

                        // 2. Floating Pill Setup Card
                        StaggeredBlurReveal(
                          index: 1,
                          child: _OverlaySetupCard(
                            hasOverlayPermission: _status.hasOverlayPermission,
                            isRequesting: _isRequestingOverlay,
                            isTaglish: isTaglish,
                            hapticsEnabled: haptics,
                            stackAction: textScale > 1.45,
                            onAllow: _handleRequestOverlayPermission,
                          ),
                        ),

                        // 3. Compact Recent Call & Photo Scans preview
                        if (recentScans.isNotEmpty) ...[
                          const SizedBox(height: 22),
                          StaggeredBlurReveal(
                            index: 2,
                            child: _RecentCallScansSection(
                              entries: recentScans,
                              isTaglish: isTaglish,
                              hapticsEnabled: haptics,
                              onSeeAll: widget.onOpenHistory,
                              onTapEntry: _openEntryDetail,
                            ),
                          ),
                        ],
                        const SizedBox(height: 22),

                        // 4. Live Caller Verification Prompts
                        StaggeredBlurReveal(
                          index: recentScans.isNotEmpty ? 3 : 2,
                          child: _LiveCallerPromptsSection(
                            isTaglish: isTaglish,
                          ),
                        ),
                        const SizedBox(height: 20),

                        // 5. Honest Quiet Footer Caption
                        StaggeredBlurReveal(
                          index: recentScans.isNotEmpty ? 4 : 3,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text(
                              isTaglish
                                  ? 'Tumatakbo nang lokal sa phone mo. Hindi nagre-record o nag-a-upload ng video. Laging i-verify ang kausap sa live check.'
                                  : 'Runs locally on your device. Video frames are never recorded or uploaded. Always verify unusual callers with a live check.',
                              textAlign: TextAlign.center,
                              style: AppTypography.meta.copyWith(
                                fontSize: 12.5,
                                color: palette.muted,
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
          ],
        ),
      ),
    );
  }
}

class _CallGuardTopBar extends StatelessWidget {
  const _CallGuardTopBar({
    required this.backLabel,
    required this.title,
    required this.hapticsEnabled,
    required this.hasHistory,
    this.onOpenHistory,
  });

  final String backLabel;
  final String title;
  final bool hapticsEnabled;
  final bool hasHistory;
  final VoidCallback? onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Row(
            children: [
              Tooltip(
                message: backLabel,
                child: SpringButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  haptic: hapticsEnabled,
                  borderRadius: AppRadius.borderPill,
                  semanticLabel: backLabel,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: palette.surface,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: palette.line,
                        width: palette.cardBorderWidth,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: PixelIcon(
                      'arrow-right',
                      size: 18,
                      color: palette.ink,
                      flipX: true,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.h2.copyWith(
                    fontSize: 20,
                    color: palette.ink,
                  ),
                ),
              ),
              if (onOpenHistory != null) ...[
                const SizedBox(width: 8),
                Tooltip(
                  message: 'History',
                  child: SpringButton(
                    onPressed: onOpenHistory,
                    haptic: hapticsEnabled,
                    borderRadius: AppRadius.borderPill,
                    semanticLabel: 'History',
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: palette.surface,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: palette.line,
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
                            color: palette.ink,
                          ),
                          if (hasHistory)
                            Positioned(
                              right: -3,
                              top: -3,
                              child: Container(
                                width: 8,
                                height: 8,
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
    );
  }
}

class _MonitorHeroCard extends StatelessWidget {
  const _MonitorHeroCard({
    required this.isRunning,
    required this.isOneShotResult,
    required this.showTelemetry,
    required this.update,
    required this.pulseAnimation,
    required this.isTaglish,
    required this.isTogglingGuard,
    required this.isScanningImage,
    required this.hapticsEnabled,
    required this.onToggleGuard,
    required this.onPickAndScanImage,
    required this.onClearOneShot,
  });

  final bool isRunning;
  final bool isOneShotResult;
  final bool showTelemetry;
  final CallGuardUpdate? update;
  final Animation<double> pulseAnimation;
  final bool isTaglish;
  final bool isTogglingGuard;
  final bool isScanningImage;
  final bool hapticsEnabled;
  final VoidCallback onToggleGuard;
  final VoidCallback onPickAndScanImage;
  final VoidCallback onClearOneShot;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final onDangerInk = palette.isDark ? palette.canvas : palette.surface;
    final visual = showTelemetry
        ? CallGuardVerdictMeta.resolve(
            verdict: update?.verdict ?? 'no_face',
            palette: palette,
            isTaglish: isTaglish,
            isLiveRunning: isRunning,
          )
        : null;

    final int syntheticPercent = (update?.syntheticPercent ?? 0).clamp(0, 100);
    final int filledSegments =
        (visual == null || !visual.hasReading || syntheticPercent == 0)
            ? 0
            : (syntheticPercent / 10).ceil().clamp(1, 10);

    return SurfaceCard(
      radius: 22,
      padding: const EdgeInsets.all(18),
      borderColor: showTelemetry && visual != null
          ? (palette.showDefaultCardBorder ? visual.border : null)
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!showTelemetry) ...[
            // Idle hero state
            Row(
              children: [
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: palette.brandTint,
                    borderRadius: AppRadius.borderMd,
                  ),
                  alignment: Alignment.center,
                  child: PixelIcon(
                    'scan-face',
                    size: 26,
                    color: palette.brand,
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: palette.tint,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: PixelIcon(
                    'video',
                    size: 16,
                    color: palette.muted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              isTaglish
                  ? 'Tukuyin ang deepfake sa video call'
                  : 'Detect deepfakes during video calls',
              style: AppTypography.h2.copyWith(
                fontSize: 21,
                color: palette.ink,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              isTaglish
                  ? 'Nagpapakita ng floating live indicator sa Messenger, WhatsApp, Viber, o Zoom gamit ang on-device neural detector.'
                  : 'Runs a floating live indicator over Messenger, WhatsApp, Viber, or Zoom using our on-device neural detector.',
              style: AppTypography.bodyMuted.copyWith(
                fontSize: 14.5,
                color: palette.muted,
              ),
            ),
          ] else if (visual != null) ...[
            // Active monitoring or one-shot screenshot telemetry state
            Row(
              children: [
                _LivePulseDot(
                  color: visual.accent,
                  animated: isRunning && !disableAnimations,
                  pulseAnimation: pulseAnimation,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isRunning
                        ? (isTaglish ? 'LIVE NA BANTAY' : 'LIVE MONITOR')
                        : (isTaglish ? 'SURI NG LARAWAN' : 'PHOTO SCAN'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.eyebrow.copyWith(
                      color: visual.accent,
                    ),
                  ),
                ),
                if (isRunning && (update?.framesAnalyzed ?? 0) > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: palette.tint,
                      borderRadius: AppRadius.borderPill,
                    ),
                    child: Text(
                      '${update!.framesAnalyzed}f',
                      style: AppTypography.monoSmall.copyWith(
                        color: palette.muted,
                      ),
                    ),
                  )
                else if (isOneShotResult)
                  SpringButton(
                    onPressed: onClearOneShot,
                    haptic: hapticsEnabled,
                    borderRadius: AppRadius.borderPill,
                    semanticLabel: isTaglish ? 'Burahin' : 'Clear',
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      child: Text(
                        isTaglish ? 'Burahin' : 'Clear',
                        style: AppTypography.label.copyWith(
                          fontSize: 12.5,
                          color: palette.muted,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),

            // Annotated Face-Box & Capture Region Overlay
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
              maxHeight: 196,
            ),
            const SizedBox(height: 14),

            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: visual.tint,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: PixelIcon(
                    visual.iconName,
                    size: 21,
                    color: visual.accent,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        visual.label,
                        style: AppTypography.h2.copyWith(
                          fontSize: 22,
                          color: palette.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        visual.guidance,
                        style: AppTypography.meta.copyWith(
                          fontSize: 13,
                          color: palette.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 10-segment synthetic risk meter
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    isTaglish ? 'PANGANIB NA PEKE' : 'SYNTHETIC RISK',
                    style: AppTypography.eyebrow.copyWith(
                      color: visual.accent,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  visual.hasReading ? '$syntheticPercent%' : '--%',
                  style: AppTypography.monoScore.copyWith(
                    color: visual.accent,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Semantics(
              label: visual.hasReading
                  ? 'Synthetic risk $syntheticPercent percent'
                  : visual.label,
              child: Row(
                children: List.generate(10, (index) {
                  final isFilled = index < filledSegments;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: index < 9 ? 4 : 0),
                      child: AnimatedContainer(
                        duration: disableAnimations
                            ? Duration.zero
                            : const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        height: 6,
                        decoration: BoxDecoration(
                          color: isFilled
                              ? visual.accent
                              : visual.accent.withValues(alpha: 0.18),
                          borderRadius: AppRadius.borderPill,
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
            const SizedBox(height: 14),

            // 3-stat mono telemetry strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              decoration: BoxDecoration(
                color: palette.canvas,
                borderRadius: AppRadius.borderMd,
                border: palette.showDefaultCardBorder
                    ? Border.all(
                        color: palette.line,
                        width: palette.cardBorderWidth,
                      )
                    : null,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _TelemetryStat(
                      value: update != null
                          ? '${update!.faceDeepfakePercent}%'
                          : '--',
                      label: 'Face Deepfake',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TelemetryStat(
                      value:
                          update != null ? '${update!.aiVideoPercent}%' : '--',
                      label: 'AI Video',
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _TelemetryStat(
                      value: update != null ? '${update!.latencyMs} ms' : '--',
                      label: isTaglish ? 'Bilis' : 'Latency',
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 18),

          // Primary CTA: Start / Stop Call Guard
          PrimaryButton(
            label: isRunning
                ? (isTaglish ? 'Ihinto ang Call Guard' : 'Stop Call Guard')
                : (isTaglish ? 'Simulan ang Call Guard' : 'Start Call Guard'),
            leadingIcon: isRunning ? 'x-circle' : 'video',
            minHeight: 54,
            isLoading: isTogglingGuard,
            backgroundColor: isRunning ? palette.riskHigh : null,
            foregroundColor: isRunning ? onDangerInk : null,
            onPressed: onToggleGuard,
          ),
          const SizedBox(height: 10),

          // Secondary CTA: One-shot Screenshot or Photo scan
          SecondaryButton(
            label: isScanningImage
                ? (isTaglish ? 'Sinusuri ang larawan...' : 'Scanning photo...')
                : (isTaglish
                    ? 'Suriin ang Screenshot o Larawan'
                    : 'Scan a Screenshot or Photo'),
            leadingIcon: 'camera',
            minHeight: 48,
            onPressed: isScanningImage ? null : onPickAndScanImage,
          ),
        ],
      ),
    );
  }
}

class _RecentCallScansSection extends StatelessWidget {
  const _RecentCallScansSection({
    required this.entries,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.onTapEntry,
    this.onSeeAll,
  });

  final List<CallGuardHistoryEntry> entries;
  final bool isTaglish;
  final bool hapticsEnabled;
  final ValueChanged<CallGuardHistoryEntry> onTapEntry;
  final VoidCallback? onSeeAll;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                (isTaglish
                        ? 'MGA HULING CALL AT PHOTO SCAN'
                        : 'RECENT CALL & PHOTO SCANS')
                    .toUpperCase(),
                style: AppTypography.eyebrow.copyWith(color: palette.muted),
              ),
            ),
            if (onSeeAll != null)
              SpringButton(
                onPressed: onSeeAll,
                haptic: hapticsEnabled,
                borderRadius: AppRadius.borderPill,
                semanticLabel: isTaglish ? 'Tingnan lahat' : 'See all',
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        isTaglish ? 'Tingnan lahat' : 'See all',
                        style: AppTypography.label.copyWith(
                          fontSize: 13.5,
                          color: palette.brand,
                        ),
                      ),
                      const SizedBox(width: 2),
                      PixelIcon(
                        'chevron-right',
                        size: 15,
                        color: palette.brand,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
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
                      indent: 72,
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

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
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

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              FaceRegionThumbnail(entry: entry, size: 46),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatCallGuardSourceTitle(entry, isTaglish: isTaglish),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.label.copyWith(
                        fontSize: 14,
                        color: palette.ink,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitleText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.meta.copyWith(
                        fontSize: 12.5,
                        color: palette.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: meta.tint,
                  borderRadius: AppRadius.borderPill,
                ),
                child: Text(
                  badgeText,
                  style: AppTypography.monoSmall.copyWith(
                    color: meta.accent,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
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

class _LivePulseDot extends StatelessWidget {
  const _LivePulseDot({
    required this.color,
    required this.animated,
    required this.pulseAnimation,
  });

  final Color color;
  final bool animated;
  final Animation<double> pulseAnimation;

  @override
  Widget build(BuildContext context) {
    if (!animated) {
      return Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
        ),
      );
    }

    return AnimatedBuilder(
      animation: pulseAnimation,
      builder: (context, _) {
        final t = pulseAnimation.value;
        return SizedBox(
          width: 14,
          height: 14,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 8 + (6 * t),
                height: 8 + (6 * t),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.35 * (1 - t)),
                  shape: BoxShape.circle,
                ),
              ),
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TelemetryStat extends StatelessWidget {
  const _TelemetryStat({
    required this.value,
    required this.label,
  });

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: AppTypography.mono.copyWith(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: palette.ink,
            ),
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTypography.meta.copyWith(
            fontSize: 11.5,
            color: palette.muted,
          ),
        ),
      ],
    );
  }
}

class _OverlaySetupCard extends StatelessWidget {
  const _OverlaySetupCard({
    required this.hasOverlayPermission,
    required this.isRequesting,
    required this.isTaglish,
    required this.hapticsEnabled,
    required this.stackAction,
    required this.onAllow,
  });

  final bool hasOverlayPermission;
  final bool isRequesting;
  final bool isTaglish;
  final bool hapticsEnabled;
  final bool stackAction;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final onBrandInk = palette.isDark ? palette.canvas : palette.surface;

    final statusPill = hasOverlayPermission
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
            decoration: BoxDecoration(
              color: palette.riskLowTint,
              borderRadius: AppRadius.borderPill,
              border: Border.all(
                color: palette.riskLowBorder,
                width: palette.cardBorderWidth,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                PixelIcon(
                  'check',
                  size: 13,
                  color: palette.riskLow,
                ),
                const SizedBox(width: 5),
                Text(
                  isTaglish ? 'Naka-on' : 'Enabled',
                  style: AppTypography.label.copyWith(
                    fontSize: 12.5,
                    color: palette.riskLow,
                  ),
                ),
              ],
            ),
          )
        : SpringButton(
            onPressed: isRequesting ? null : onAllow,
            enabled: !isRequesting,
            haptic: hapticsEnabled,
            borderRadius: AppRadius.borderPill,
            semanticLabel: isTaglish ? 'Payagan' : 'Allow',
            child: Container(
              constraints: const BoxConstraints(minHeight: 38),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              decoration: BoxDecoration(
                color: palette.brand,
                borderRadius: AppRadius.borderPill,
              ),
              alignment: Alignment.center,
              child: Text(
                isTaglish ? 'Payagan' : 'Allow',
                style: AppTypography.label.copyWith(
                  fontSize: 13,
                  color: onBrandInk,
                ),
              ),
            ),
          );

    final textBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isTaglish ? 'Floating Pill sa Video Call' : 'Floating Pill Over Calls',
          style: AppTypography.label.copyWith(
            fontSize: 14.5,
            color: palette.ink,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          isTaglish
              ? 'Nagpapakita ng live status badge habang nasa video call'
              : "Shows live status badge while you're in a video call",
          style: AppTypography.meta.copyWith(
            fontSize: 12.5,
            color: palette.muted,
          ),
        ),
      ],
    );

    return SurfaceCard(
      radius: AppRadius.lg,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: hasOverlayPermission
                      ? palette.riskLowTint
                      : palette.brandTint,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: PixelIcon(
                  'layers',
                  size: 19,
                  color:
                      hasOverlayPermission ? palette.riskLow : palette.brand,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(child: textBlock),
              if (!stackAction) ...[
                const SizedBox(width: 10),
                statusPill,
              ],
            ],
          ),
          if (stackAction) ...[
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: statusPill,
            ),
          ],
        ],
      ),
    );
  }
}

class _LiveCallerPromptsSection extends StatelessWidget {
  const _LiveCallerPromptsSection({required this.isTaglish});

  final bool isTaglish;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final prompts = [
      (
        icon: 'scan-face',
        title: isTaglish ? 'Subok ng Pagkaway' : 'Hand-Wave Test',
        body: isTaglish
            ? 'Ipakaway nang mabagal ang kamay sa harap ng mukha. Kumukurap o lumalabo ang live face swap.'
            : 'Ask them to slowly wave a hand across their face. Real-time face swaps flicker or warp.',
      ),
      (
        icon: 'refresh-cw',
        title: isTaglish ? 'Subok ng Paglingon' : 'Side-Profile Test',
        body: isTaglish
            ? 'Ipalingon nang buo patagilid ang ulo. Kadalasang nasisira ang live deepfake sa 90°.'
            : 'Ask them to turn their head fully sideways. Most live deepfakes break at 90°.',
      ),
      (
        icon: 'lock',
        title: isTaglish ? 'Lihim na Tanong' : 'Secret Question',
        body: isTaglish
            ? 'Magtanong ng bagay na tanging totoong kapamilya o kaibigan mo lang ang nakakaalam.'
            : 'Ask something only your real family member or friend would know.',
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          (isTaglish ? 'SUBUKAN ANG KAUSAP NANG LIVE' : 'TEST THE CALLER LIVE')
              .toUpperCase(),
          style: AppTypography.eyebrow.copyWith(color: palette.muted),
        ),
        const SizedBox(height: 10),
        SurfaceCard(
          padding: EdgeInsets.zero,
          radius: AppRadius.lg,
          child: ClipRRect(
            borderRadius: AppRadius.borderLg,
            child: Column(
              children: [
                for (var i = 0; i < prompts.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: 62,
                      color: palette.line,
                    ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            color: palette.brandTint,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: PixelIcon(
                            prompts[i].icon,
                            size: 16,
                            color: palette.brand,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                prompts[i].title,
                                style: AppTypography.label.copyWith(
                                  fontSize: 14.5,
                                  color: palette.ink,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                prompts[i].body,
                                style: AppTypography.meta.copyWith(
                                  fontSize: 13,
                                  color: palette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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
