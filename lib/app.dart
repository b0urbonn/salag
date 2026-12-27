import 'dart:async';
import 'dart:math' as math;

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'core/ai/guardia_ai_models.dart';
import 'core/ai/local_model_manager.dart';
import 'core/card/warning_card_renderer.dart';
import 'core/models/alert_models.dart';
import 'core/models/call_block_models.dart';
import 'core/models/scam_models.dart';
import 'core/models/web_guard_models.dart';
import 'core/platform/android_bridge.dart';
import 'core/pro/pro_entitlement.dart';
import 'core/rules/scam_analyzer.dart';
import 'core/storage/local_store.dart';
import 'screens/alerts_screen.dart';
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
import 'screens/pro_paywall_screen.dart';
import 'screens/result_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/sms_thread_screen.dart';
import 'screens/web_guard_screen.dart';
import 'theme/app_theme.dart';
import 'theme/app_tokens.dart';
import 'widgets/face_region_overlay.dart';
import 'widgets/floating_pill_nav.dart';
import 'widgets/pixel_icon.dart';
import 'widgets/scan_radar_overlay.dart';
import 'package:hinto_muna/widgets/guardia_snack.dart';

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
  late final LocalModelManager _modelManager;
  late final bool _ownsBridge;

  // App-scoped model download state shared across Chat & Settings -> AI Engine
  final ValueNotifier<({String? modelId, double fraction})>
  _modelDownloadState = ValueNotifier((modelId: null, fraction: 0.0));
  ModelDownloadTask? _activeModelDownloadTask;
  final ValueNotifier<int> _downloadedModelsRevision = ValueNotifier<int>(0);

  Future<ScamAnalyzer>? _analyzerFuture;
  ScamAnalyzer? _analyzer;
  StreamSubscription<String>? _shareSubscription;
  MethodChannel? _bubbleScanChannel;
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

  // Unified Alerts hub state (Home upper-right bell + AlertsScreen)
  List<GuardiaAlertItem> _alerts = const [];
  final ValueNotifier<List<GuardiaAlertItem>> _alertsNotifier =
      ValueNotifier<List<GuardiaAlertItem>>(const []);
  int _alertsSeenWatermarkMs = 0;
  final ValueNotifier<int> _alertsSeenWatermarkNotifier = ValueNotifier<int>(0);
  Set<String> _readAlertIds = const <String>{};
  final ValueNotifier<Set<String>> _readAlertIdsNotifier =
      ValueNotifier<Set<String>>(const <String>{});
  List<NativeSmsAlertRecord> _nativeSmsAlerts = const [];
  List<BlockedCallLogEntry> _nativeCallLogs = const [];
  List<WebGuardLogEntry> _nativeWebGuardLogs = const [];

  // Live Call Guard session tracker for exact per-detection & fallback persistence.
  bool _liveSessionActive = false;
  bool _liveSessionSaved = false;
  DateTime? _liveSessionStart;
  int _liveSessionMaxFrames = 0;
  CallGuardUpdate? _liveSessionPeakUpdate;
  String? _liveSessionLatestPreviewPath;
  String? _lastEphemeralPreviewPath;
  final Set<String> _liveSessionDetectionIds = <String>{};
  Future<void> _callGuardSaveQueue = Future<void>.value();
  int _callGuardSaveSeq = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _store = widget.store ?? LocalStore();
    _ownsBridge = widget.androidBridge == null;
    _bridge = widget.androidBridge ?? AndroidBridge();
    // Native -> Dart entry point for the floating bubble's "Scan check"
    // popup: the overlay sends pasted text here so the SAME Dart
    // ScamAnalyzer + history store produce the verdict (single source of
    // truth), then the result is rendered inside the overlay itself.
    _bubbleScanChannel = const MethodChannel(AndroidBridge.bridgeChannelName);
    _bubbleScanChannel!.setMethodCallHandler(_handleBubbleScanMethodCall);
    _warningCardRenderer =
        widget.warningCardRenderer ?? const WarningCardRenderer();
    _modelManager = LocalModelManager();
    _analyzer = widget.analyzer;
    unawaited(ProEntitlement.instance.ensureInitialized());
    unawaited(_syncDistributionEdition());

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
        statusBarIconBrightness: palette.isDark
            ? Brightness.light
            : Brightness.dark,
        statusBarBrightness: palette.isDark
            ? Brightness.dark
            : Brightness.light,
        systemNavigationBarColor: palette.surface,
        systemNavigationBarIconBrightness: palette.isDark
            ? Brightness.light
            : Brightness.dark,
      ),
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(ProEntitlement.instance.refreshDeepfakeQuota());
      unawaited(_checkPendingNavTargets());
      unawaited(_refreshCallGuardStatus());
      unawaited(_refreshWebGuardStatus());
      unawaited(_refreshBackgroundShieldStatuses());
      unawaited(_refreshUnifiedAlerts());
    }
  }

  int get _unreadAlertCount {
    var count = 0;
    for (final item in _alerts) {
      if (!item.countsTowardUnread) continue;
      final ts = item.timestamp.millisecondsSinceEpoch;
      if (ts > _alertsSeenWatermarkMs && !_readAlertIds.contains(item.id)) {
        count++;
      }
    }
    return count;
  }

  void _rebuildUnifiedAlertsFromCurrentState() {
    final merged = buildUnifiedAlerts(
      scanHistory: _history,
      callGuardHistory: _callGuardHistory,
      smsAlerts: _nativeSmsAlerts,
      blockedCalls: _nativeCallLogs,
      webGuardLogs: _nativeWebGuardLogs,
      isTaglish: _settings.language == AppLanguage.taglish,
    );
    _alerts = merged;
    _alertsNotifier.value = merged;
  }

  Future<void> _refreshUnifiedAlerts() async {
    try {
      final results = await Future.wait<Object>([
        _bridge.loadNativeSmsAlerts(),
        _bridge.loadNativeBlockedCallLogs(),
        _bridge.loadWebGuardLogs(),
      ]);
      if (!mounted) return;
      _nativeSmsAlerts = results[0] as List<NativeSmsAlertRecord>;
      _nativeCallLogs = results[1] as List<BlockedCallLogEntry>;
      _nativeWebGuardLogs = results[2] as List<WebGuardLogEntry>;
      _rebuildUnifiedAlertsFromCurrentState();
      if (mounted) setState(() {});
    } catch (_) {
      // Best-effort local alert refresh
    }
  }

  Future<void> _markAlertRead(String id) async {
    if (_readAlertIds.contains(id)) return;
    final next = Set<String>.of(_readAlertIds)..add(id);
    _readAlertIds = Set<String>.unmodifiable(next);
    _readAlertIdsNotifier.value = _readAlertIds;
    if (mounted) setState(() {});
    await _store.saveReadAlertIds(_readAlertIds);
  }

  Future<void> _markAllAlertsRead() async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    var latestMs = nowMs;
    for (final item in _alerts) {
      final ts = item.timestamp.millisecondsSinceEpoch;
      if (ts > latestMs) latestMs = ts;
    }
    _alertsSeenWatermarkMs = latestMs;
    _alertsSeenWatermarkNotifier.value = latestMs;
    if (mounted) setState(() {});
    await _store.saveAlertsSeenWatermarkMs(latestMs);
  }

  void _openAlertsScreen() {
    unawaited(_refreshUnifiedAlerts());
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
                  return ValueListenableBuilder<List<GuardiaAlertItem>>(
                    valueListenable: _alertsNotifier,
                    builder: (context, liveAlerts, _) {
                      return ValueListenableBuilder<int>(
                        valueListenable: _alertsSeenWatermarkNotifier,
                        builder: (context, liveWatermark, _) {
                          return ValueListenableBuilder<Set<String>>(
                            valueListenable: _readAlertIdsNotifier,
                            builder: (context, liveReadIds, _) {
                              return AlertsScreen(
                                settings: liveSettings,
                                alerts: liveAlerts,
                                seenWatermarkMs: liveWatermark,
                                readAlertIds: liveReadIds,
                                onRefresh: _refreshUnifiedAlerts,
                                onMarkAllRead: () =>
                                    unawaited(_markAllAlertsRead()),
                                onInspectAlert: (item) =>
                                    unawaited(_handleInspectAlert(item)),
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
          if (mounted) unawaited(_refreshUnifiedAlerts());
        });
  }

  Future<void> _handleInspectAlert(GuardiaAlertItem item) async {
    await _markAlertRead(item.id);
    if (!mounted) return;
    switch (item.source) {
      case AlertSourceType.scan:
        if (item.analysisResult != null) {
          _pushResultScreen(item.analysisResult!);
        }
      case AlertSourceType.sms:
        final sms = item.smsAlert;
        if (sms != null && sms.body.trim().isNotEmpty) {
          await _analyzeAndOpen(
            sms.body,
            senderImpersonationConfirmed: false,
            source: 'sms',
          );
        }
      case AlertSourceType.deepfake:
        final entry = item.callGuardEntry;
        final ctx = _navigatorKey.currentContext;
        if (entry != null && ctx != null && ctx.mounted) {
          await showCallGuardEntryDetailSheet(
            context: ctx,
            entry: entry,
            isTaglish: _settings.language == AppLanguage.taglish,
            hapticsEnabled: _settings.hapticsEnabled,
          );
        } else {
          _openCallGuardScreen();
        }
      case AlertSourceType.callBlock:
        final navigator = _navigatorKey.currentState;
        navigator?.popUntil((route) => route.isFirst);
        if (mounted) setState(() => _tabIndex = 4);
      case AlertSourceType.webGuard:
        _openWebGuard();
    }
  }

  Future<void> _startSharedBrainDownload(LocalLlmModelSpec spec) async {
    if (_modelDownloadState.value.modelId != null) return;
    if (!ProEntitlement.instance.isPro) {
      final gateCtx = _navigatorKey.currentContext;
      if (gateCtx == null || !gateCtx.mounted) return;
      if (!await showProPaywall(
        gateCtx,
        isTaglish: _settings.language == AppLanguage.taglish,
      )) {
        return;
      }
    }
    if (!mounted) return;
    _modelDownloadState.value = (modelId: spec.id, fraction: 0.0);

    final task = _modelManager.startDownload(
      spec,
      hfToken: spec.requiresToken ? _aiConfig.hfToken : null,
      onProgress: (p) {
        if (!mounted) return;
        _modelDownloadState.value = (modelId: spec.id, fraction: p.fraction);
      },
    );
    _activeModelDownloadTask = task;

    try {
      await task.future;
      if (!mounted) return;
      _downloadedModelsRevision.value++;
      await _updateAiConfig(
        _aiConfig.copyWith(
          engineMode: AiEngineMode.local,
          activeModelId: spec.id,
        ),
      );
      final ctx = _navigatorKey.currentContext;
      if (ctx != null && ctx.mounted) {
        final isTl = _settings.language == AppLanguage.taglish;
        showGuardiaSnackBar(
          ctx,
          SnackBar(
            content: Text(
              isTl
                  ? 'Handa na ang ${spec.name} offline!'
                  : '${spec.name} is ready offline!',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      final isCancelled = e.toString().toLowerCase().contains('cancel');
      if (!isCancelled) {
        final ctx = _navigatorKey.currentContext;
        if (ctx != null && ctx.mounted) {
          final isTl = _settings.language == AppLanguage.taglish;
          showGuardiaSnackBar(
            ctx,
            SnackBar(
              content: Text(
                isTl
                    ? 'Hindi na-download ang ${spec.name}. Suriin ang internet o token.'
                    : 'Could not download ${spec.name}. Check your connection or token.',
              ),
            ),
          );
        }
      }
    } finally {
      _activeModelDownloadTask = null;
      if (mounted) {
        _modelDownloadState.value = (modelId: null, fraction: 0.0);
      }
    }
  }

  void _cancelSharedBrainDownload() {
    _activeModelDownloadTask?.cancel();
    _activeModelDownloadTask = null;
    _modelDownloadState.value = (modelId: null, fraction: 0.0);
  }

  Future<void> _deleteSharedModel(LocalLlmModelSpec spec) async {
    final loadedPath = await _bridge.llmGetLoadedModelPath();
    final specPath = await _modelManager.getModelPath(spec);
    if (_aiConfig.activeModelId == spec.id ||
        (loadedPath != null && loadedPath == specPath)) {
      await _bridge.llmUnloadModel();
    }
    await _modelManager.deleteModel(spec);
    if (!mounted) return;
    _downloadedModelsRevision.value++;
    if (_aiConfig.activeModelId == spec.id &&
        _aiConfig.engineMode == AiEngineMode.local) {
      await _updateAiConfig(
        _aiConfig.copyWith(engineMode: AiEngineMode.offline),
      );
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

    final customDomains = blocklist
        .map((r) => r.domain)
        .toList(growable: false);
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

    // Zero-server background auto-refresh of enabled online filterlists (Direct only, once per 24h)
    if (initialStatus.isDirectEdition && webSettings.blockAdsTrackersPack) {
      unawaited(
        _bridge
            .refreshWebGuardFilterLists(onlyIfStaleMs: 24 * 60 * 60 * 1000)
            .then((res) {
              if (mounted && res.updatedCount > 0) {
                unawaited(_refreshWebGuardStatus());
              }
            }),
      );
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
    _lastEphemeralPreviewPath = null;
    _liveSessionDetectionIds.clear();
  }

  void _recordLiveCallFrame(CallGuardUpdate update) {
    _beginLiveSessionIfNeeded(startTime: update.timestamp);
    if (update.framesAnalyzed > _liveSessionMaxFrames) {
      _liveSessionMaxFrames = update.framesAnalyzed;
    }

    // Evict replaced detection snapshot immediately from Flutter's decoded FileImage cache
    if (update.replacedSnapshotPath != null &&
        update.replacedSnapshotPath!.isNotEmpty) {
      evictCallGuardPreviewCache(update.replacedSnapshotPath);
    }

    // Evict superseded ephemeral live viewfinder frame when path rotates
    final nextPreview = update.previewImagePath;
    if (_lastEphemeralPreviewPath != null &&
        _lastEphemeralPreviewPath != nextPreview) {
      final prev = _lastEphemeralPreviewPath!;
      final isPinnedInHistory = _callGuardHistory.any(
        (e) => e.previewImagePath == prev,
      );
      if (!isPinnedInHistory) {
        evictCallGuardPreviewCache(prev);
      }
    }
    _lastEphemeralPreviewPath = nextPreview;

    if (nextPreview != null && nextPreview.isNotEmpty) {
      _liveSessionLatestPreviewPath = nextPreview;
    }

    // Per-detection exact frame upsert: each detected episode saves its own exact
    // frame JPEG paired atomically with that exact frame's faceBox/cropBox/verdict!
    if (update.isDetectionEvent &&
        update.detectionId != null &&
        update.detectionId!.isNotEmpty) {
      final detId = update.detectionId!;
      _liveSessionDetectionIds.add(detId);
      final durationSeconds = _liveSessionStart != null
          ? DateTime.now()
                .difference(_liveSessionStart!)
                .inSeconds
                .clamp(0, 86400)
          : 0;
      final exactPreview =
          update.detectionSnapshotPath ?? update.previewImagePath;
      final detEntry = CallGuardHistoryEntry(
        id: detId,
        source: 'live_call',
        verdict: update.verdict == 'idle' ? 'caution' : update.verdict,
        syntheticPercent: update.syntheticPercent,
        faceDeepfakePercent: update.faceDeepfakePercent,
        aiVideoPercent: update.aiVideoPercent,
        realPercent: update.realPercent,
        faceDetected: update.faceDetected,
        framesAnalyzed: update.framesAnalyzed > 0 ? update.framesAnalyzed : 1,
        durationSeconds: durationSeconds,
        latencyMs: update.latencyMs,
        timestamp: update.timestamp,
        faceBox: update.faceBox,
        cropBox: update.cropBox,
        imageWidth: update.imageWidth,
        imageHeight: update.imageHeight,
        regionLabel: update.regionLabel.isNotEmpty
            ? update.regionLabel
            : 'Face detected',
        captureScope: update.captureScope,
        previewImagePath: exactPreview,
      );
      unawaited(_saveCallGuardEntry(detEntry));
    }

    final currentPeak = _liveSessionPeakUpdate;
    if (currentPeak == null) {
      _liveSessionPeakUpdate = update;
    } else if (update.faceDetected && !currentPeak.faceDetected) {
      _liveSessionPeakUpdate = update;
    } else if (update.faceDetected && currentPeak.faceDetected) {
      final isStrictlyHigher =
          update.syntheticPercent > currentPeak.syntheticPercent;
      final isFreshImageTie =
          update.syntheticPercent == currentPeak.syntheticPercent &&
          nextPreview != null &&
          nextPreview != currentPeak.previewImagePath;
      if (isStrictlyHigher || isFreshImageTie) {
        _liveSessionPeakUpdate = update;
      }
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

    // If distinct per-detection episodes were already persisted with their exact
    // captured frames, skip appending a redundant summary row on session end.
    if (_liveSessionDetectionIds.isNotEmpty ||
        finalUpdate?.hasPersistedDetections == true) {
      _liveSessionSaved = true;
      _resetLiveSessionTracking();
      return;
    }

    final frames = math.max(
      _liveSessionMaxFrames,
      finalUpdate?.framesAnalyzed ?? 0,
    );
    final durationSeconds = _liveSessionStart != null
        ? DateTime.now()
              .difference(_liveSessionStart!)
              .inSeconds
              .clamp(0, 86400)
        : 0;
    final rep = _liveSessionPeakUpdate ?? finalUpdate;
    // Prefer the representative peak frame's own snapshot path so image & faceBox never drift.
    final previewPath =
        (_liveSessionPeakUpdate?.previewImagePath?.isNotEmpty == true
            ? _liveSessionPeakUpdate!.previewImagePath
            : null) ??
        (finalUpdate?.previewImagePath?.isNotEmpty == true
            ? finalUpdate!.previewImagePath
            : null) ??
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
    _lastEphemeralPreviewPath = null;
    _liveSessionDetectionIds.clear();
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
      _lastCallGuardUpdate = (!update.isRunning && update.verdict == 'idle')
          ? null
          : update;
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
          : (result.faceDetected ? 'Face detected' : 'No face found in image'),
      captureScope: result.captureScope.isNotEmpty
          ? result.captureScope
          : 'Photo / Screenshot',
      previewImagePath: result.previewImagePath,
    );
    unawaited(_saveCallGuardEntry(entry));
  }

  Future<void> _saveCallGuardEntry(CallGuardHistoryEntry entry) async {
    final seq = ++_callGuardSaveSeq;
    // Optimistically update in-memory history before async persistence so
    // immediate alert-detail routing ("Show alert result") never races behind
    // SharedPreferences I/O.
    final optimistic = List<CallGuardHistoryEntry>.of(_callGuardHistory);
    if (entry.id.isNotEmpty) {
      optimistic.removeWhere((item) => item.id == entry.id);
    }
    optimistic.insert(0, entry);
    final cap = ProEntitlement.instance.isPro
        ? ProEntitlement.callGuardHistoryCapPro
        : ProEntitlement.callGuardHistoryCapFree;
    if (optimistic.length > cap) {
      optimistic.removeRange(cap, optimistic.length);
    }
    final immutableOptimistic = List<CallGuardHistoryEntry>.unmodifiable(
      optimistic,
    );
    if (mounted) {
      _callGuardHistoryNotifier.value = immutableOptimistic;
      _callGuardHistory = immutableOptimistic;
      _rebuildUnifiedAlertsFromCurrentState();
      setState(() {});
    }

    final prev = _callGuardSaveQueue;
    final completer = Completer<void>();
    _callGuardSaveQueue = completer.future;
    try {
      await prev;
      final updated = await _store.saveCallGuardScan(entry);
      if (!mounted || seq != _callGuardSaveSeq) return;
      _callGuardHistoryNotifier.value = updated;
      _callGuardHistory = updated;
      _rebuildUnifiedAlertsFromCurrentState();
      setState(() {});
    } finally {
      completer.complete();
    }
  }

  bool _dispatchBubbleNav(String nav) {
    if (nav == 'start_call_guard') {
      _openCallGuardScreen(autoStart: true);
      return true;
    }
    if (nav == 'open_call_guard') {
      _openCallGuardScreen();
      return true;
    }
    if (nav == 'open_call_guard_alert') {
      _openCallGuardScreen(showAlert: true);
      return true;
    }
    return false;
  }

  Future<void> _checkPendingNavTargets() async {
    final openCallGuard = await _bridge.consumeInitialOpenCallGuard();
    if (!mounted) return;
    if (openCallGuard) {
      _openCallGuardScreen();
      return;
    }
    final bubbleNav = await _bridge.consumeInitialBubbleNav();
    if (!mounted) return;
    if (bubbleNav != null && _dispatchBubbleNav(bubbleNav)) {
      return;
    }
    final smsInspect = await _bridge.consumeInitialSmsAlertInspect();
    if (!mounted) return;
    if (smsInspect != null && smsInspect.body.isNotEmpty) {
      unawaited(_handleSmsAlertInspect(smsInspect.body));
      return;
    }
    final target = await _bridge.consumeInitialSmsTarget();
    if (!mounted || target == null || target.trim().isEmpty) return;
    await _openSmsThreadFromDeepLink(target);
  }

  /// Cold-start route for Floating Bubble taps that launched the app.
  /// Handles `'open_call_guard'`, `'start_call_guard'`, and
  /// `'open_call_guard_alert'`.
  Future<void> _routePendingBubbleNav() async {
    final nav = await _bridge.consumeInitialBubbleNav();
    if (!mounted || nav == null) return;
    _dispatchBubbleNav(nav);
  }

  void _handleIncomingNavEvent(NavIntentEvent event) {
    if (!mounted) return;
    if (event.isOpenCallGuard) {
      setState(() {
        _showOnboarding = false;
        _settingsLoaded = true;
      });
      _openCallGuardScreen();
    } else if (event.isStartCallGuard) {
      setState(() {
        _showOnboarding = false;
        _settingsLoaded = true;
      });
      _openCallGuardScreen(autoStart: true);
    } else if (event.isOpenCallGuardAlert) {
      setState(() {
        _showOnboarding = false;
        _settingsLoaded = true;
      });
      _openCallGuardScreen(showAlert: true);
    } else if (event.isInspectSmsAlert) {
      unawaited(_handleSmsAlertInspect(event.body!));
    } else if (event.isOpenSmsThread) {
      unawaited(_openSmsThreadFromDeepLink(event.address!));
    }
  }

  Future<void> _handleSmsAlertInspect(String body) async {
    final trimmed = body.trim();
    if (trimmed.isEmpty || !mounted) return;
    setState(() {
      _showOnboarding = false;
      _settingsLoaded = true;
    });
    await _analyzeAndOpen(
      trimmed,
      senderImpersonationConfirmed: false,
      source: 'sms',
      replaceExistingResult: true,
    );
  }

  Future<void> _syncDistributionEdition() async {
    try {
      final channel = await _bridge.getDistributionChannel();
      if (channel != 'direct') return;
      ProEntitlement.instance.configureEdition(isDirectEdition: true);
      if (!mounted) return;
      final loadedHistory = await _store.loadHistory();
      final loadedCallHistory = await _store.loadCallGuardHistory();
      if (!mounted) return;
      if (loadedHistory.length != _history.length ||
          loadedCallHistory.length != _callGuardHistory.length) {
        _historyNotifier.value = loadedHistory;
        _callGuardHistoryNotifier.value = loadedCallHistory;
        _history = loadedHistory;
        _callGuardHistory = loadedCallHistory;
        _rebuildUnifiedAlertsFromCurrentState();
        setState(() {});
      }
    } catch (_) {}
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
      _bridge.consumeInitialSmsAlertInspect(),
      _store.loadAlertsSeenWatermarkMs(),
      _store.loadReadAlertIds(),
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
    final initialSmsAlertInspect =
        results[10] as ({String body, String? sender})?;
    final loadedWatermarkMs = results[11] as int;
    final loadedReadAlertIds = results[12] as Set<String>;
    final hasInitialSmsAlertInspect =
        initialSmsAlertInspect != null &&
        initialSmsAlertInspect.body.trim().isNotEmpty;
    final hasInitialShared =
        !hasInitialSmsAlertInspect &&
        initialShared != null &&
        initialShared.trim().isNotEmpty;
    final hasInitialSharedImage =
        !hasInitialSmsAlertInspect &&
        !hasInitialShared &&
        initialSharedImage != null &&
        initialSharedImage.trim().isNotEmpty;
    final hasInitialSmsTarget =
        !hasInitialSmsAlertInspect &&
        !hasInitialShared &&
        !hasInitialSharedImage &&
        !initialOpenCallGuard &&
        initialSmsTarget != null &&
        initialSmsTarget.trim().isNotEmpty;

    final shouldShowOnboarding =
        (hasInitialSmsAlertInspect ||
            hasInitialShared ||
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
    _alertsSeenWatermarkMs = loadedWatermarkMs;
    _alertsSeenWatermarkNotifier.value = loadedWatermarkMs;
    _readAlertIds = loadedReadAlertIds;
    _readAlertIdsNotifier.value = loadedReadAlertIds;
    _history = loadedHistory;
    _callGuardHistory = loadedCallGuardHistory;
    _settings = loadedSettings;
    _rebuildUnifiedAlertsFromCurrentState();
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

    _shareSubscription = _bridge.incomingSharedTextStream.listen(
      _handleIncomingSharedText,
    );
    _shareImageSubscription = _bridge.incomingSharedImageStream.listen(
      _handleIncomingSharedImage,
    );
    _liveSmsSubscription = _bridge.liveSmsEventStream.listen(
      _handleLiveIncomingSms,
    );
    _callGuardSubscription = _bridge.callGuardEventStream.listen(
      _handleCallGuardUpdate,
    );
    _navSubscription = _bridge.incomingNavEventStream.listen(
      _handleIncomingNavEvent,
    );
    unawaited(_initWebGuard());
    unawaited(_refreshUnifiedAlerts());
    // Bubble cold-start nav is consumed after init (not inside the parallel
    // Future.wait) so widget-test fakes and slow platform channels can't
    // stall startup.
    unawaited(_routePendingBubbleNav());

    if (initialOpenCallGuard) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _openCallGuardScreen();
        }
      });
    } else if (hasInitialSmsAlertInspect) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_handleSmsAlertInspect(initialSmsAlertInspect.body));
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
    _history = updated;
    _rebuildUnifiedAlertsFromCurrentState();
    setState(() {});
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
                    modelManager: _modelManager,
                    downloadState: _modelDownloadState,
                    onStartDownload: _startSharedBrainDownload,
                    onCancelDownload: _cancelSharedBrainDownload,
                    onDeleteModel: _deleteSharedModel,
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
        final matchesAddr =
            thread.address.trim() == address ||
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
    // Always evaluate with Dart ScamAnalyzer so SnackBar score/verdict and
    // Inspect ResultScreen are 100% identical (single source of truth in-app).
    final analyzer = await _ensureAnalyzer();
    if (!mounted) return;
    final analysis = analyzer.analyze(
      alert.body,
      senderImpersonationConfirmed: false,
      source: 'sms',
    );
    unawaited(_refreshUnifiedAlerts());
    if (analysis.riskLevel == RiskLevel.high ||
        analysis.riskLevel == RiskLevel.medium) {
      final ctx = _navigatorKey.currentContext;
      if (ctx == null || !ctx.mounted) return;
      final senderLabel = alert.effectiveSender;
      showGuardiaSnackBar(
        ctx,
        SnackBar(
          duration: const Duration(seconds: 6),
          content: Text(
            '${analysis.riskLevel == RiskLevel.high ? 'High scam risk' : 'Suspicious SMS'} (${analysis.score}/100) from $senderLabel',
          ),
          action: SnackBarAction(
            label: 'Inspect',
            onPressed: () {
              unawaited(_saveAndOpenPrecomputedAnalysis(analysis));
            },
          ),
        ),
      );
    }
  }

  Future<void> _saveAndOpenPrecomputedAnalysis(AnalysisResult result) async {
    final updatedHistory = await _store.saveCheck(result);
    if (!mounted) return;
    _historyNotifier.value = updatedHistory;
    _history = updatedHistory;
    _rebuildUnifiedAlertsFromCurrentState();
    setState(() {});
    _pushResultScreen(result);
  }

  /// Handles `bubbleScanText` calls from GuardiaBubbleService. Analyzes the
  /// pasted text with the on-device ScamAnalyzer, persists it to history,
  /// and returns a compact verdict map the native overlay renders.
  Future<Object?> _handleBubbleScanMethodCall(MethodCall call) async {
    if (call.method != 'bubbleScanText') return null;
    final text = (call.arguments as String?)?.trim() ?? '';
    if (text.isEmpty) {
      return const {'score': 0, 'risk': 'low', 'flags': <String>[]};
    }
    try {
      final analyzer = await _ensureAnalyzer();
      final result = analyzer.analyze(text, source: 'bubble');
      final history = await _store.saveCheck(result);
      if (mounted) {
        _historyNotifier.value = history;
        _history = history;
        _rebuildUnifiedAlertsFromCurrentState();
        setState(() {});
      }
      return {
        'score': result.score,
        'risk': result.riskLevel.name,
        'flags': result.flags.take(3).map((f) => f.title).toList(),
      };
    } catch (_) {
      return const {'error': 'analysis_failed'};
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
      final Future<void>? pulseFuture =
          (_settings.scanAnimationEnabled &&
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
      _history = updatedHistory;
      _rebuildUnifiedAlertsFromCurrentState();
      setState(() {});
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
      _history = nextHistory;
      _rebuildUnifiedAlertsFromCurrentState();
      setState(() {});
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
    unawaited(_pushPhoneAdwareGuard(navigator, navigator.context));
  }

  Future<void> _pushPhoneAdwareGuard(
    NavigatorState navigator,
    BuildContext gateCtx,
  ) async {
    if (!await showProPaywall(
      gateCtx,
      isTaglish: _settings.language == AppLanguage.taglish,
    )) {
      return;
    }
    if (!mounted) return;
    await navigator.push(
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

  void _openEmergencyRescue({String? scenarioId, String? suspiciousDomain}) {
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

  void _openHistoryScreen({HistoryFilter initialFilter = HistoryFilter.all}) {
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

  int _callGuardAutoStartNonce = 0;
  int _callGuardAlertDetailNonce = 0;

  void _openCallGuardScreen({bool autoStart = false, bool showAlert = false}) {
    final navigator = _navigatorKey.currentState;
    if (navigator == null) return;
    navigator.popUntil((route) => route.isFirst);
    if (!mounted) return;
    setState(() {
      _showOnboarding = false;
      _settingsLoaded = true;
      _tabIndex = 2;
      if (autoStart) {
        // Floating Bubble "Start detection": bump the nonce so the embedded
        // CallGuardScreen runs its normal quota-gated start flow.
        _callGuardAutoStartNonce++;
      }
      if (showAlert) {
        // Floating Bubble "Show alert result": bump the nonce so the
        // embedded CallGuardScreen opens the latest detected entry.
        _callGuardAlertDetailNonce++;
      }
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
        ? (settings.lastOpenDate == key(now.subtract(const Duration(days: 1)))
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
    _history = next;
    _rebuildUnifiedAlertsFromCurrentState();
    setState(() {});
  }

  Future<void> _deleteCallGuardHistoryItem(CallGuardHistoryEntry entry) async {
    _callGuardSaveSeq++;
    final next = await _store.deleteCallGuardScan(entry.id);
    final previewPath = entry.previewImagePath;
    if (previewPath != null && previewPath.isNotEmpty) {
      evictCallGuardPreviewCache(previewPath);
      unawaited(_bridge.deleteCallGuardPreview(previewPath));
    }
    if (!mounted) return;
    _callGuardHistoryNotifier.value = next;
    _callGuardHistory = next;
    _rebuildUnifiedAlertsFromCurrentState();
    setState(() {});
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
      _callGuardSaveSeq++;
      futures.add(
        _store
            .deleteCallGuardScans(callGuardEntries.map((e) => e.id))
            .then((updated) => nextCallGuard = updated),
      );
      for (final entry in callGuardEntries) {
        final previewPath = entry.previewImagePath;
        if (previewPath != null && previewPath.isNotEmpty) {
          evictCallGuardPreviewCache(previewPath);
          unawaited(_bridge.deleteCallGuardPreview(previewPath));
        }
      }
    }
    await Future.wait(futures);
    if (!mounted) return;
    if (nextText != null) {
      _historyNotifier.value = nextText!;
      _history = nextText!;
    }
    if (nextCallGuard != null) {
      _callGuardHistoryNotifier.value = nextCallGuard!;
      _callGuardHistory = nextCallGuard!;
    }
    _rebuildUnifiedAlertsFromCurrentState();
    setState(() {});
  }

  Future<void> _clearAllHistory() async {
    _callGuardSaveSeq++;
    for (final entry in _callGuardHistory) {
      evictCallGuardPreviewCache(entry.previewImagePath);
    }
    await Future.wait([_store.clearHistory(), _store.clearCallGuardHistory()]);
    unawaited(_bridge.clearCallGuardPreviews());
    if (!mounted) return;
    _historyNotifier.value = const [];
    _callGuardHistoryNotifier.value = const [];
    _history = const [];
    _callGuardHistory = const [];
    _rebuildUnifiedAlertsFromCurrentState();
    setState(() {});
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _bubbleScanChannel?.setMethodCallHandler(null);
    _bubbleScanChannel = null;
    _activeModelDownloadTask?.cancel();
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
    _modelDownloadState.dispose();
    _downloadedModelsRevision.dispose();
    _alertsNotifier.dispose();
    _alertsSeenWatermarkNotifier.dispose();
    _readAlertIdsNotifier.dispose();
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
            final callGuardAlert =
                callGuardActive &&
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
                  unawaited(_refreshUnifiedAlerts());
                }
              },
              onSystemBackAtRoot: () {
                if (_tabIndex != 0) {
                  setState(() => _tabIndex = 0);
                } else {
                  // Keep Activity, FlutterEngine, chat & loaded LLM warm in RAM
                  // instead of finishing/recreating the Activity on Back press.
                  unawaited(_bridge.moveTaskToBack());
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
                unreadAlertCount: _unreadAlertCount,
                aiEngineLabel: aiEngineLabel,
                onToggleBigText: _toggleBigTextMode,
                onOpenHistory: () => _openHistoryScreen(),
                onOpenAlerts: _openAlertsScreen,
                onOpenSettings: _openSettingsScreen,
                onSelectTab: (idx) {
                  final clamped = idx.clamp(0, 4);
                  setState(() => _tabIndex = clamped);
                },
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
                onScanImage: (draft) => _pickImageForHomeScan(draftText: draft),
                onScanText: (text) => _analyzeAndOpen(
                  text,
                  senderImpersonationConfirmed: false,
                  source: 'paste',
                ),
              ),
              scamCheckScreen: GuardiaChatScreen(
                settings: _settings,
                aiConfig: _aiConfig,
                aiConfigListenable: _aiConfigNotifier,
                onUpdateAiConfig: _updateAiConfig,
                store: _store,
                androidBridge: _bridge,
                analyzer: _analyzer,
                modelManager: _modelManager,
                downloadState: _modelDownloadState,
                downloadedModelsRevision: _downloadedModelsRevision,
                onStartDownload: _startSharedBrainDownload,
                onCancelDownload: _cancelSharedBrainDownload,
                onDeleteModel: _deleteSharedModel,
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
                autoStartNonce: _callGuardAutoStartNonce,
                alertDetailNonce: _callGuardAlertDetailNonce,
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
      body: const Center(child: GuardiaLogo(size: 52)),
    );
  }
}

class _AppShell extends StatelessWidget {
  const _AppShell({
    super.key,
    required this.tabIndex,
    required this.onTabSelected,
    required this.onSystemBackAtRoot,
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
  final VoidCallback onSystemBackAtRoot;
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
      statusBarIconBrightness: hasDarkTopBar
          ? Brightness.light
          : Brightness.dark,
      statusBarBrightness: hasDarkTopBar ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: palette.surface,
      systemNavigationBarIconBrightness: palette.isDark
          ? Brightness.light
          : Brightness.dark,
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          onSystemBackAtRoot();
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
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
      ),
    );
  }
}
