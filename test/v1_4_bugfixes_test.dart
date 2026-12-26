import 'dart:async';
import 'dart:io';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hinto_muna/app.dart';
import 'package:hinto_muna/core/ai/guardia_ai_models.dart';
import 'package:hinto_muna/core/ai/guardia_chat_engine.dart';
import 'package:hinto_muna/core/ai/local_model_manager.dart';
import 'package:hinto_muna/core/models/alert_models.dart';
import 'package:hinto_muna/core/models/call_block_models.dart';
import 'package:hinto_muna/core/models/scam_models.dart';
import 'package:hinto_muna/core/models/web_guard_models.dart';
import 'package:hinto_muna/core/platform/android_bridge.dart';
import 'package:hinto_muna/core/rules/scam_analyzer.dart';
import 'package:hinto_muna/core/storage/local_store.dart';
import 'package:hinto_muna/core/pro/pro_entitlement.dart';
import 'package:hinto_muna/screens/alerts_screen.dart';
import 'package:hinto_muna/screens/call_block_screen.dart';
import 'package:hinto_muna/screens/guardia_engine_screen.dart';
import 'package:hinto_muna/screens/guardia_home_screen.dart';
import 'package:hinto_muna/screens/result_screen.dart';
import 'package:hinto_muna/screens/web_guard_screen.dart';
import 'package:hinto_muna/theme/app_theme.dart';
import 'package:hinto_muna/widgets/engine_selector.dart';
import 'package:hinto_muna/widgets/floating_pill_nav.dart';
import 'package:hinto_muna/widgets/web_guard/web_guard_extensions.dart';

Future<ScamAnalyzer> _loadRealAnalyzer() async {
  final json = File('assets/rules/scam_rules_ph.json').readAsStringSync();
  return ScamAnalyzer.fromJsonString(json);
}

Future<void> _settle(WidgetTester tester, {int ms = 550}) async {
  final steps = (ms / 50).ceil();
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

class _RegressionFakeBridge extends AndroidBridge {
  final StreamController<String> _shareCtrl =
      StreamController<String>.broadcast();
  final StreamController<LiveSmsAlert> _smsCtrl =
      StreamController<LiveSmsAlert>.broadcast();
  final StreamController<CallGuardUpdate> _cgCtrl =
      StreamController<CallGuardUpdate>.broadcast();
  final StreamController<NavIntentEvent> _navCtrl =
      StreamController<NavIntentEvent>.broadcast();
  final StreamController<LlmStreamEvent> _llmCtrl =
      StreamController<LlmStreamEvent>.broadcast();

  bool directEdition = true;
  bool webGuardRunning = true;
  bool llmLoaded = false;
  String? loadedModelPath;
  int llmLoadCalls = 0;
  int llmUnloadCalls = 0;
  int llmResetConversationCalls = 0;
  int moveTaskToBackCalls = 0;
  int requestCallLogPermissionCalls = 0;
  int refreshFilterListsCalls = 0;
  int toggleFilterListCalls = 0;
  int addCustomFilterListCalls = 0;

  CallGuardStatus cgStatus = const CallGuardStatus(modelReady: true);
  CallLogPermissionStatus callLogStatus = const CallLogPermissionStatus(
    supported: true,
    hasPermission: false,
  );
  List<NativeSmsAlertRecord> smsAlerts = const [];
  List<BlockedCallLogEntry> screenedCalls = const [];
  List<BlockedCallLogEntry> deviceCalls = const [];
  List<WebGuardLogEntry> webLogs = const [];
  List<WebGuardFilterListInfo> filterLists = [
    const WebGuardFilterListInfo(
      id: 'hagezi_light',
      name: 'HaGeZi Multi LIGHT',
      description: 'Low-breakage ad & tracker DNS filterlist',
      url: 'https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/domains/light.txt',
      enabled: true,
      isCustom: false,
      domainCount: 42100,
    ),
    const WebGuardFilterListInfo(
      id: 'adguard_dns',
      name: 'AdGuard DNS Filter',
      description: 'Mobile & web ad filterlist',
      url: 'https://adguardteam.github.io/AdGuardSDNSFilter/Filters/filter.txt',
      enabled: false,
      isCustom: false,
      domainCount: 0,
    ),
  ];

  void emitLiveSms(LiveSmsAlert alert) => _smsCtrl.add(alert);

  void emitCallGuardUpdate(CallGuardUpdate update) {
    cgStatus = CallGuardStatus(
      isRunning: update.isRunning,
      hasOverlayPermission: cgStatus.hasOverlayPermission,
      modelReady: cgStatus.modelReady,
    );
    _cgCtrl.add(update);
  }

  void emitNav(NavIntentEvent event) => _navCtrl.add(event);

  @override
  Stream<String> get incomingSharedTextStream => _shareCtrl.stream;
  @override
  Stream<String> get incomingSharedImageStream => const Stream<String>.empty();
  @override
  Stream<LiveSmsAlert> get liveSmsEventStream => _smsCtrl.stream;
  @override
  Stream<CallGuardUpdate> get callGuardEventStream => _cgCtrl.stream;
  @override
  Stream<NavIntentEvent> get incomingNavEventStream => _navCtrl.stream;
  @override
  Stream<LlmStreamEvent> get llmEventStream => _llmCtrl.stream;

  @override
  Future<String?> consumeInitialSharedText() async => null;
  @override
  Future<String?> consumeInitialSharedImage() async => null;
  @override
  Future<String?> consumeInitialSmsTarget() async => null;
  @override
  Future<bool> consumeInitialOpenCallGuard() async => false;
  @override
  Future<({String body, String? sender})?>
      consumeInitialSmsAlertInspect() async => null;
  @override
  Future<CallGuardStatus> getCallGuardStatus() async => cgStatus;
  @override
  Future<SmsGuardStatus> getSmsStatus() async => const SmsGuardStatus();
  @override
  Future<CallScreeningStatus> getCallScreeningStatus() async =>
      const CallScreeningStatus(available: true, isDefaultScreening: true);
  @override
  Future<List<NativeSmsAlertRecord>> loadNativeSmsAlerts() async =>
      List<NativeSmsAlertRecord>.of(smsAlerts);
  @override
  Future<List<BlockedCallLogEntry>> loadNativeBlockedCallLogs() async =>
      List<BlockedCallLogEntry>.of(screenedCalls);
  @override
  Future<CallLogPermissionStatus> getCallLogStatus() async => callLogStatus;
  @override
  Future<CallLogPermissionStatus> requestCallLogPermission() async {
    requestCallLogPermissionCalls++;
    callLogStatus = CallLogPermissionStatus(
      supported: callLogStatus.supported,
      hasPermission: callLogStatus.supported,
    );
    return callLogStatus;
  }

  @override
  Future<List<BlockedCallLogEntry>> loadDeviceCallLogs() async =>
      List<BlockedCallLogEntry>.of(deviceCalls);
  @override
  Future<bool> syncCallBlockConfig({
    required CallBlockSettings settings,
    required List<CallRuleNumber> blocklist,
    required List<CallRuleNumber> approved,
  }) async =>
      true;
  @override
  Future<bool> moveTaskToBack() async {
    moveTaskToBackCalls++;
    return true;
  }

  @override
  Future<LlmDeviceInfo> llmGetDeviceInfo() async => const LlmDeviceInfo(
        totalMemoryBytes: 8 * 1024 * 1024 * 1024,
        availableMemoryBytes: 4 * 1024 * 1024 * 1024,
        availableDiskBytes: 24 * 1024 * 1024 * 1024,
        cpuCores: 8,
        nativeAvailable: true,
      );
  @override
  Future<bool> llmIsModelLoaded() async => llmLoaded;
  @override
  Future<String?> llmGetLoadedModelPath() async {
    if (!llmLoaded) return null;
    return loadedModelPath ??
        '/virtual_models/${kGuardiaLocalModels.first.fileName}';
  }

  @override
  Future<void> llmLoadModel({
    required String modelPath,
    int maxTokens = 0,
    bool enableVision = false,
    String backend = 'auto',
    bool enableSpeculativeDecoding = false,
  }) async {
    llmLoadCalls++;
    llmLoaded = true;
    loadedModelPath = modelPath;
  }

  @override
  Future<void> llmUnloadModel() async {
    llmUnloadCalls++;
    llmLoaded = false;
    loadedModelPath = null;
  }

  @override
  Future<bool> llmResetConversation() async {
    llmResetConversationCalls++;
    return true;
  }

  @override
  Future<String> llmGenerateResponse({
    required String requestId,
    required String prompt,
    String? systemInstruction,
    List<Map<String, String>> history = const [],
    String? imagePath,
    double temperature = 0.4,
    int topK = 40,
    double topP = 0.95,
  }) async {
    _llmCtrl.add(LlmStreamEvent(
      requestId: requestId,
      type: 'token',
      text: 'Safe reply.',
    ));
    _llmCtrl.add(LlmStreamEvent(
      requestId: requestId,
      type: 'done',
      text: 'Safe reply.',
    ));
    return 'Safe reply.';
  }

  @override
  Future<WebGuardStatus> getWebGuardStatus() async => WebGuardStatus(
        isRunning: webGuardRunning,
        vpnPermissionGranted: webGuardRunning,
        blockedCount: webLogs.length,
        activeRuleCount: directEdition ? 70236 : 360,
        fullAdBlockAvailable: directEdition,
        distributionChannel: directEdition ? 'direct' : 'play',
        adsFullRuleCount: directEdition ? 70236 : 0,
        onlineFilterListCount:
            directEdition ? filterLists.where((l) => l.enabled).length : 0,
      );
  @override
  Future<bool> syncWebGuardConfig({
    required List<String> customDomains,
    required List<String> gamblingDomains,
    required List<String> focusDomains,
    required List<String> allowlistDomains,
    required bool blockGamblingPack,
    required bool blockScamDgaPack,
    bool blockAutoInstallPack = true,
    bool blockMalvertisingPack = true,
    bool blockAdsTrackersPack = false,
    int? pauseUntilEpochMs,
  }) async =>
      true;
  @override
  Future<List<WebGuardLogEntry>> loadWebGuardLogs() async =>
      List<WebGuardLogEntry>.of(webLogs);
  @override
  Future<List<WebGuardFilterListInfo>> getWebGuardFilterLists() async =>
      directEdition ? List<WebGuardFilterListInfo>.of(filterLists) : const [];
  @override
  Future<List<WebGuardFilterListInfo>> toggleWebGuardFilterList({
    required String id,
    required bool enabled,
  }) async {
    toggleFilterListCalls++;
    filterLists = [
      for (final l in filterLists)
        if (l.id == id)
          WebGuardFilterListInfo(
            id: l.id,
            name: l.name,
            description: l.description,
            url: l.url,
            enabled: enabled,
            isCustom: l.isCustom,
            domainCount: l.domainCount,
          )
        else
          l,
    ];
    return List<WebGuardFilterListInfo>.of(filterLists);
  }

  @override
  Future<WebGuardFilterListRefreshResult> refreshWebGuardFilterLists({
    String? id,
    int onlyIfStaleMs = 0,
  }) async {
    refreshFilterListsCalls++;
    return WebGuardFilterListRefreshResult(
      supported: directEdition,
      updatedCount: 1,
      unchangedCount: 0,
      failedCount: 0,
      lists: List<WebGuardFilterListInfo>.of(filterLists),
    );
  }

  @override
  Future<({bool ok, String? error, List<WebGuardFilterListInfo> lists})>
      addCustomWebGuardFilterList({
    required String name,
    required String url,
  }) async {
    addCustomFilterListCalls++;
    filterLists = [
      ...filterLists,
      WebGuardFilterListInfo(
        id: 'custom_1',
        name: name,
        url: url,
        enabled: true,
        isCustom: true,
        domainCount: 500,
      ),
    ];
    return (
      ok: true,
      error: null,
      lists: List<WebGuardFilterListInfo>.of(filterLists),
    );
  }

  @override
  void dispose() {
    _shareCtrl.close();
    _smsCtrl.close();
    _cgCtrl.close();
    _navCtrl.close();
    _llmCtrl.close();
    super.dispose();
  }
}

class _FakeModelManager extends LocalModelManager {
  _FakeModelManager({Iterable<String> initialDownloaded = const []})
      : downloadedIds = Set<String>.of(initialDownloaded);

  final Set<String> downloadedIds;
  final Set<String> deletedIds = <String>{};

  @override
  Future<bool> isModelDownloaded(LocalLlmModelSpec spec) async =>
      downloadedIds.contains(spec.id);

  @override
  Future<List<String>> listDownloadedModelIds() async =>
      List<String>.of(downloadedIds);

  @override
  Future<void> deleteModel(LocalLlmModelSpec spec) async {
    deletedIds.add(spec.id);
    downloadedIds.remove(spec.id);
  }

  @override
  Future<String> getModelPath(LocalLlmModelSpec spec) async =>
      '/virtual_models/${spec.fileName}';

  @override
  Future<void> beginLoadAttempt(String backend) async {}

  @override
  Future<void> endLoadAttempt() async {}

  @override
  Future<String?> getCrashedLoadBackend() async => null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    ProEntitlement.instance.debugReset();
    ProEntitlement.instance.debugSetUnlocked(true);
  });

  tearDown(() {
    ProEntitlement.instance.debugReset();
  });

  group('v1.4 Bug Fixes & Feature Regressions', () {
    testWidgets(
      'Bug 1: Live SMS SnackBar uses Dart ScamAnalyzer so Inspect ResultScreen has exact 1:1 score & verdict',
      (tester) async {
        final analyzer = await _loadRealAnalyzer();
        final store = LocalStore();
        await store.saveSettings(
          const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
        );
        final bridge = _RegressionFakeBridge();
        addTearDown(bridge.dispose);

        const scamBody =
            'GCash Alert: Your account is suspended. Verify immediately at https://gcash-verify.xyz and reply OTP 987654.';
        final expected = analyzer.analyze(scamBody, source: 'sms');

        await tester.pumpWidget(
          HintoMunaApp(
            analyzer: analyzer,
            store: store,
            androidBridge: bridge,
            skipOnboarding: true,
          ),
        );
        await _settle(tester);

        // Deliberately emit a mismatched native score (e.g. 70) to prove the
        // in-app live SnackBar evaluates via Dart ScamAnalyzer (single truth).
        bridge.emitLiveSms(
          LiveSmsAlert(
            sender: '+639171112222',
            body: scamBody,
            score: 70,
            level: 'medium',
            timestamp: DateTime.now(),
          ),
        );
        await _settle(tester, ms: 300);

        expect(
          find.textContaining('(${expected.score}/100)'),
          findsOneWidget,
        );

        await tester.tap(find.text('Inspect'));
        await _settle(tester);

        expect(find.byType(ResultScreen), findsOneWidget);
        expect(find.textContaining('${expected.score}'), findsAtLeastNWidgets(1));
      },
    );

    testWidgets(
      'Bug 2: WebGuard Direct unlocks Zero-Server Online Filterlists (toggle, refresh, custom URL) while Play hides them',
      (tester) async {
        final store = LocalStore();

        // Play edition -> zero Online Filterlists card
        final playBridge = _RegressionFakeBridge()..directEdition = false;
        addTearDown(playBridge.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.forId(AppThemeId.sage),
            home: WebGuardScreen(
              settings: const AppSettings(onboardingCompleted: true),
              store: store,
              androidBridge: playBridge,
            ),
          ),
        );
        await _settle(tester);
        await tester.tap(find.text('Packs'));
        await _settle(tester, ms: 250);
        expect(find.byType(WebGuardOnlineFilterListsCard), findsNothing);
        expect(find.text('Online Filterlists (Zero Server)'), findsNothing);

        // Direct edition -> shows Online Filterlists card, supports Update & Toggle
        final directBridge = _RegressionFakeBridge()..directEdition = true;
        addTearDown(directBridge.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.forId(AppThemeId.sage),
            home: WebGuardScreen(
              settings: const AppSettings(onboardingCompleted: true),
              store: store,
              androidBridge: directBridge,
            ),
          ),
        );
        await _settle(tester);
        await tester.tap(find.text('Packs'));
        await _settle(tester, ms: 250);

        final scrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('Online Filterlists (Zero Server)'),
          200,
          scrollable: scrollable,
        );
        await _settle(tester, ms: 200);

        expect(find.byType(WebGuardOnlineFilterListsCard), findsOneWidget);
        expect(find.text('HaGeZi Multi LIGHT'), findsOneWidget);

        await tester.tap(find.text('Update Lists Now'));
        await _settle(tester, ms: 250);
        expect(directBridge.refreshFilterListsCalls, 1);

        // Toggle AdGuard DNS Filter on
        await tester.scrollUntilVisible(
          find.text('AdGuard DNS Filter'),
          150,
          scrollable: scrollable,
        );
        final switches = find.descendant(
          of: find.byType(WebGuardOnlineFilterListsCard),
          matching: find.byType(Switch),
        );
        await tester.tap(switches.at(1));
        await _settle(tester, ms: 250);
        expect(directBridge.toggleFilterListCalls, 1);
      },
    );

    testWidgets(
      'Bug 3a: GuardiaEngineScreen requires confirmation before deleting downloaded models or clearing Gemini key & never unloads on tab switch',
      (tester) async {
        final spec = kGuardiaLocalModels.first;
        final manager = _FakeModelManager(initialDownloaded: [spec.id]);
        final bridge = _RegressionFakeBridge()..llmLoaded = true;
        addTearDown(bridge.dispose);

        var currentConfig = GuardiaAiConfig(
          engineMode: AiEngineMode.local,
          activeModelId: spec.id,
          geminiApiKey: 'AIzaSyTestDummyKeyForUnitTest12345',
          cloudConsentAccepted: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.forId(AppThemeId.sage),
            home: StatefulBuilder(
              builder: (context, setState) {
                return GuardiaEngineScreen(
                  settings: const AppSettings(onboardingCompleted: true),
                  config: currentConfig,
                  androidBridge: bridge,
                  modelManager: manager,
                  onUpdateConfig: (next) {
                    setState(() => currentConfig = next);
                  },
                );
              },
            ),
          ),
        );
        await _settle(tester);

        // Find delete icon button for downloaded model -> Cancel keeps file
        final deleteBtn = find.byTooltip('Delete').first;
        await tester.ensureVisible(deleteBtn);
        await tester.tap(deleteBtn);
        await _settle(tester, ms: 250);

        expect(find.text('Delete local model?'), findsOneWidget);
        await tester.tap(find.text('Cancel'));
        await _settle(tester, ms: 250);
        expect(manager.deletedIds, isEmpty);
        expect(manager.downloadedIds, contains(spec.id));

        // Tap again -> Confirm Delete actually deletes & unloads active model
        await tester.tap(deleteBtn);
        await _settle(tester, ms: 250);
        await tester.tap(find.text('Delete'));
        await _settle(tester, ms: 300);
        expect(manager.deletedIds, contains(spec.id));
        expect(bridge.llmUnloadCalls, 1);

        // Switch panel to Cloud Gemini -> Clear Key requires confirmation
        final unloadBeforeSwitch = bridge.llmUnloadCalls;
        final scrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('On-Device AI').first,
          -200,
          scrollable: scrollable,
        );
        await tester.tap(find.text('On-Device AI').first);
        await _settle(tester, ms: 250);
        await tester.tap(find.text('Cloud Gemini').last);
        await _settle(tester, ms: 250);
        expect(bridge.llmUnloadCalls, unloadBeforeSwitch);

        await tester.scrollUntilVisible(
          find.text('Clear'),
          200,
          scrollable: scrollable,
        );
        await tester.tap(find.text('Clear').first);
        await _settle(tester, ms: 250);
        expect(find.text('Clear Gemini API key?'), findsOneWidget);

        await tester.tap(find.text('Cancel'));
        await _settle(tester, ms: 200);
        expect(currentConfig.geminiApiKey, isNotEmpty);

        await tester.tap(find.text('Clear').first);
        await _settle(tester, ms: 250);
        await tester.tap(find.text('Clear Key'));
        await _settle(tester, ms: 250);
        expect(currentConfig.geminiApiKey, isEmpty);
      },
    );

    test(
      'Bug 3b: GuardiaChatEngine loads once on Turn 1 and skips reload & loading banner on Turn 2 even across screen/engine recreation',
      () async {
        final spec = kGuardiaLocalModels.first;
        final analyzer = await _loadRealAnalyzer();
        final bridge = _RegressionFakeBridge();
        addTearDown(bridge.dispose);
        final manager = _FakeModelManager(initialDownloaded: [spec.id]);

        final turn1Loading = <bool>[];
        final engine1 = GuardiaChatEngine(
          androidBridge: bridge,
          modelManager: manager,
        );

        final res1 = await engine1.reply(
          prompt: 'Hi Guardia, safe ba to?',
          config: GuardiaAiConfig(
            engineMode: AiEngineMode.local,
            activeModelId: spec.id,
          ),
          language: AppLanguage.english,
          history: const [],
          analyzer: analyzer,
          onPartialToken: (_) {},
          onModelLoadingChanged: turn1Loading.add,
        );

        expect(res1.text, 'Safe reply.');
        expect(bridge.llmLoadCalls, 1);
        expect(turn1Loading, [true, false]);

        // Turn 2 on a brand-new GuardiaChatEngine sharing the same AndroidBridge
        // (simulating exiting Chat page and returning): ZERO reload & ZERO banner!
        final turn2Loading = <bool>[];
        final engine2 = GuardiaChatEngine(
          androidBridge: bridge,
          modelManager: manager,
        );
        final res2 = await engine2.reply(
          prompt: 'Thanks Guardia!',
          config: GuardiaAiConfig(
            engineMode: AiEngineMode.local,
            activeModelId: spec.id,
          ),
          language: AppLanguage.english,
          history: const [],
          analyzer: analyzer,
          onPartialToken: (_) {},
          onModelLoadingChanged: turn2Loading.add,
        );

        expect(res2.text, 'Safe reply.');
        expect(bridge.llmLoadCalls, 1);
        expect(turn2Loading, isEmpty);
      },
    );

    testWidgets(
      'Bug 3c: System back press returns non-Home tab to Home, and calls moveTaskToBack on Home to keep LLM & chat warm',
      (tester) async {
        final analyzer = await _loadRealAnalyzer();
        final store = LocalStore();
        await store.saveSettings(
          const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
        );
        final bridge = _RegressionFakeBridge();
        addTearDown(bridge.dispose);

        await tester.pumpWidget(
          HintoMunaApp(
            analyzer: analyzer,
            store: store,
            androidBridge: bridge,
            skipOnboarding: true,
          ),
        );
        await _settle(tester);

        // Switch to Calls tab
        await tester.tap(
          find.descendant(
            of: find.byType(FloatingPillNav),
            matching: find.text('Calls'),
          ),
        );
        await _settle(tester);
        expect(bridge.moveTaskToBackCalls, 0);

        // First system back -> returns to Home tab (does not exit)
        await tester.binding.handlePopRoute();
        await _settle(tester, ms: 250);
        expect(bridge.moveTaskToBackCalls, 0);

        // Second system back on Home -> moveTaskToBack keeps Activity warm
        await tester.binding.handlePopRoute();
        await _settle(tester, ms: 250);
        expect(bridge.moveTaskToBackCalls, 1);
      },
    );

    testWidgets(
      'Bug 4: Home upper-right Alerts bell displays unread badge, opens AlertsScreen, filters, marks all read, and passes 200% font scale',
      (tester) async {
        final analyzer = await _loadRealAnalyzer();
        final store = LocalStore();
        await store.saveSettings(
          const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
        );
        final now = DateTime.now();
        await store.saveCallGuardScan(
          CallGuardHistoryEntry(
            id: 'cg_det_alert_1',
            source: 'live_call',
            verdict: 'deepfake_alert',
            syntheticPercent: 86,
            faceDeepfakePercent: 78,
            aiVideoPercent: 8,
            realPercent: 14,
            faceDetected: true,
            framesAnalyzed: 4,
            durationSeconds: 12,
            latencyMs: 38,
            timestamp: now.subtract(const Duration(minutes: 1)),
            regionLabel: 'Center · 25% of frame',
          ),
        );

        final bridge = _RegressionFakeBridge()
          ..smsAlerts = [
            NativeSmsAlertRecord(
              id: 'sms_alert_1',
              sender: '+639171234567',
              body: 'GCash account locked verify at gcash-verify.xyz',
              score: 88,
              level: 'high',
              timestamp: now.subtract(const Duration(minutes: 2)),
            ),
          ]
          ..screenedCalls = [
            BlockedCallLogEntry(
              id: 'blk_1',
              number: '+855 12 345 678',
              reason: 'High-risk scam country',
              timestamp: now.subtract(const Duration(minutes: 3)),
              wasBlocked: true,
              callType: 'blocked',
            ),
          ];
        addTearDown(bridge.dispose);

        await tester.pumpWidget(
          HintoMunaApp(
            analyzer: analyzer,
            store: store,
            androidBridge: bridge,
            skipOnboarding: true,
          ),
        );
        await _settle(tester);

        // Bell button in Home upper-right with unread badge "3"
        final bellFinder = find.descendant(
          of: find.byType(GuardiaHomeScreen),
          matching: find.byTooltip('Security alerts'),
        );
        expect(bellFinder, findsOneWidget);
        expect(
          find.descendant(of: bellFinder, matching: find.text('3')),
          findsOneWidget,
        );

        // Tap bell -> opens AlertsScreen showing all 3 sources
        await tester.tap(bellFinder);
        await _settle(tester);
        expect(find.byType(AlertsScreen), findsOneWidget);
        expect(find.textContaining('3 unread'), findsOneWidget);

        // Filter to Deepfake -> only deepfake alert shown (SMS & Call filtered out)
        await tester.tap(find.text('Deepfake').first);
        await _settle(tester, ms: 200);
        expect(find.textContaining('86%'), findsAtLeastNWidgets(1));
        expect(find.textContaining('+639171234567'), findsNothing);
        expect(find.textContaining('+855 12 345 678'), findsNothing);

        // Mark all read -> unread badge clears and persisted watermark advances
        await tester.tap(find.text('Mark all read'));
        await _settle(tester, ms: 250);
        expect(find.textContaining('unread'), findsNothing);
        expect(find.text('Mark all read'), findsNothing);
        expect(find.text('3 local alerts on device'), findsOneWidget);
        expect(await store.loadAlertsSeenWatermarkMs(), greaterThan(0));

        await tester.binding.handlePopRoute();
        await _settle(tester);
        expect(
          find.descendant(of: bellFinder, matching: find.text('3')),
          findsNothing,
        );

        // 200% OS font-scale overflow check on AlertsScreen
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });
        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 780),
              textScaler: TextScaler.linear(2.0),
            ),
            child: MaterialApp(
              theme: AppTheme.forId(AppThemeId.sage),
              home: AlertsScreen(
                settings: const AppSettings(bigTextMode: true),
                alerts: buildUnifiedAlerts(
                  scanHistory: const [],
                  callGuardHistory: await store.loadCallGuardHistory(),
                  smsAlerts: bridge.smsAlerts,
                  blockedCalls: bridge.screenedCalls,
                  webGuardLogs: const [],
                  isTaglish: false,
                ),
                seenWatermarkMs: 0,
                readAlertIds: const {},
                onInspectAlert: (_) {},
                onMarkAllRead: () {},
              ),
            ),
          ),
        );
        await _settle(tester);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Bug 5: Deepfake live detections persist distinct matched per-detection frames and never reuse stale captures or duplicate on stop',
      (tester) async {
        final analyzer = await _loadRealAnalyzer();
        final store = LocalStore();
        await store.saveSettings(
          const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
        );
        final bridge = _RegressionFakeBridge();
        addTearDown(bridge.dispose);

        await tester.pumpWidget(
          HintoMunaApp(
            analyzer: analyzer,
            store: store,
            androidBridge: bridge,
            skipOnboarding: true,
          ),
        );
        await _settle(tester);

        final t0 = DateTime(2026, 12, 26, 10, 0, 1);
        // Detection episode #1 (frame 1, Left face)
        bridge.emitCallGuardUpdate(
          CallGuardUpdate(
            isRunning: true,
            verdict: 'deepfake_alert',
            syntheticPercent: 74,
            faceDeepfakePercent: 70,
            aiVideoPercent: 4,
            realPercent: 26,
            faceDetected: true,
            latencyMs: 35,
            framesAnalyzed: 1,
            timestamp: t0,
            faceBox: const NormalizedRectBox(
              left: 0.10,
              top: 0.15,
              right: 0.40,
              bottom: 0.50,
            ),
            imageWidth: 360,
            imageHeight: 720,
            regionLabel: 'Left · 18% of frame',
            captureScope: 'Full screen (360×720)',
            previewImagePath: '/app_private/cg_live_s1_f1.jpg',
            detectionId: 'cg_det_s1_1',
            detectionSnapshotPath: '/app_private/cg_det_s1_1_f1.jpg',
            isDetectionEvent: true,
          ),
        );
        await _settle(tester, ms: 200);

        // Peak upgrade on SAME episode #1 (replaces frame 1 snapshot with frame 2)
        bridge.emitCallGuardUpdate(
          CallGuardUpdate(
            isRunning: true,
            verdict: 'deepfake_alert',
            syntheticPercent: 84,
            faceDeepfakePercent: 80,
            aiVideoPercent: 4,
            realPercent: 16,
            faceDetected: true,
            latencyMs: 36,
            framesAnalyzed: 2,
            timestamp: t0.add(const Duration(seconds: 2)),
            faceBox: const NormalizedRectBox(
              left: 0.12,
              top: 0.16,
              right: 0.42,
              bottom: 0.52,
            ),
            imageWidth: 360,
            imageHeight: 720,
            regionLabel: 'Left · 19% of frame',
            captureScope: 'Full screen (360×720)',
            previewImagePath: '/app_private/cg_live_s1_f2.jpg',
            detectionId: 'cg_det_s1_1',
            detectionSnapshotPath: '/app_private/cg_det_s1_1_f2.jpg',
            replacedSnapshotPath: '/app_private/cg_det_s1_1_f1.jpg',
            isDetectionEvent: true,
          ),
        );
        await _settle(tester, ms: 200);

        // Detection episode #2 after scene cut (completely new frame & right face!)
        bridge.emitCallGuardUpdate(
          CallGuardUpdate(
            isRunning: true,
            verdict: 'deepfake_alert',
            syntheticPercent: 91,
            faceDeepfakePercent: 86,
            aiVideoPercent: 5,
            realPercent: 9,
            faceDetected: true,
            latencyMs: 34,
            framesAnalyzed: 5,
            timestamp: t0.add(const Duration(seconds: 6)),
            faceBox: const NormalizedRectBox(
              left: 0.55,
              top: 0.20,
              right: 0.88,
              bottom: 0.58,
            ),
            imageWidth: 360,
            imageHeight: 720,
            regionLabel: 'Right · 24% of frame',
            captureScope: 'Full screen (360×720)',
            previewImagePath: '/app_private/cg_live_s1_f5.jpg',
            detectionId: 'cg_det_s1_2',
            detectionSnapshotPath: '/app_private/cg_det_s1_2_f5.jpg',
            isDetectionEvent: true,
            sceneCut: true,
          ),
        );
        await _settle(tester, ms: 200);

        // Session ends with hasPersistedDetections=true -> must NOT append duplicate 3rd entry
        bridge.emitCallGuardUpdate(
          CallGuardUpdate(
            isRunning: false,
            verdict: 'idle',
            syntheticPercent: 0,
            faceDeepfakePercent: 0,
            aiVideoPercent: 0,
            realPercent: 100,
            faceDetected: false,
            latencyMs: 0,
            framesAnalyzed: 6,
            timestamp: t0.add(const Duration(seconds: 8)),
            hasPersistedDetections: true,
            sessionEnded: true,
          ),
        );
        await _settle(tester, ms: 250);

        final saved = await store.loadCallGuardHistory();
        expect(saved.length, 2);

        final det2 = saved.firstWhere((e) => e.id == 'cg_det_s1_2');
        final det1 = saved.firstWhere((e) => e.id == 'cg_det_s1_1');

        expect(det1.previewImagePath, '/app_private/cg_det_s1_1_f2.jpg');
        expect(det1.syntheticPercent, 84);
        expect(det1.regionLabel, 'Left · 19% of frame');
        expect(det1.faceBox!.left, closeTo(0.12, 0.001));

        expect(det2.previewImagePath, '/app_private/cg_det_s1_2_f5.jpg');
        expect(det2.syntheticPercent, 91);
        expect(det2.regionLabel, 'Right · 24% of frame');
        expect(det2.faceBox!.left, closeTo(0.55, 0.001));
      },
    );

    test(
      'Bug 6a: mergeCallHistory combines device incoming/outgoing/missed calls with screened blocked calls and deduplicates within 30s',
      () {
        final now = DateTime(2026, 12, 26, 12, 0, 0);
        final device = [
          BlockedCallLogEntry(
            id: 'dev_1',
            number: '+63 917 555 0101',
            contactName: 'Mama',
            reason: 'Incoming call',
            timestamp: now.subtract(const Duration(minutes: 1)),
            wasBlocked: false,
            callType: 'incoming',
            durationSeconds: 95,
            source: 'device_log',
          ),
          BlockedCallLogEntry(
            id: 'dev_2',
            number: '+639181112222',
            contactName: 'Rider LBC',
            reason: 'Missed call',
            timestamp: now.subtract(const Duration(minutes: 4)),
            wasBlocked: false,
            callType: 'missed',
            source: 'device_log',
          ),
          BlockedCallLogEntry(
            id: 'dev_3',
            number: '+855 12 345 678',
            reason: 'Blocked call',
            timestamp: now.subtract(const Duration(minutes: 10)),
            wasBlocked: true,
            callType: 'blocked',
            source: 'device_log',
          ),
          BlockedCallLogEntry(
            id: 'dev_4',
            number: '+63 917 888 9999',
            contactName: 'Ate Ana',
            reason: 'Outgoing call',
            timestamp: now.subtract(const Duration(minutes: 15)),
            wasBlocked: false,
            callType: 'outgoing',
            durationSeconds: 42,
            source: 'device_log',
          ),
        ];
        final screened = [
          BlockedCallLogEntry(
            id: 'scr_1',
            number: '+85512345678',
            reason: 'High-risk scam country (+855)',
            timestamp: now
                .subtract(const Duration(minutes: 10))
                .add(const Duration(seconds: 4)),
            wasBlocked: true,
            callType: 'blocked',
            source: 'screening',
          ),
        ];

        final merged = mergeCallHistory(
          deviceCalls: device,
          screenedCalls: screened,
        );

        // 4 unique calls (the +855 call is deduplicated, keeping Guardia's block reason)
        expect(merged.length, 4);
        expect(merged[0].contactName, 'Mama');
        expect(merged[0].callType, 'incoming');
        expect(merged[1].callType, 'missed');
        expect(merged[2].wasBlocked, isTrue);
        expect(merged[2].reason, 'High-risk scam country (+855)');
        expect(merged[3].callType, 'outgoing');
      },
    );

    testWidgets(
      'Bug 6b: CallBlockScreen Direct shows Full Call History opt-in, merges all call types & filters accurately; Play hides Call Log card',
      (tester) async {
        final store = LocalStore();
        final now = DateTime.now();

        // Play edition -> hides Show full call history opt-in card
        final playBridge = _RegressionFakeBridge()
          ..callLogStatus = const CallLogPermissionStatus(
            supported: false,
            hasPermission: false,
          );
        addTearDown(playBridge.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.forId(AppThemeId.sage),
            home: Scaffold(
              body: CallBlockScreen(
                settings: const AppSettings(onboardingCompleted: true),
                store: store,
                androidBridge: playBridge,
              ),
            ),
          ),
        );
        await _settle(tester);
        expect(find.text('Show full call history'), findsNothing);

        // Direct edition -> opt-in card -> consent modal -> full merged call history
        final directBridge = _RegressionFakeBridge()
          ..callLogStatus = const CallLogPermissionStatus(
            supported: true,
            hasPermission: false,
          )
          ..screenedCalls = [
            BlockedCallLogEntry(
              id: 'scr_blk',
              number: '+855 12 345 678',
              reason: 'High-risk scam country',
              timestamp: now.subtract(const Duration(minutes: 5)),
              wasBlocked: true,
              callType: 'blocked',
              source: 'screening',
            ),
          ]
          ..deviceCalls = [
            BlockedCallLogEntry(
              id: 'dev_in',
              number: '+63 917 555 0101',
              contactName: 'Mama',
              reason: 'Incoming call',
              timestamp: now.subtract(const Duration(minutes: 1)),
              wasBlocked: false,
              callType: 'incoming',
              durationSeconds: 75,
              source: 'device_log',
            ),
            BlockedCallLogEntry(
              id: 'dev_out',
              number: '+63 917 888 9999',
              contactName: 'Ate Ana',
              reason: 'Outgoing call',
              timestamp: now.subtract(const Duration(minutes: 2)),
              wasBlocked: false,
              callType: 'outgoing',
              durationSeconds: 30,
              source: 'device_log',
            ),
            BlockedCallLogEntry(
              id: 'dev_miss',
              number: '+63 918 222 3333',
              contactName: 'Shopee Rider',
              reason: 'Missed call',
              timestamp: now.subtract(const Duration(minutes: 3)),
              wasBlocked: false,
              callType: 'missed',
              source: 'device_log',
            ),
          ];
        addTearDown(directBridge.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.forId(AppThemeId.sage),
            home: Scaffold(
              body: CallBlockScreen(
                settings: const AppSettings(onboardingCompleted: true),
                store: store,
                androidBridge: directBridge,
              ),
            ),
          ),
        );
        await _settle(tester);

        final scrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('Show full call history'),
          200,
          scrollable: scrollable,
        );
        await _settle(tester, ms: 150);

        await tester.tap(find.text('Enable'));
        await _settle(tester, ms: 250);
        expect(find.text('Show Full Call History?'), findsOneWidget);

        await tester.tap(find.text('Allow Call Log'));
        await _settle(tester, ms: 300);
        expect(directBridge.requestCallLogPermissionCalls, 1);

        // All call types appear!
        await tester.scrollUntilVisible(
          find.text('Mama'),
          200,
          scrollable: scrollable,
        );
        expect(find.text('Mama'), findsOneWidget);
        expect(find.text('Ate Ana'), findsOneWidget);
        expect(find.text('Shopee Rider'), findsOneWidget);
        expect(find.text('+855 12 345 678'), findsOneWidget);

        // Direction filter: Outgoing isolates Ate Ana only
        await tester.scrollUntilVisible(
          find.text('Outgoing'),
          -150,
          scrollable: scrollable,
        );
        await tester.tap(find.text('Outgoing'));
        await _settle(tester, ms: 200);
        expect(find.text('Ate Ana'), findsOneWidget);
        expect(find.text('Mama'), findsNothing);
        expect(find.text('Shopee Rider'), findsNothing);
      },
    );

    testWidgets(
      'EngineSelectorPill passes 200% font scale, gates disabled text-only RAM load, shows per-model busy spinner, and updates active checkmark live',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final textSpec =
            kGuardiaLocalModels.firstWhere((m) => !m.supportsVision);
        final visionSpec =
            kGuardiaLocalModels.firstWhere((m) => m.supportsVision);
        final ramState = ValueNotifier<EngineRamState>((
          loadedId: null,
          busy: false,
          busyId: null,
          activeId: textSpec.id,
          activeMode: AiEngineMode.offline,
        ));
        addTearDown(ramState.dispose);

        final toggleCalls = <String>[];
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.forId(AppThemeId.sage),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 780),
                textScaler: TextScaler.linear(2.0),
              ),
              child: Scaffold(
                body: Center(
                  child: EngineSelectorPill(
                    currentMode: AiEngineMode.offline,
                    activeModelId: textSpec.id,
                    downloadedModelIds: [textSpec.id, visionSpec.id],
                    isLoading: false,
                    hasPendingImage: true,
                    ramState: ramState,
                    onToggleModelRam: toggleCalls.add,
                    onSelect: (_, {modelId}) {},
                    onOpenBrainSettings: () {},
                  ),
                ),
              ),
            ),
          ),
        );
        await _settle(tester, ms: 200);

        await tester.tap(find.byType(EngineSelectorPill));
        await _settle(tester, ms: 250);
        expect(tester.takeException(), isNull);

        await tester.tap(find.text('On-Device'));
        await _settle(tester, ms: 250);
        expect(tester.takeException(), isNull);

        // Text-only row is disabled when an image is attached, so only the
        // vision model exposes a Load button.
        expect(find.text('Load'), findsOneWidget);
        await tester.ensureVisible(find.text('Load'));
        await tester.tap(find.text('Load'));
        await _settle(tester, ms: 150);
        expect(toggleCalls, [visionSpec.id]);

        // Per-model busy spinner shows ONLY one progress indicator.
        ramState.value = (
          loadedId: null,
          busy: true,
          busyId: visionSpec.id,
          activeId: textSpec.id,
          activeMode: AiEngineMode.offline,
        );
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        // Live load completion updates status to Loaded in RAM + Unload.
        ramState.value = (
          loadedId: visionSpec.id,
          busy: false,
          busyId: null,
          activeId: visionSpec.id,
          activeMode: AiEngineMode.local,
        );
        await tester.pump();
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.text('Loaded in RAM'), findsOneWidget);
        expect(find.text('Unload'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'GuardiaEngineScreen passes 200% font scale and preloads via GuardiaChatEngine hot signature',
      (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);

        final spec = kGuardiaLocalModels.first;
        final manager = _FakeModelManager(initialDownloaded: [spec.id]);
        final bridge = _RegressionFakeBridge();
        addTearDown(bridge.dispose);

        var config = GuardiaAiConfig(
          engineMode: AiEngineMode.local,
          activeModelId: spec.id,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.forId(AppThemeId.sage),
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(360, 780),
                textScaler: TextScaler.linear(2.0),
              ),
              child: StatefulBuilder(
                builder: (context, setState) {
                  return GuardiaEngineScreen(
                    settings: const AppSettings(onboardingCompleted: true),
                    config: config,
                    androidBridge: bridge,
                    modelManager: manager,
                    onUpdateConfig: (next) => setState(() => config = next),
                  );
                },
              ),
            ),
          ),
        );
        await _settle(tester);
        expect(tester.takeException(), isNull);

        // Load model from GuardiaEngineScreen -> native load count = 1.
        final scrollable = find.byType(Scrollable).first;
        await tester.scrollUntilVisible(
          find.text('Load to RAM'),
          200,
          scrollable: scrollable,
        );
        await tester.tap(find.text('Load to RAM'));
        await _settle(tester, ms: 300);
        expect(bridge.llmLoadCalls, 1);
        expect(tester.takeException(), isNull);

        // Subsequent GuardiaChatEngine reply reuses the hot loaded signature
        // without redundantly reloading the model!
        final analyzer = await _loadRealAnalyzer();
        final chatEngine = GuardiaChatEngine(
          androidBridge: bridge,
          modelManager: manager,
        );
        final loadingEvents = <bool>[];
        await tester.runAsync(() async {
          await chatEngine.reply(
            prompt: 'Safe ba to?',
            config: config,
            language: AppLanguage.english,
            history: const [],
            analyzer: analyzer,
            onPartialToken: (_) {},
            onModelLoadingChanged: loadingEvents.add,
          );
        });
        expect(bridge.llmLoadCalls, 1);
        expect(loadingEvents, isEmpty);
      },
    );
  });
}
