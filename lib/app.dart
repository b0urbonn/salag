import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/ai/guardia_ai_models.dart';
import 'core/card/warning_card_renderer.dart';
import 'core/models/scam_models.dart';
import 'core/models/web_guard_models.dart';
import 'core/platform/android_bridge.dart';
import 'core/rules/scam_analyzer.dart';
import 'core/storage/local_store.dart';
import 'screens/call_block_screen.dart';
import 'screens/call_guard_screen.dart';
import 'screens/emergency_rescue_screen.dart';
import 'screens/guardia_chat_screen.dart';
import 'screens/guardia_engine_screen.dart';
import 'screens/guardia_home_screen.dart';
import 'screens/history_screen.dart';
import 'screens/learn_history_screen.dart';
import 'screens/messages_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/phone_adware_guard_screen.dart';
import 'screens/result_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/sms_thread_screen.dart';
import 'screens/web_guard_screen.dart';
import 'theme/app_theme.dart';
import 'theme/app_tokens.dart';
import 'widgets/floating_pill_nav.dart';
import 'widgets/pixel_icon.dart';
import 'widgets/scan_radar_overlay.dart';

/// Root Guardia application with Carbon Minimal 5-tab navigation
/// (`Home`, `Scam Check`, `Deepfake`, `SMS`, `CallBlock`), unified `History`
/// route (Text + Call/Photo scans), live 4-theme engine, English/Taglish live
/// switching, offline-first persistence, Big-Text scaling, scan pulse, Android
/// share-sheet intake (text & images), and `sms:` deep-link routing.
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

  late final LocalStore _store;
  late final AndroidBridge _bridge;
  late final WarningCardRenderer _warningCardRenderer;
  late final bool _ownsBridge;

  Future<ScamAnalyzer>? _analyzerFuture;
  ScamAnalyzer? _analyzer;
  StreamSubscription<String>? _shareSubscription;
  StreamSubscription<String>? _shareImageSubscription;
  StreamSubscription<LiveSmsAlert>? _liveSmsSubscription;
  StreamSubscription<CallGuardUpdate>? _callGuardSubscription;
  StreamSubscription<NavIntentEvent>? _navSubscription;

  int _tabIndex = 0;
  int _messagesBadgeCount = 0;
  bool _settingsLoaded = false;
  bool _showOnboarding = false;
  bool _isAnalyzing = false;
  GuardiaAiConfig _aiConfig = const GuardiaAiConfig();
  final ValueNotifier<GuardiaAiConfig> _aiConfigNotifier =
      ValueNotifier<GuardiaAiConfig>(const GuardiaAiConfig());
  GuardiaChatForward? _pendingChatForward;
  CallGuardStatus _callGuardStatus = const CallGuardStatus();
  CallGuardUpdate? _lastCallGuardUpdate;
  WebGuardStatus _webGuardStatus = const WebGuardStatus();
  final ValueNotifier<WebGuardStatus> _webGuardStatusNotifier =
      ValueNotifier<WebGuardStatus>(const WebGuardStatus());
  bool _callBlockActive = false;
  bool _smsShieldActive = false;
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
      unawaited(_checkPendingNavTargets());
      unawaited(_refreshCallGuardStatus());
      unawaited(_refreshWebGuardStatus());
      unawaited(_refreshBackgroundShieldStatuses());
    }
  }

  Future<void> _refreshBackgroundShieldStatuses() async {
    final results = await Future.wait<Object>([
      _bridge.getCallScreeningStatus(),
      _bridge.getSmsStatus(),
    ]);
    if (!mounted) return;
    final callScreen = results[0] as CallScreeningStatus;
    final sms = results[1] as SmsGuardStatus;
    final nextCallBlock = callScreen.isDefaultScreening;
    final nextSmsShield = sms.isDefaultSms || sms.hasSmsPermissions;
    if (nextCallBlock != _callBlockActive ||
        nextSmsShield != _smsShieldActive) {
      setState(() {
        _callBlockActive = nextCallBlock;
        _smsShieldActive = nextSmsShield;
      });
    }
  }

  Future<void> _pickImageForHomeScan({String? draftText}) async {
    final path = await _bridge.pickChatImage();
    if (!mounted || path == null || path.isEmpty) return;
    final trimmedDraft = draftText?.trim();
    _forwardToChat(
      text: (trimmedDraft != null && trimmedDraft.isNotEmpty)
          ? trimmedDraft
          : null,
      imagePath: path,
      autoSend: false,
    );
  }

  Future<void> _refreshWebGuardStatus() async {
    final status = await _bridge.getWebGuardStatus();
    if (!mounted) return;
    _webGuardStatusNotifier.value = status;
    setState(() => _webGuardStatus = status);
  }

  Future<void> _initWebGuard() async {
    final results = await Future.wait<Object>([
      _store.loadWebGuardSettings(),
      _store.loadWebGuardBlocklist(),
      _store.loadWebGuardAllowlist(),
      _bridge.getWebGuardStatus(),
    ]);
    if (!mounted) return;
    final webSettings = results[0] as WebGuardSettings;
    final blocklist = results[1] as List<WebGuardRule>;
    final allowlist = results[2] as List<String>;
    final initialStatus = results[3] as WebGuardStatus;

    _webGuardStatusNotifier.value = initialStatus;
    setState(() => _webGuardStatus = initialStatus);
    unawaited(_refreshBackgroundShieldStatuses());

    final customDomains =
        blocklist.map((r) => r.domain).toList(growable: false);
    final gamblingDomains = webSettings.blockGamblingPack
        ? kGamblingPresetDomains
        : const <String>[];
    final focusDomains = computeFocusDomains(webSettings.focusSocialIds);
    final effectiveAllowlist = buildEffectiveWebGuardAllowlist(
      userAllowlist: allowlist,
      officialDomains: kBundledOfficialPhDomains,
      customBlockedDomains: customDomains,
      focusBlockedDomains: focusDomains,
    );
    await _bridge.syncWebGuardConfig(
      customDomains: customDomains,
      gamblingDomains: gamblingDomains,
      focusDomains: focusDomains,
      allowlistDomains: effectiveAllowlist,
      blockGamblingPack: webSettings.blockGamblingPack,
      blockScamDgaPack: webSettings.blockScamDgaPack,
      blockAutoInstallPack: webSettings.blockAutoInstallPack,
      blockMalvertisingPack: webSettings.blockMalvertisingPack,
      blockAdsTrackersPack:
          initialStatus.isDirectEdition && webSettings.blockAdsTrackersPack,
    );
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

  Future<void> _checkPendingNavTargets() async {
    final openCallGuard = await _bridge.consumeInitialOpenCallGuard();
    if (!mounted) return;
    if (openCallGuard) {
      _openCallGuardScreen();
      return;
    }
    final target = await _bridge.consumeInitialSmsTarget();
    if (!mounted || target == null || target.trim().isEmpty) return;
    await _openSmsThreadFromDeepLink(target);
  }

  void _handleIncomingNavEvent(NavIntentEvent event) {
    if (!mounted) return;
    if (event.isOpenCallGuard) {
      setState(() {
        _showOnboarding = false;
        _settingsLoaded = true;
      });
      _openCallGuardScreen();
    } else if (event.isOpenSmsThread) {
      unawaited(_openSmsThreadFromDeepLink(event.address!));
    }
  }

  Future<void> _initialize() async {
    _analyzerFuture = _loadAnalyzer();

    final results = await Future.wait<Object?>([
      _analyzerFuture!,
      _store.loadHistory(),
      _store.loadCallGuardHistory(),
      _store.loadSettings(),
      _store.loadAiConfig(),
      _bridge.consumeInitialSharedText(),
      _bridge.consumeInitialSharedImage(),
      _bridge.consumeInitialSmsTarget(),
      _bridge.consumeInitialOpenCallGuard(),
      _bridge.getCallGuardStatus(),
    ]);

    if (!mounted) return;
    final loadedAnalyzer = results[0] as ScamAnalyzer;
    final loadedHistory = results[1] as List<AnalysisResult>;
    final loadedCallGuardHistory = results[2] as List<CallGuardHistoryEntry>;
    final loadedSettings = _applyDailyOpenStreak(results[3] as AppSettings);
    final loadedAiConfig = results[4] as GuardiaAiConfig;
    final initialShared = results[5] as String?;
    final initialSharedImage = results[6] as String?;
    final initialSmsTarget = results[7] as String?;
    final initialOpenCallGuard = results[8] == true;
    final initialCallGuardStatus = results[9] as CallGuardStatus;
    final hasInitialShared =
        initialShared != null && initialShared.trim().isNotEmpty;
    final hasInitialSharedImage = !hasInitialShared &&
        initialSharedImage != null &&
        initialSharedImage.trim().isNotEmpty;
    final hasInitialSmsTarget = !hasInitialShared &&
        !hasInitialSharedImage &&
        !initialOpenCallGuard &&
        initialSmsTarget != null &&
        initialSmsTarget.trim().isNotEmpty;

    final shouldShowOnboarding = (hasInitialShared ||
            hasInitialSharedImage ||
            hasInitialSmsTarget ||
            initialOpenCallGuard)
        ? false
        : widget.skipOnboarding != null
            ? !widget.skipOnboarding!
            : !loadedSettings.onboardingCompleted;

    _settingsNotifier.value = loadedSettings;
    _aiConfigNotifier.value = loadedAiConfig;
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
      _aiConfig = loadedAiConfig;
      _callGuardStatus = initialCallGuardStatus;
      _settingsLoaded = true;
      _showOnboarding = shouldShowOnboarding;
      if (hasInitialSharedImage) {
        _tabIndex = 1;
      } else if (hasInitialSmsTarget) {
        _tabIndex = 3;
      }
    });

    _shareSubscription =
        _bridge.incomingSharedTextStream.listen(_handleIncomingSharedText);
    _shareImageSubscription =
        _bridge.incomingSharedImageStream.listen(_handleIncomingSharedImage);
    _liveSmsSubscription =
        _bridge.liveSmsEventStream.listen(_handleLiveIncomingSms);
    _callGuardSubscription =
        _bridge.callGuardEventStream.listen(_handleCallGuardUpdate);
    _navSubscription =
        _bridge.incomingNavEventStream.listen(_handleIncomingNavEvent);
    unawaited(_initWebGuard());

    if (initialOpenCallGuard) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openCallGuardScreen();
        }
      });
    } else if (hasInitialShared) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _handleIncomingSharedText(initialShared);
        }
      });
    } else if (hasInitialSharedImage) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _handleIncomingSharedImage(initialSharedImage);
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

  void _handleIncomingSharedImage(String imagePath) {
    final trimmed = imagePath.trim();
    if (trimmed.isEmpty || !mounted) return;
    _forwardToChat(imagePath: trimmed, autoSend: false);
  }

  void _forwardToChat({
    String? text,
    String? imagePath,
    AnalysisResult? analysis,
    bool autoSend = true,
  }) {
    final navigator = _navigatorKey.currentState;
    navigator?.popUntil((route) => route.isFirst);
    setState(() {
      _showOnboarding = false;
      _settingsLoaded = true;
      _tabIndex = 1;
      _pendingChatForward = GuardiaChatForward(
        id: 'fwd_${DateTime.now().microsecondsSinceEpoch}',
        text: text,
        imagePath: imagePath,
        precomputedAnalysis: analysis,
        autoSend: autoSend,
      );
    });
  }

  Future<void> _saveChatAnalysisToHistory(AnalysisResult analysis) async {
    final updated = await _store.saveCheck(analysis);
    if (!mounted) return;
    _historyNotifier.value = updated;
    setState(() => _history = updated);
  }

  Future<void> _updateAiConfig(GuardiaAiConfig next) async {
    _aiConfigNotifier.value = next;
    setState(() => _aiConfig = next);
    await _store.saveAiConfig(next);
  }

  void _openSettingsScreen() {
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
                      return ValueListenableBuilder<GuardiaAiConfig>(
                        valueListenable: _aiConfigNotifier,
                        builder: (context, liveAi, _) {
                          return ValueListenableBuilder<WebGuardStatus>(
                            valueListenable: _webGuardStatusNotifier,
                            builder: (context, liveWebGuard, _) {
                              final aiLabel = _aiEngineShortLabel(liveAi);
                              return SettingsScreen(
                                settings: liveSettings,
                                history: liveHistory,
                                callGuardHistory: liveCallHistory,
                                rulesVersion: _analyzer?.rulesVersion,
                                onUpdateSettings: _updateSettings,
                                onClearHistory: _clearAllHistory,
                                onReplayOnboarding: () {
                                  navigator.popUntil((r) => r.isFirst);
                                  _replayOnboarding();
                                },
                                androidBridge: _bridge,
                                store: _store,
                                aiEngineLabel: aiLabel,
                                showBackButton: true,
                                onOpenChat: _openEngineScreenFromSettings,
                                onOpenLearn: _openLearnScreen,
                                onOpenWebGuard: _openWebGuard,
                                onOpenAdwareGuard: _openPhoneAdwareGuard,
                                webGuardActive: liveWebGuard.isRunning,
                                webGuardBlockedCount: liveWebGuard.blockedCount,
                              );
                            },
                          );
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

  String _aiEngineShortLabel(GuardiaAiConfig cfg) {
    return switch (cfg.engineMode) {
      AiEngineMode.offline => 'Offline',
      AiEngineMode.cloud => 'Cloud',
      AiEngineMode.local =>
        findLocalModelSpec(cfg.activeModelId)?.name.split(' ').first ??
            'On-Device',
    };
  }

  void _openEngineScreenFromSettings() {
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
              return ValueListenableBuilder<GuardiaAiConfig>(
                valueListenable: _aiConfigNotifier,
                builder: (context, liveAi, _) {
                  return GuardiaEngineScreen(
                    settings: liveSettings,
                    config: liveAi,
                    onUpdateConfig: _updateAiConfig,
                    androidBridge: _bridge,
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

  void _openWebGuard() {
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
              return WebGuardScreen(
                settings: liveSettings,
                store: _store,
                androidBridge: _bridge,
                officialDomains: kBundledOfficialPhDomains,
                onOpenAdwareGuard: _openPhoneAdwareGuard,
                onStatusChanged: (status) {
                  if (!mounted) return;
                  _webGuardStatusNotifier.value = status;
                  setState(() => _webGuardStatus = status);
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
    )
        .then((_) {
      if (mounted) unawaited(_refreshWebGuardStatus());
    });
  }

  void _openLearnScreen() {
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
              return LearnScreen(
                settings: liveSettings,
                showBackButton: true,
                onTrySampleScam: (sample) {
                  navigator.pop();
                  _runSampleScam(sample);
                },
                onUpdateSettings: _updateSettings,
                onOpenEmergencyRescue: () => _openEmergencyRescue(),
                onOpenCallGuard: _openCallGuardScreen,
                androidBridge: _bridge,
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

  Future<void> _openSmsThreadFromDeepLink(String rawAddress) async {
    final address = rawAddress.trim();
    if (address.isEmpty || !mounted) return;

    final analyzer = await _ensureAnalyzer();
    final status = await _bridge.getSmsStatus();
    if (!mounted) return;

    String? contactName;
    int? matchedThreadId;
    if (status.hasSmsPermissions) {
      final threads = await _bridge.loadSmsThreads();
      final targetDigits = address.replaceAll(RegExp(r'[^0-9]'), '');
      for (final thread in threads) {
        final tDigits = thread.address.replaceAll(RegExp(r'[^0-9]'), '');
        final matchesAddr = thread.address.trim() == address ||
            (targetDigits.length >= 10 &&
                tDigits.length >= 10 &&
                targetDigits.substring(targetDigits.length - 10) ==
                    tDigits.substring(tDigits.length - 10));
        if (matchesAddr) {
          matchedThreadId = thread.threadId > 0 ? thread.threadId : null;
          if (thread.contactName != null &&
              thread.contactName!.trim().isNotEmpty) {
            contactName = thread.contactName!.trim();
          }
          break;
        }
      }
    }
    if (!mounted) return;

    setState(() {
      _tabIndex = 3;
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
                threadId: matchedThreadId,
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

    if (mounted) {
      setState(() {
        _tabIndex = 1;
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

  Future<void> _runSampleScam(SampleScamItem sample) async {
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
                onCheckAnother: _goToScamCheckTab,
                onOpenEmergencyRescue: _openEmergencyRescue,
                onAskAiToExplain: (res) {
                  _forwardToChat(
                    text: res.originalText,
                    analysis: res,
                    autoSend: true,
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

  void _openPhoneAdwareGuard() {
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
              return PhoneAdwareGuardScreen(
                settings: liveSettings,
                androidBridge: _bridge,
                onOpenWebGuard: _openWebGuard,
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
                        onDeleteBulkHistory: _deleteBulkHistoryItems,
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
    navigator?.popUntil((route) => route.isFirst);
    if (!mounted) return;
    setState(() {
      _showOnboarding = false;
      _settingsLoaded = true;
      _tabIndex = 2;
    });
  }

  void _goToScamCheckTab() {
    setState(() => _tabIndex = 1);
  }

  /// Counts one app open per calendar day toward the Home streak badge.
  AppSettings _applyDailyOpenStreak(AppSettings settings) {
    final now = DateTime.now();
    String key(DateTime d) =>
        '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    final todayKey = key(now);
    final isNewDay = settings.lastOpenDate != todayKey;
    final streak = isNewDay
        ? (settings.lastOpenDate ==
                key(now.subtract(const Duration(days: 1)))
            ? settings.streakDays + 1
            : 1)
        : settings.streakDays;

    var dates = List<String>.of(settings.openDates);
    final hadToday = dates.contains(todayKey);
    if (!hadToday) {
      dates.add(todayKey);
      dates.sort();
      if (dates.length > 14) dates = dates.sublist(dates.length - 14);
    }
    if (!isNewDay && hadToday) return settings;

    final updated = settings.copyWith(
      streakDays: streak,
      lastOpenDate: todayKey,
      openDates: dates,
    );
    unawaited(_store.saveSettings(updated));
    return updated;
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

  Future<void> _deleteBulkHistoryItems({
    required List<String> textIds,
    required List<CallGuardHistoryEntry> callGuardEntries,
  }) async {
    List<AnalysisResult>? nextText;
    List<CallGuardHistoryEntry>? nextCallGuard;
    final futures = <Future<void>>[];
    if (textIds.isNotEmpty) {
      futures.add(
        _store.deleteChecks(textIds).then((updated) => nextText = updated),
      );
    }
    if (callGuardEntries.isNotEmpty) {
      futures.add(
        _store
            .deleteCallGuardScans(callGuardEntries.map((e) => e.id))
            .then((updated) => nextCallGuard = updated),
      );
      for (final entry in callGuardEntries) {
        final previewPath = entry.previewImagePath;
        if (previewPath != null && previewPath.isNotEmpty) {
          unawaited(_bridge.deleteCallGuardPreview(previewPath));
        }
      }
    }
    await Future.wait(futures);
    if (!mounted) return;
    setState(() {
      if (nextText != null) {
        _historyNotifier.value = nextText!;
        _history = nextText!;
      }
      if (nextCallGuard != null) {
        _callGuardHistoryNotifier.value = nextCallGuard!;
        _callGuardHistory = nextCallGuard!;
      }
    });
  }

  Future<void> _clearAllHistory() async {
    await Future.wait([
      _store.clearHistory(),
      _store.clearCallGuardHistory(),
    ]);
    unawaited(_bridge.clearCallGuardPreviews());
    unawaited(_bridge.clearChatImages());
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
    _shareImageSubscription?.cancel();
    _liveSmsSubscription?.cancel();
    _callGuardSubscription?.cancel();
    _navSubscription?.cancel();
    _historyNotifier.dispose();
    _callGuardHistoryNotifier.dispose();
    _settingsNotifier.dispose();
    _aiConfigNotifier.dispose();
    _webGuardStatusNotifier.dispose();
    if (_ownsBridge) {
      _bridge.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Guardia',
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
            final aiEngineLabel = _aiEngineShortLabel(_aiConfig);
            activeRoot = _AppShell(
              key: const ValueKey('app_shell'),
              tabIndex: _tabIndex.clamp(0, 4),
              onTabSelected: (index) {
                final clamped = index.clamp(0, 4);
                setState(() => _tabIndex = clamped);
                if (clamped == 0) {
                  unawaited(_refreshWebGuardStatus());
                  unawaited(_refreshBackgroundShieldStatuses());
                }
              },
              callGuardActive: callGuardActive,
              callGuardAlert: callGuardAlert,
              messagesBadgeCount: _messagesBadgeCount,
              settings: _settings,
              homeScreen: GuardiaHomeScreen(
                settings: _settings,
                recentHistory: _history,
                historyCount: _history.length + _callGuardHistory.length,
                callGuardActive: callGuardActive,
                callGuardAlert: callGuardAlert,
                smsFlaggedCount: _messagesBadgeCount,
                aiEngineLabel: aiEngineLabel,
                onToggleBigText: _toggleBigTextMode,
                onOpenHistory: () => _openHistoryScreen(),
                onOpenSettings: _openSettingsScreen,
                onSelectTab: (idx) =>
                    setState(() => _tabIndex = idx.clamp(0, 4)),
                onOpenResult: _pushResultScreen,
                onOpenEmergencyRescue: () => _openEmergencyRescue(),
                onOpenLearn: _openLearnScreen,
                webGuardActive: _webGuardStatus.isRunning,
                webGuardBlockedCount: _webGuardStatus.blockedCount,
                webGuardIsDirectEdition: _webGuardStatus.isDirectEdition,
                callBlockActive: _callBlockActive,
                smsShieldActive: _smsShieldActive,
                onOpenWebGuard: _openWebGuard,
                onOpenAdwareGuard: _openPhoneAdwareGuard,
                onScanImage: (draft) =>
                    _pickImageForHomeScan(draftText: draft),
                onScanText: (text) => _analyzeAndOpen(
                  text,
                  senderImpersonationConfirmed: false,
                  source: 'paste',
                ),
              ),
              scamCheckScreen: GuardiaChatScreen(
                settings: _settings,
                aiConfig: _aiConfig,
                onUpdateAiConfig: _updateAiConfig,
                store: _store,
                androidBridge: _bridge,
                analyzer: _analyzer,
                onOpenAnalysisResult: _pushResultScreen,
                onSaveAnalysis: _saveChatAnalysisToHistory,
                onOpenFullScan: (rawText) => _analyzeAndOpen(
                  rawText,
                  senderImpersonationConfirmed: false,
                  source: 'paste',
                ),
                onOpenSettings: _openSettingsScreen,
                pendingForward: _pendingChatForward,
                onConsumeForward: () {
                  if (mounted && _pendingChatForward != null) {
                    setState(() => _pendingChatForward = null);
                  }
                },
              ),
              deepfakeScreen: CallGuardScreen(
                settings: _settings,
                androidBridge: _bridge,
                initialStatus: _callGuardStatus,
                initialUpdate: _lastCallGuardUpdate,
                callGuardHistory: _callGuardHistory,
                showBackButton: false,
                onOpenHistory: () => _openHistoryScreen(),
                onOpenSettings: _openSettingsScreen,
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
              callBlockScreen: CallBlockScreen(
                settings: _settings,
                store: _store,
                androidBridge: _bridge,
                onOpenSettings: _openSettingsScreen,
                onAskAiAboutNumber: (prompt) => _forwardToChat(text: prompt),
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
        child: GuardiaLogo(size: 52),
      ),
    );
  }
}

class _AppShell extends StatelessWidget {
  const _AppShell({
    super.key,
    required this.tabIndex,
    required this.onTabSelected,
    required this.callGuardActive,
    required this.callGuardAlert,
    required this.messagesBadgeCount,
    required this.settings,
    required this.homeScreen,
    required this.scamCheckScreen,
    required this.deepfakeScreen,
    required this.messagesScreen,
    required this.callBlockScreen,
  });

  final int tabIndex;
  final ValueChanged<int> onTabSelected;
  final bool callGuardActive;
  final bool callGuardAlert;
  final int messagesBadgeCount;
  final AppSettings settings;
  final Widget homeScreen;
  final Widget scamCheckScreen;
  final Widget deepfakeScreen;
  final Widget messagesScreen;
  final Widget callBlockScreen;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bool hasDarkTopBar = palette.isDark || tabIndex == 0;
    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness:
          hasDarkTopBar ? Brightness.light : Brightness.dark,
      statusBarBrightness: hasDarkTopBar ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: palette.surface,
      systemNavigationBarIconBrightness:
          palette.isDark ? Brightness.light : Brightness.dark,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        extendBody: false,
        backgroundColor: palette.canvas,
        body: IndexedStack(
          index: tabIndex,
          children: [
            homeScreen,
            scamCheckScreen,
            deepfakeScreen,
            messagesScreen,
            callBlockScreen,
          ],
        ),
        bottomNavigationBar: FloatingPillNav(
          currentIndex: tabIndex,
          onSelected: onTabSelected,
          callGuardActive: callGuardActive,
          callGuardAlert: callGuardAlert,
          messagesBadgeCount: messagesBadgeCount,
          hapticsEnabled: settings.hapticsEnabled,
          language: settings.language,
        ),
      ),
    );
  }
}
