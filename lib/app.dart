import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/card/warning_card_renderer.dart';
import 'core/models/scam_models.dart';
import 'core/platform/android_bridge.dart';
import 'core/rules/scam_analyzer.dart';
import 'core/storage/local_store.dart';
import 'screens/call_guard_screen.dart';
import 'screens/check_screen.dart';
import 'screens/emergency_rescue_screen.dart';
import 'screens/history_screen.dart';
import 'screens/learn_history_screen.dart';
import 'screens/messages_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/result_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/sms_thread_screen.dart';
import 'theme/app_theme.dart';
import 'theme/app_tokens.dart';
import 'widgets/floating_pill_nav.dart';
import 'widgets/pixel_icon.dart';
import 'widgets/scan_radar_overlay.dart';

/// Root Salag application with 4+1 concentric-notched dock navigation
/// (`Check`, `Messages`, center `Call Guard` orb, `Learn`, `Settings`),
/// unified `History` route (Text + Call/Photo scans), live 4-theme engine,
/// English/Taglish live switching, offline persistence, Big-Text scaling,
/// Bantay radar pulse, Android share-sheet intake, and `sms:` deep-link routing.
class HintoMunaApp extends StatefulWidget {
  const HintoMunaApp({
    super.key,
    this.analyzer,
    this.store,
    this.androidBridge,
    this.warningCardRenderer,
    this.skipOnboarding,
  });

  final ScamAnalyzer? analyzer;
  final LocalStore? store;
  final AndroidBridge? androidBridge;
  final WarningCardRenderer? warningCardRenderer;
  final bool? skipOnboarding;

  @override
  State<HintoMunaApp> createState() => _HintoMunaAppState();
}

class _HintoMunaAppState extends State<HintoMunaApp>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  final TextEditingController _checkController = TextEditingController();

  late final LocalStore _store;
  late final AndroidBridge _bridge;
  late final WarningCardRenderer _warningCardRenderer;
  late final bool _ownsBridge;

  Future<ScamAnalyzer>? _analyzerFuture;
  ScamAnalyzer? _analyzer;
  StreamSubscription<String>? _shareSubscription;
  StreamSubscription<LiveSmsAlert>? _liveSmsSubscription;
  StreamSubscription<CallGuardUpdate>? _callGuardSubscription;

  int _tabIndex = 0;
  int _messagesBadgeCount = 0;
  bool _senderImpersonationConfirmed = false;
  bool _settingsLoaded = false;
  bool _showOnboarding = false;
  bool _isAnalyzing = false;
  CallGuardStatus _callGuardStatus = const CallGuardStatus();
  CallGuardUpdate? _lastCallGuardUpdate;
  List<AnalysisResult> _history = const [];
  final ValueNotifier<List<AnalysisResult>> _historyNotifier =
      ValueNotifier<List<AnalysisResult>>(const []);
  List<CallGuardHistoryEntry> _callGuardHistory = const [];
  final ValueNotifier<List<CallGuardHistoryEntry>> _callGuardHistoryNotifier =
      ValueNotifier<List<CallGuardHistoryEntry>>(const []);
  AppSettings _settings = const AppSettings();
  final ValueNotifier<AppSettings> _settingsNotifier =
      ValueNotifier<AppSettings>(const AppSettings());

  // Live Call Guard session tracker for automatic Unified History persistence.
  bool _liveSessionActive = false;
  bool _liveSessionSaved = false;
  DateTime? _liveSessionStart;
  int _liveSessionMaxFrames = 0;
  CallGuardUpdate? _liveSessionPeakUpdate;
  String? _liveSessionLatestPreviewPath;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store = widget.store ?? LocalStore();
    _ownsBridge = widget.androidBridge == null;
    _bridge = widget.androidBridge ?? AndroidBridge();
    _warningCardRenderer =
        widget.warningCardRenderer ?? const WarningCardRenderer();
    _analyzer = widget.analyzer;

    if (widget.skipOnboarding == true) {
      _settingsLoaded = true;
      _showOnboarding = false;
    } else if (widget.skipOnboarding == false) {
      _settingsLoaded = true;
      _showOnboarding = true;
    }

    _syncSystemUiOverlay(_settings.themeId);
    _initialize();
  }

  void _syncSystemUiOverlay(AppThemeId themeId) {
    final palette = AppPalette.ofId(themeId);
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            palette.isDark ? Brightness.light : Brightness.dark,
        statusBarBrightness:
            palette.isDark ? Brightness.dark : Brightness.light,
        systemNavigationBarColor: palette.surface,
        systemNavigationBarIconBrightness:
            palette.isDark ? Brightness.light : Brightness.dark,
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_checkPendingSmsTarget());
      unawaited(_refreshCallGuardStatus());
    }
  }

  Future<void> _refreshCallGuardStatus() async {
    final status = await _bridge.getCallGuardStatus();
    if (!mounted) return;
    final wasRunning = _callGuardStatus.isRunning;
    if (status.isRunning && !_liveSessionActive) {
      _beginLiveSessionIfNeeded();
    } else if (wasRunning && !status.isRunning) {
      _finalizeLiveSessionIfNeeded();
    }
    setState(() {
      _callGuardStatus = status;
      if (!status.isRunning) {
        _lastCallGuardUpdate = null;
      }
    });
  }

  void _beginLiveSessionIfNeeded({DateTime? startTime}) {
    if (_liveSessionActive) return;
    _liveSessionActive = true;
    _liveSessionSaved = false;
    _liveSessionStart = startTime ?? DateTime.now();
    _liveSessionMaxFrames = 0;
    _liveSessionPeakUpdate = null;
    _liveSessionLatestPreviewPath = null;
  }

  void _recordLiveCallFrame(CallGuardUpdate update) {
    _beginLiveSessionIfNeeded(startTime: update.timestamp);
    if (update.framesAnalyzed > _liveSessionMaxFrames) {
      _liveSessionMaxFrames = update.framesAnalyzed;
    }
    if (update.previewImagePath != null &&
        update.previewImagePath!.isNotEmpty) {
      _liveSessionLatestPreviewPath = update.previewImagePath;
    }
    final currentPeak = _liveSessionPeakUpdate;
    if (currentPeak == null) {
      _liveSessionPeakUpdate = update;
    } else if (update.faceDetected && !currentPeak.faceDetected) {
      _liveSessionPeakUpdate = update;
    } else if (update.faceDetected &&
        currentPeak.faceDetected &&
        update.syntheticPercent >= currentPeak.syntheticPercent) {
      _liveSessionPeakUpdate = update;
    } else if (!currentPeak.faceDetected &&
        update.framesAnalyzed >= currentPeak.framesAnalyzed) {
      _liveSessionPeakUpdate = update;
    }
  }

  void _finalizeLiveSessionIfNeeded({CallGuardUpdate? finalUpdate}) {
    if (_liveSessionSaved) {
      _resetLiveSessionTracking();
      return;
    }
    if (!_liveSessionActive && finalUpdate?.sessionEnded != true) {
      return;
    }

    final frames = math.max(
      _liveSessionMaxFrames,
      finalUpdate?.framesAnalyzed ?? 0,
    );
    final durationSeconds = _liveSessionStart != null
        ? DateTime.now().difference(_liveSessionStart!).inSeconds.clamp(0, 86400)
        : 0;
    final rep = _liveSessionPeakUpdate ?? finalUpdate;
    final previewPath =
        (finalUpdate?.previewImagePath?.isNotEmpty == true
            ? finalUpdate!.previewImagePath
            : null) ??
        _liveSessionPeakUpdate?.previewImagePath ??
        _liveSessionLatestPreviewPath;

    if (frames > 0 || durationSeconds >= 2) {
      _liveSessionSaved = true;
      final verdict = (rep != null && rep.verdict != 'idle')
          ? rep.verdict
          : 'no_face';
      final entry = CallGuardHistoryEntry(
        id: 'cg_live_${DateTime.now().microsecondsSinceEpoch}',
        source: 'live_call',
        verdict: verdict,
        syntheticPercent: rep?.syntheticPercent ?? 0,
        faceDeepfakePercent: rep?.faceDeepfakePercent ?? 0,
        aiVideoPercent: rep?.aiVideoPercent ?? 0,
        realPercent: rep?.realPercent ?? 0,
        faceDetected: rep?.faceDetected ?? false,
        framesAnalyzed: frames,
        durationSeconds: durationSeconds,
        latencyMs: rep?.latencyMs ?? 0,
        timestamp: DateTime.now(),
        faceBox: rep?.faceBox,
        cropBox: rep?.cropBox,
        imageWidth: rep?.imageWidth ?? 0,
        imageHeight: rep?.imageHeight ?? 0,
        regionLabel: (rep != null && rep.regionLabel.isNotEmpty)
            ? rep.regionLabel
            : ((rep?.faceDetected ?? false)
                ? 'Face detected'
                : 'No face detected during call'),
        captureScope: (rep != null && rep.captureScope.isNotEmpty)
            ? rep.captureScope
            : (finalUpdate?.captureScope ?? ''),
        previewImagePath: previewPath,
      );
      unawaited(_saveCallGuardEntry(entry));
    }

    _resetLiveSessionTracking();
  }

  void _resetLiveSessionTracking() {
    _liveSessionActive = false;
    _liveSessionStart = null;
    _liveSessionMaxFrames = 0;
    _liveSessionPeakUpdate = null;
    _liveSessionLatestPreviewPath = null;
  }

  void _handleCallGuardUpdate(CallGuardUpdate update) {
    if (!mounted) return;
    final wasRunning = _callGuardStatus.isRunning;

    if (update.isRunning) {
      _recordLiveCallFrame(update);
    } else if (update.sessionEnded || wasRunning) {
      _finalizeLiveSessionIfNeeded(finalUpdate: update);
    }

    setState(() {
      _lastCallGuardUpdate =
          (!update.isRunning && update.verdict == 'idle') ? null : update;
      _callGuardStatus = CallGuardStatus(
        isRunning: update.isRunning,
        hasOverlayPermission: _callGuardStatus.hasOverlayPermission,
        modelReady: _callGuardStatus.modelReady,
      );
    });
  }

  void _handlePhotoScanCompleted(CallGuardUpdate result) {
    final entry = CallGuardHistoryEntry(
      id: 'cg_photo_${DateTime.now().microsecondsSinceEpoch}',
      source: 'photo_scan',
      verdict: result.verdict == 'idle' ? 'no_face' : result.verdict,
      syntheticPercent: result.syntheticPercent,
      faceDeepfakePercent: result.faceDeepfakePercent,
      aiVideoPercent: result.aiVideoPercent,
      realPercent: result.realPercent,
      faceDetected: result.faceDetected,
      framesAnalyzed: result.framesAnalyzed > 0 ? result.framesAnalyzed : 1,
      durationSeconds: 0,
      latencyMs: result.latencyMs,
      timestamp: result.timestamp,
      faceBox: result.faceBox,
      cropBox: result.cropBox,
      imageWidth: result.imageWidth,
      imageHeight: result.imageHeight,
      regionLabel: result.regionLabel.isNotEmpty
          ? result.regionLabel
          : (result.faceDetected
              ? 'Face detected'
              : 'No face found in image'),
      captureScope: result.captureScope.isNotEmpty
          ? result.captureScope
          : 'Photo / Screenshot',
      previewImagePath: result.previewImagePath,
    );
    unawaited(_saveCallGuardEntry(entry));
  }

  Future<void> _saveCallGuardEntry(CallGuardHistoryEntry entry) async {
    final updated = await _store.saveCallGuardScan(entry);
    if (!mounted) return;
    _callGuardHistoryNotifier.value = updated;
    setState(() => _callGuardHistory = updated);
  }

  Future<void> _checkPendingSmsTarget() async {
    final target = await _bridge.consumeInitialSmsTarget();
    if (!mounted || target == null || target.trim().isEmpty) return;
    await _openSmsThreadFromDeepLink(target);
  }

  Future<void> _initialize() async {
    _analyzerFuture = _loadAnalyzer();

    final results = await Future.wait<Object?>([
      _analyzerFuture!,
      _store.loadHistory(),
      _store.loadCallGuardHistory(),
      _store.loadSettings(),
      _bridge.consumeInitialSharedText(),
      _bridge.consumeInitialSmsTarget(),
      _bridge.getCallGuardStatus(),
    ]);

    if (!mounted) return;
    final loadedAnalyzer = results[0] as ScamAnalyzer;
    final loadedHistory = results[1] as List<AnalysisResult>;
    final loadedCallGuardHistory = results[2] as List<CallGuardHistoryEntry>;
    final loadedSettings = results[3] as AppSettings;
    final initialShared = results[4] as String?;
    final initialSmsTarget = results[5] as String?;
    final initialCallGuardStatus = results[6] as CallGuardStatus;
    final hasInitialShared =
        initialShared != null && initialShared.trim().isNotEmpty;
    final hasInitialSmsTarget = !hasInitialShared &&
        initialSmsTarget != null &&
        initialSmsTarget.trim().isNotEmpty;

    final shouldShowOnboarding = (hasInitialShared || hasInitialSmsTarget)
        ? false
        : widget.skipOnboarding != null
            ? !widget.skipOnboarding!
            : !loadedSettings.onboardingCompleted;

    _settingsNotifier.value = loadedSettings;
    _historyNotifier.value = loadedHistory;
    _callGuardHistoryNotifier.value = loadedCallGuardHistory;
    _syncSystemUiOverlay(loadedSettings.themeId);
    if (initialCallGuardStatus.isRunning) {
      _beginLiveSessionIfNeeded();
    }

    setState(() {
      _analyzer = loadedAnalyzer;
      _history = loadedHistory;
      _callGuardHistory = loadedCallGuardHistory;
      _settings = loadedSettings;
      _callGuardStatus = initialCallGuardStatus;
      _settingsLoaded = true;
      _showOnboarding = shouldShowOnboarding;
      if (hasInitialSmsTarget) {
        _tabIndex = 1;
      }
    });

    _shareSubscription =
        _bridge.incomingSharedTextStream.listen(_handleIncomingSharedText);
    _liveSmsSubscription =
        _bridge.liveSmsEventStream.listen(_handleLiveIncomingSms);
    _callGuardSubscription =
        _bridge.callGuardEventStream.listen(_handleCallGuardUpdate);

    if (hasInitialShared) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _handleIncomingSharedText(initialShared);
        }
      });
    } else if (hasInitialSmsTarget) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openSmsThreadFromDeepLink(initialSmsTarget);
        }
      });
    }
  }

  Future<void> _openSmsThreadFromDeepLink(String rawAddress) async {
    final address = rawAddress.trim();
    if (address.isEmpty || !mounted) return;

    final analyzer = await _ensureAnalyzer();
    final status = await _bridge.getSmsStatus();
    if (!mounted) return;

    String? contactName;
    if (status.hasSmsPermissions) {
      final threads = await _bridge.loadSmsThreads();
      for (final thread in threads) {
        if (thread.address.trim() == address &&
            thread.contactName != null &&
            thread.contactName!.trim().isNotEmpty) {
          contactName = thread.contactName!.trim();
          break;
        }
      }
    }
    if (!mounted) return;

    setState(() {
      _tabIndex = 1;
      _showOnboarding = false;
      _settingsLoaded = true;
    });

    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    navigator.popUntil((route) => route.isFirst);
    navigator.push(
      PageRouteBuilder<void>(
        transitionDuration: AppDurations.pageTransition,
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (context, animation, secondaryAnimation) {
          return ValueListenableBuilder<AppSettings>(
            valueListenable: _settingsNotifier,
            builder: (context, liveSettings, _) {
              return SmsThreadScreen(
                address: address,
                contactName: contactName,
                settings: liveSettings,
                analyzer: analyzer,
                androidBridge: _bridge,
                isDefaultSms: status.isDefaultSms,
                onInspectAnalysis: _pushResultScreen,
              );
            },
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.03),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  Future<ScamAnalyzer> _loadAnalyzer() async {
    if (widget.analyzer != null) return widget.analyzer!;
    try {
      return await ScamAnalyzer.fromAsset();
    } catch (_) {
      return ScamAnalyzer.fromJsonString('{}');
    }
  }

  Future<ScamAnalyzer> _ensureAnalyzer() async {
    if (_analyzer != null) return _analyzer!;
    final loaded = await (_analyzerFuture ?? _loadAnalyzer());
    _analyzer = loaded;
    return loaded;
  }

  Future<void> _handleLiveIncomingSms(LiveSmsAlert alert) async {
    if (!mounted) return;
    if (alert.level == 'high' || alert.level == 'medium') {
      final ctx = _navigatorKey.currentContext;
      if (ctx == null) return;
      ScaffoldMessenger.of(ctx)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 6),
            content: Text(
              '${alert.level == 'high' ? 'High scam risk' : 'Suspicious SMS'} (${alert.score}/100) from ${alert.sender}',
            ),
            action: SnackBarAction(
              label: 'Inspect',
              onPressed: () {
                _analyzeAndOpen(
                  alert.body,
                  senderImpersonationConfirmed: false,
                  source: 'sms',
                );
              },
            ),
          ),
        );
    }
  }

  Future<void> _handleIncomingSharedText(String sharedText) async {
    final trimmed = sharedText.trim();
    if (trimmed.isEmpty) return;

    _checkController.text = trimmed;
    if (mounted) {
      setState(() {
        _senderImpersonationConfirmed = false;
        _tabIndex = 0;
        _showOnboarding = false;
        _settingsLoaded = true;
      });
    }

    await _analyzeAndOpen(
      trimmed,
      senderImpersonationConfirmed: false,
      source: 'share',
      replaceExistingResult: true,
    );
  }

  Future<void> _analyzeCurrentInput() async {
    final text = _checkController.text.trim();
    if (text.isEmpty) return;

    await _analyzeAndOpen(
      text,
      senderImpersonationConfirmed: _senderImpersonationConfirmed,
      source: 'paste',
    );
  }

  Future<void> _runSampleScam(SampleScamItem sample) async {
    _checkController.text = sample.message;
    setState(() {
      _senderImpersonationConfirmed = false;
      _tabIndex = 0;
    });
    await _analyzeAndOpen(
      sample.message,
      senderImpersonationConfirmed: false,
      source: 'sample',
    );
  }

  Future<void> _analyzeAndOpen(
    String rawText, {
    required bool senderImpersonationConfirmed,
    required String source,
    bool replaceExistingResult = false,
  }) async {
    if (_isAnalyzing && source != 'share') return;
    _isAnalyzing = true;
    try {
      final navContext = _navigatorKey.currentContext;
      final Future<void>? pulseFuture = (_settings.scanAnimationEnabled &&
              source != 'share' &&
              navContext != null &&
              navContext.mounted)
          ? showBantayScanPulse(navContext, language: _settings.language)
          : null;

      final analyzer = await _ensureAnalyzer();
      final result = analyzer.analyze(
        rawText,
        senderImpersonationConfirmed: senderImpersonationConfirmed,
        source: source,
      );
      final updatedHistory = await _store.saveCheck(result);

      if (pulseFuture != null) {
        await pulseFuture;
      }
      if (!mounted) return;
      _historyNotifier.value = updatedHistory;
      setState(() {
        _history = updatedHistory;
      });
      _pushResultScreen(result, replaceExisting: replaceExistingResult);
    } finally {
      _isAnalyzing = false;
    }
  }

  Future<AnalysisResult> _reanalyzeWithImpersonation(
    AnalysisResult current,
    bool impersonationConfirmed,
  ) async {
    final analyzer = await _ensureAnalyzer();
    final updated = analyzer.analyze(
      current.originalText,
      senderImpersonationConfirmed: impersonationConfirmed,
      source: current.source,
    );
    await _store.deleteCheck(current.id);
    final nextHistory = await _store.saveCheck(updated);
    if (mounted) {
      _historyNotifier.value = nextHistory;
      setState(() {
        _history = nextHistory;
        if (_checkController.text.trim() == current.originalText.trim()) {
          _senderImpersonationConfirmed = impersonationConfirmed;
        }
      });
    }
    return updated;
  }

  void _pushResultScreen(
    AnalysisResult result, {
    bool replaceExisting = false,
  }) {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    if (replaceExisting) {
      navigator.popUntil((route) => route.isFirst);
    }

    navigator.push(
      PageRouteBuilder<void>(
        transitionDuration: AppDurations.pageTransition,
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (context, animation, secondaryAnimation) {
          return ValueListenableBuilder<AppSettings>(
            valueListenable: _settingsNotifier,
            builder: (context, liveSettings, _) {
              return ResultScreen(
                initialResult: result,
                settings: liveSettings,
                onToggleBigText: _toggleBigTextMode,
                onToggleImpersonation: _reanalyzeWithImpersonation,
                warningCardRenderer: _warningCardRenderer,
                androidBridge: _bridge,
                onCheckAnother: _resetCheckInput,
                onOpenEmergencyRescue: _openEmergencyRescue,
              );
            },
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.03),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  void _openEmergencyRescue({
    String? scenarioId,
    String? suspiciousDomain,
  }) {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;

    navigator.push(
      PageRouteBuilder<void>(
        transitionDuration: AppDurations.pageTransition,
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (context, animation, secondaryAnimation) {
          return ValueListenableBuilder<AppSettings>(
            valueListenable: _settingsNotifier,
            builder: (context, liveSettings, _) {
              return EmergencyRescueScreen(
                settings: liveSettings,
                androidBridge: _bridge,
                initialScenarioId: scenarioId,
                suspiciousDomain: suspiciousDomain,
              );
            },
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.03),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  void _openHistoryScreen({
    HistoryFilter initialFilter = HistoryFilter.all,
  }) {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;

    navigator.push(
      PageRouteBuilder<void>(
        transitionDuration: AppDurations.pageTransition,
        reverseTransitionDuration: const Duration(milliseconds: 220),
        pageBuilder: (context, animation, secondaryAnimation) {
          return ValueListenableBuilder<AppSettings>(
            valueListenable: _settingsNotifier,
            builder: (context, liveSettings, _) {
              return ValueListenableBuilder<List<AnalysisResult>>(
                valueListenable: _historyNotifier,
                builder: (context, liveHistory, _) {
                  return ValueListenableBuilder<List<CallGuardHistoryEntry>>(
                    valueListenable: _callGuardHistoryNotifier,
                    builder: (context, liveCallHistory, _) {
                      return HistoryScreen(
                        history: liveHistory,
                        callGuardHistory: liveCallHistory,
                        settings: liveSettings,
                        showBackButton: true,
                        initialFilter: initialFilter,
                        onOpenResult: _pushResultScreen,
                        onDeleteHistoryItem: _deleteHistoryItem,
                        onDeleteCallGuardItem: _deleteCallGuardHistoryItem,
                        onClearHistory: _clearAllHistory,
                        onClearAllHistory: _clearAllHistory,
                        onGoToCheckTab: () {
                          navigator.popUntil((route) => route.isFirst);
                          if (mounted) {
                            setState(() => _tabIndex = 0);
                          }
                        },
                      );
                    },
                  );
                },
              );
            },
          );
        },
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          if (MediaQuery.disableAnimationsOf(context)) return child;
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.03),
                end: Offset.zero,
              ).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  void _openCallGuardScreen() {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;

    navigator
        .push(
          PageRouteBuilder<void>(
            transitionDuration: AppDurations.pageTransition,
            reverseTransitionDuration: const Duration(milliseconds: 220),
            pageBuilder: (context, animation, secondaryAnimation) {
              return ValueListenableBuilder<AppSettings>(
                valueListenable: _settingsNotifier,
                builder: (context, liveSettings, _) {
                  return ValueListenableBuilder<List<CallGuardHistoryEntry>>(
                    valueListenable: _callGuardHistoryNotifier,
                    builder: (context, liveCallHistory, _) {
                      return CallGuardScreen(
                        settings: liveSettings,
                        androidBridge: _bridge,
                        initialStatus: _callGuardStatus,
                        initialUpdate: _lastCallGuardUpdate,
                        callGuardHistory: liveCallHistory,
                        onOpenHistory: () => _openHistoryScreen(),
                        onPhotoScanCompleted: _handlePhotoScanCompleted,
                        onDeleteCallGuardEntry: _deleteCallGuardHistoryItem,
                        onRunningStateChanged: (running) {
                          if (!mounted) return;
                          if (running) {
                            _beginLiveSessionIfNeeded();
                          } else {
                            _finalizeLiveSessionIfNeeded();
                          }
                          setState(() {
                            _callGuardStatus = CallGuardStatus(
                              isRunning: running,
                              hasOverlayPermission:
                                  _callGuardStatus.hasOverlayPermission,
                              modelReady: _callGuardStatus.modelReady,
                            );
                            if (!running) {
                              _lastCallGuardUpdate = null;
                            }
                          });
                        },
                      );
                    },
                  );
                },
              );
            },
            transitionsBuilder:
                (context, animation, secondaryAnimation, child) {
              if (MediaQuery.disableAnimationsOf(context)) return child;
              final curved = CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
              );
              return FadeTransition(
                opacity: curved,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, 0.04),
                    end: Offset.zero,
                  ).animate(curved),
                  child: child,
                ),
              );
            },
          ),
        )
        .whenComplete(_refreshCallGuardStatus);
  }

  void _resetCheckInput() {
    _checkController.clear();
    setState(() {
      _senderImpersonationConfirmed = false;
      _tabIndex = 0;
    });
  }

  Future<void> _updateSettings(AppSettings next) async {
    final themeChanged = next.themeId != _settings.themeId;
    _settingsNotifier.value = next;
    setState(() => _settings = next);
    if (themeChanged) {
      _syncSystemUiOverlay(next.themeId);
    }
    await _store.saveSettings(next);
  }

  Future<void> _setBigTextMode(bool enabled) async {
    await _updateSettings(_settings.copyWith(bigTextMode: enabled));
  }

  void _toggleBigTextMode() {
    _setBigTextMode(!_settings.bigTextMode);
  }

  Future<void> _completeOnboarding() async {
    final next = _settings.copyWith(onboardingCompleted: true);
    _settingsNotifier.value = next;
    setState(() {
      _settings = next;
      _showOnboarding = false;
    });
    await _store.saveSettings(next);
  }

  void _replayOnboarding() {
    setState(() {
      _showOnboarding = true;
    });
  }

  Future<void> _deleteHistoryItem(String id) async {
    final next = await _store.deleteCheck(id);
    if (!mounted) return;
    _historyNotifier.value = next;
    setState(() => _history = next);
  }

  Future<void> _deleteCallGuardHistoryItem(CallGuardHistoryEntry entry) async {
    final next = await _store.deleteCallGuardScan(entry.id);
    final previewPath = entry.previewImagePath;
    if (previewPath != null && previewPath.isNotEmpty) {
      unawaited(_bridge.deleteCallGuardPreview(previewPath));
    }
    if (!mounted) return;
    _callGuardHistoryNotifier.value = next;
    setState(() => _callGuardHistory = next);
  }

  Future<void> _clearAllHistory() async {
    await Future.wait([
      _store.clearHistory(),
      _store.clearCallGuardHistory(),
    ]);
    unawaited(_bridge.clearCallGuardPreviews());
    if (!mounted) return;
    _historyNotifier.value = const [];
    _callGuardHistoryNotifier.value = const [];
    setState(() {
      _history = const [];
      _callGuardHistory = const [];
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _shareSubscription?.cancel();
    _liveSmsSubscription?.cancel();
    _callGuardSubscription?.cancel();
    _checkController.dispose();
    _historyNotifier.dispose();
    _callGuardHistoryNotifier.dispose();
    _settingsNotifier.dispose();
    if (_ownsBridge) {
      _bridge.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Salag',
      debugShowCheckedModeBanner: false,
      navigatorKey: _navigatorKey,
      theme: AppTheme.forId(_settings.themeId),
      themeAnimationDuration: const Duration(milliseconds: 260),
      themeAnimationCurve: Curves.easeOutCubic,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final baseScale = mq.textScaler.scale(1.0);
        final effectiveScaler = _settings.bigTextMode
            ? TextScaler.linear((baseScale * 1.22).clamp(1.0, 2.0))
            : mq.textScaler;

        return MediaQuery(
          data: mq.copyWith(textScaler: effectiveScaler),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: Builder(
        builder: (homeContext) {
          final disableAnimations = MediaQuery.disableAnimationsOf(homeContext);
          final Widget activeRoot;
          if (!_settingsLoaded) {
            activeRoot = const _StartupHold(key: ValueKey('startup_hold'));
          } else if (_showOnboarding) {
            activeRoot = OnboardingScreen(
              key: const ValueKey('onboarding_screen'),
              settings: _settings,
              onUpdateSettings: _updateSettings,
              onComplete: _completeOnboarding,
            );
          } else {
            final callGuardActive = _callGuardStatus.isRunning;
            final callGuardAlert = callGuardActive &&
                _lastCallGuardUpdate?.verdict == 'deepfake_alert';
            activeRoot = _AppShell(
              key: const ValueKey('app_shell'),
              tabIndex: _tabIndex.clamp(0, 3),
              onTabSelected: (index) =>
                  setState(() => _tabIndex = index.clamp(0, 3)),
              onCenterOrbTap: _openCallGuardScreen,
              callGuardActive: callGuardActive,
              callGuardAlert: callGuardAlert,
              messagesBadgeCount: _messagesBadgeCount,
              settings: _settings,
              checkScreen: CheckScreen(
                textController: _checkController,
                senderImpersonationConfirmed: _senderImpersonationConfirmed,
                onSenderImpersonationChanged: (value) =>
                    setState(() => _senderImpersonationConfirmed = value),
                settings: _settings,
                recentHistory: _history,
                historyCount: _history.length + _callGuardHistory.length,
                onToggleBigText: _toggleBigTextMode,
                onAnalyze: _analyzeCurrentInput,
                onRunSample: _runSampleScam,
                onClearInput: _resetCheckInput,
                onOpenResult: _pushResultScreen,
                onOpenHistory: _openHistoryScreen,
                onViewAllHistory: _openHistoryScreen,
                onOpenEmergencyRescue: () => _openEmergencyRescue(),
              ),
              messagesScreen: MessagesScreen(
                settings: _settings,
                analyzer: _analyzer,
                androidBridge: _bridge,
                onInspectAnalysis: _pushResultScreen,
                onUnreadOrFlaggedCountChanged: (count) {
                  if (mounted && _messagesBadgeCount != count) {
                    setState(() => _messagesBadgeCount = count);
                  }
                },
              ),
              learnScreen: LearnScreen(
                settings: _settings,
                onTrySampleScam: _runSampleScam,
                onUpdateSettings: _updateSettings,
                onOpenEmergencyRescue: () => _openEmergencyRescue(),
                onOpenCallGuard: _openCallGuardScreen,
                androidBridge: _bridge,
              ),
              settingsScreen: SettingsScreen(
                settings: _settings,
                history: _history,
                callGuardHistory: _callGuardHistory,
                onUpdateSettings: _updateSettings,
                onClearHistory: _clearAllHistory,
                onReplayOnboarding: _replayOnboarding,
                androidBridge: _bridge,
              ),
            );
          }

          return AnimatedSwitcher(
            duration: disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 260),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: activeRoot,
          );
        },
      ),
    );
  }
}

class _StartupHold extends StatelessWidget {
  const _StartupHold({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      backgroundColor: palette.canvas,
      body: const Center(
        child: SalagLogo(size: 52),
      ),
    );
  }
}

class _AppShell extends StatelessWidget {
  const _AppShell({
    super.key,
    required this.tabIndex,
    required this.onTabSelected,
    required this.onCenterOrbTap,
    required this.callGuardActive,
    required this.callGuardAlert,
    required this.messagesBadgeCount,
    required this.settings,
    required this.checkScreen,
    required this.messagesScreen,
    required this.learnScreen,
    required this.settingsScreen,
  });

  final int tabIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onCenterOrbTap;
  final bool callGuardActive;
  final bool callGuardAlert;
  final int messagesBadgeCount;
  final AppSettings settings;
  final Widget checkScreen;
  final Widget messagesScreen;
  final Widget learnScreen;
  final Widget settingsScreen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return Scaffold(
      extendBody: true,
      backgroundColor: palette.canvas,
      body: IndexedStack(
        index: tabIndex,
        children: [
          checkScreen,
          messagesScreen,
          learnScreen,
          settingsScreen,
        ],
      ),
      bottomNavigationBar: FloatingPillNav(
        currentIndex: tabIndex,
        onSelected: onTabSelected,
        onCenterOrbTap: onCenterOrbTap,
        callGuardActive: callGuardActive,
        callGuardAlert: callGuardAlert,
        messagesBadgeCount: messagesBadgeCount,
        hapticsEnabled: settings.hapticsEnabled,
        language: settings.language,
      ),
    );
  }
}
