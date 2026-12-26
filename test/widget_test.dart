import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hinto_muna/app.dart';
import 'package:hinto_muna/core/ai/gemini_cloud_client.dart';
import 'package:hinto_muna/core/ai/guardia_ai_models.dart';
import 'package:hinto_muna/core/card/warning_card_renderer.dart';
import 'package:hinto_muna/core/models/alert_models.dart';
import 'package:hinto_muna/core/models/call_block_models.dart';
import 'package:hinto_muna/core/models/scam_models.dart';
import 'package:hinto_muna/core/models/web_guard_models.dart';
import 'package:hinto_muna/core/platform/android_bridge.dart';
import 'package:hinto_muna/core/rules/scam_analyzer.dart';
import 'package:hinto_muna/core/storage/local_store.dart';
import 'package:hinto_muna/core/pro/pro_entitlement.dart';
import 'package:hinto_muna/screens/call_block_screen.dart';
import 'package:hinto_muna/screens/call_guard_screen.dart';
import 'package:hinto_muna/screens/changelog_screen.dart';
import 'package:hinto_muna/screens/guardia_chat_screen.dart';
import 'package:hinto_muna/screens/guardia_engine_screen.dart';
import 'package:hinto_muna/screens/guardia_home_screen.dart';
import 'package:hinto_muna/screens/history_screen.dart';
import 'package:hinto_muna/screens/info_document_screen.dart';
import 'package:hinto_muna/screens/messages_screen.dart';
import 'package:hinto_muna/screens/result_screen.dart';
import 'package:hinto_muna/screens/settings_screen.dart';
import 'package:hinto_muna/screens/sms_thread_screen.dart';
import 'package:hinto_muna/theme/app_theme.dart';
import 'package:hinto_muna/widgets/face_region_overlay.dart';
import 'package:hinto_muna/widgets/floating_pill_nav.dart';
import 'package:hinto_muna/widgets/guardia_ui_kit.dart';

class _FakeAndroidBridge extends AndroidBridge {
  _FakeAndroidBridge({
    this.initialSharedText,
    this.initialSmsTarget,
    this.smsStatus = const SmsGuardStatus(),
    this.callGuardStatus = const CallGuardStatus(modelReady: true),
    this.oneShotScanResult,
    List<SmsThreadSummary>? threads,
    Map<String, List<SmsChatMessage>>? threadMessages,
  })  : _threads = List<SmsThreadSummary>.from(threads ?? const []),
        _threadMessages = {
          for (final entry in (threadMessages ?? const {}).entries)
            entry.key: List<SmsChatMessage>.from(entry.value),
        };

  String? initialSharedText;
  String? initialSmsTarget;
  SmsGuardStatus smsStatus;
  CallGuardStatus callGuardStatus;
  CallScreeningStatus callScreeningStatus =
      const CallScreeningStatus(available: true, isDefaultScreening: false);
  CallLogPermissionStatus callLogStatus = const CallLogPermissionStatus(
    supported: false,
    hasPermission: false,
  );
  List<BlockedCallLogEntry> nativeBlockedCallLogs = const [];
  List<BlockedCallLogEntry> deviceCallLogs = const [];
  List<NativeSmsAlertRecord> nativeSmsAlerts = const [];
  List<WebGuardLogEntry> webGuardLogs = const [];
  ({String body, String? sender})? initialSmsAlertInspect;
  int requestCallLogPermissionCalls = 0;
  int moveTaskToBackCalls = 0;
  int llmResetConversationCalls = 0;
  CallGuardUpdate? oneShotScanResult;
  final List<SmsThreadSummary> _threads;
  final Map<String, List<SmsChatMessage>> _threadMessages;

  final StreamController<String> _shareController =
      StreamController<String>.broadcast();
  final StreamController<LiveSmsAlert> _smsController =
      StreamController<LiveSmsAlert>.broadcast();
  final StreamController<CallGuardUpdate> _callGuardController =
      StreamController<CallGuardUpdate>.broadcast();
  final StreamController<NavIntentEvent> _navController =
      StreamController<NavIntentEvent>.broadcast();

  Uint8List? lastSharedPngBytes;
  String? lastSharedCaption;
  final List<({String address, String body})> sentMessages = [];
  final List<String> deletedMessageIds = [];
  final List<String> deletedThreads = [];
  final List<int> deletedThreadIds = [];
  final List<String> markedReadThreads = [];
  final List<int> markedReadThreadIds = [];
  int startCallGuardCalls = 0;
  int stopCallGuardCalls = 0;
  int overlayRequestCalls = 0;
  int pickAndScanCalls = 0;
  BubbleStatus bubbleStatus = const BubbleStatus();
  int requestDefaultSmsRoleCalls = 0;
  int requestSmsPermissionsCalls = 0;
  int requestCallScreeningRoleCalls = 0;
  int syncCallBlockConfigCalls = 0;
  int openPlayStoreListingCalls = 0;
  bool initialOpenCallGuard = false;
  final List<String> deletedCallGuardPreviews = [];
  int clearCallGuardPreviewsCalls = 0;
  int clearChatImagesCalls = 0;
  bool llmLoaded = false;
  String? loadedModelPath;
  int llmLoadModelCalls = 0;
  int llmUnloadModelCalls = 0;

  void emitWarmShare(String text) {
    _shareController.add(text);
  }

  void emitNavEvent(NavIntentEvent event) {
    _navController.add(event);
  }

  void emitLiveSms(LiveSmsAlert alert) {
    _smsController.add(alert);
  }

  void emitCallGuardUpdate(CallGuardUpdate update) {
    callGuardStatus = CallGuardStatus(
      isRunning: update.isRunning,
      hasOverlayPermission: callGuardStatus.hasOverlayPermission,
      modelReady: callGuardStatus.modelReady,
    );
    _callGuardController.add(update);
  }

  @override
  Stream<String> get incomingSharedTextStream => _shareController.stream;

  @override
  Stream<String> get incomingSharedImageStream => const Stream<String>.empty();

  @override
  Stream<LlmStreamEvent> get llmEventStream =>
      const Stream<LlmStreamEvent>.empty();

  @override
  Future<String?> consumeInitialSharedImage() async => null;

  @override
  Future<LlmDeviceInfo> llmGetDeviceInfo() async => const LlmDeviceInfo(
        totalMemoryBytes: 8 * 1024 * 1024 * 1024,
        availableMemoryBytes: 4 * 1024 * 1024 * 1024,
        availableDiskBytes: 24 * 1024 * 1024 * 1024,
        cpuCores: 8,
        nativeAvailable: true,
      );

  @override
  Future<String?> pickChatImage() async => null;

  @override
  Future<bool> clearChatImages() async {
    clearChatImagesCalls++;
    return true;
  }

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
    llmLoadModelCalls++;
    llmLoaded = true;
    loadedModelPath = modelPath;
  }

  @override
  Future<void> llmUnloadModel() async {
    llmUnloadModelCalls++;
    llmLoaded = false;
    loadedModelPath = null;
  }

  @override
  Future<CallGuardUpdate?> scanImagePathForDeepfake(String path) async => null;

  @override
  Future<CallScreeningStatus> getCallScreeningStatus() async =>
      callScreeningStatus;

  @override
  Future<CallScreeningStatus> requestCallScreeningRole() async {
    requestCallScreeningRoleCalls++;
    callScreeningStatus = const CallScreeningStatus(
      available: true,
      isDefaultScreening: true,
    );
    return callScreeningStatus;
  }

  @override
  Future<bool> syncCallBlockConfig({
    required CallBlockSettings settings,
    required List<CallRuleNumber> blocklist,
    required List<CallRuleNumber> approved,
  }) async {
    syncCallBlockConfigCalls++;
    return true;
  }

  @override
  Future<List<BlockedCallLogEntry>> loadNativeBlockedCallLogs() async =>
      List<BlockedCallLogEntry>.of(nativeBlockedCallLogs);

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
      List<BlockedCallLogEntry>.of(deviceCallLogs);

  @override
  Future<({String body, String? sender})?>
      consumeInitialSmsAlertInspect() async {
    final pending = initialSmsAlertInspect;
    initialSmsAlertInspect = null;
    return pending;
  }

  @override
  Future<List<NativeSmsAlertRecord>> loadNativeSmsAlerts() async =>
      List<NativeSmsAlertRecord>.of(nativeSmsAlerts);

  @override
  Future<bool> clearNativeSmsAlerts() async {
    nativeSmsAlerts = const [];
    return true;
  }

  @override
  Future<bool> moveTaskToBack() async {
    moveTaskToBackCalls++;
    return true;
  }

  @override
  Future<bool> llmResetConversation() async {
    llmResetConversationCalls++;
    return true;
  }

  @override
  Future<WebGuardStatus> getWebGuardStatus() async => const WebGuardStatus();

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
      List<WebGuardLogEntry>.of(webGuardLogs);

  @override
  Future<List<WebGuardFilterListInfo>> getWebGuardFilterLists() async =>
      const [];

  @override
  Future<WebGuardFilterListRefreshResult> refreshWebGuardFilterLists({
    String? id,
    int onlyIfStaleMs = 0,
  }) async =>
      const WebGuardFilterListRefreshResult();

  @override
  Stream<LiveSmsAlert> get liveSmsEventStream => _smsController.stream;

  @override
  Stream<CallGuardUpdate> get callGuardEventStream =>
      _callGuardController.stream;

  @override
  Stream<NavIntentEvent> get incomingNavEventStream => _navController.stream;

  @override
  Future<bool> consumeInitialOpenCallGuard() async {
    final open = initialOpenCallGuard;
    initialOpenCallGuard = false;
    return open;
  }

  @override
  Future<bool> openPlayStoreListing() async {
    openPlayStoreListingCalls++;
    return true;
  }

  @override
  Future<CallGuardStatus> getCallGuardStatus() async => callGuardStatus;

  @override
  Future<BubbleStatus> getBubbleStatus() async => bubbleStatus;

  @override
  Future<bool> setBubbleEnabled(bool enabled) async {
    bubbleStatus = BubbleStatus(
      enabled: enabled,
      hidden: false,
      hasOverlayPermission: bubbleStatus.hasOverlayPermission || enabled,
    );
    return true;
  }

  @override
  Future<bool> requestOverlayPermission() async {
    overlayRequestCalls++;
    callGuardStatus = CallGuardStatus(
      isRunning: callGuardStatus.isRunning,
      hasOverlayPermission: true,
      modelReady: callGuardStatus.modelReady,
    );
    bubbleStatus = BubbleStatus(
      enabled: bubbleStatus.enabled,
      hidden: bubbleStatus.hidden,
      hasOverlayPermission: true,
    );
    return true;
  }

  @override
  Future<bool> startCallGuard() async {
    startCallGuardCalls++;
    callGuardStatus = CallGuardStatus(
      isRunning: true,
      hasOverlayPermission: callGuardStatus.hasOverlayPermission,
      modelReady: callGuardStatus.modelReady,
    );
    return true;
  }

  @override
  Future<bool> stopCallGuard() async {
    stopCallGuardCalls++;
    callGuardStatus = CallGuardStatus(
      isRunning: false,
      hasOverlayPermission: callGuardStatus.hasOverlayPermission,
      modelReady: callGuardStatus.modelReady,
    );
    return true;
  }

  @override
  Future<CallGuardUpdate?> pickAndScanImage() async {
    pickAndScanCalls++;
    return oneShotScanResult;
  }

  @override
  Future<bool> deleteCallGuardPreview(String path) async {
    deletedCallGuardPreviews.add(path);
    return true;
  }

  @override
  Future<bool> clearCallGuardPreviews() async {
    clearCallGuardPreviewsCalls++;
    return true;
  }

  @override
  Future<String?> consumeInitialSharedText() async {
    final value = initialSharedText;
    initialSharedText = null;
    return value;
  }

  @override
  Future<String?> consumeInitialSmsTarget() async {
    final value = initialSmsTarget;
    initialSmsTarget = null;
    return value;
  }

  @override
  Future<SmsGuardStatus> getSmsStatus() async => smsStatus;

  @override
  Future<SmsGuardStatus> requestSmsPermissions() async {
    requestSmsPermissionsCalls++;
    return smsStatus;
  }

  @override
  Future<SmsGuardStatus> requestDefaultSmsRole() async {
    requestDefaultSmsRoleCalls++;
    return smsStatus;
  }

  @override
  Future<List<SmsThreadSummary>> loadSmsThreads() async {
    return List<SmsThreadSummary>.from(_threads);
  }

  @override
  Future<List<SmsChatMessage>> loadSmsThreadMessages(
    String address, {
    int? threadId,
  }) async {
    return List<SmsChatMessage>.from(_threadMessages[address.trim()] ?? const []);
  }

  @override
  Future<List<SmsContact>> loadContacts() async => const [];

  @override
  Future<bool> markThreadRead(String address, {int? threadId}) async {
    markedReadThreads.add(address.trim());
    if (threadId != null && threadId > 0) {
      markedReadThreadIds.add(threadId);
    }
    for (var i = 0; i < _threads.length; i++) {
      final t = _threads[i];
      if (t.address.trim() == address.trim() ||
          (threadId != null && threadId > 0 && t.threadId == threadId)) {
        _threads[i] = SmsThreadSummary(
          threadId: t.threadId,
          address: t.address,
          contactName: t.contactName,
          body: t.body,
          timestamp: t.timestamp,
          isIncoming: t.isIncoming,
          isRead: true,
          messageCount: t.messageCount,
          unreadCount: 0,
        );
      }
    }
    return true;
  }

  @override
  Future<int> markThreadsRead({
    List<String> addresses = const [],
    List<int> threadIds = const [],
  }) async {
    var updated = 0;
    final idSet = threadIds.toSet();
    final addrSet = addresses.map((e) => e.trim()).toSet();
    markedReadThreadIds.addAll(idSet);
    markedReadThreads.addAll(addrSet);
    for (var i = 0; i < _threads.length; i++) {
      final t = _threads[i];
      if (idSet.contains(t.threadId) || addrSet.contains(t.address.trim())) {
        if (t.unreadCount > 0) updated++;
        _threads[i] = SmsThreadSummary(
          threadId: t.threadId,
          address: t.address,
          contactName: t.contactName,
          body: t.body,
          timestamp: t.timestamp,
          isIncoming: t.isIncoming,
          isRead: true,
          messageCount: t.messageCount,
          unreadCount: 0,
        );
      }
    }
    return updated;
  }

  @override
  Future<bool> deleteSmsMessage(String messageId) async {
    deletedMessageIds.add(messageId);
    for (final list in _threadMessages.values) {
      list.removeWhere((m) => m.id == messageId);
    }
    return true;
  }

  @override
  Future<int> deleteSmsMessages(List<String> messageIds) async {
    final idSet = messageIds.toSet();
    deletedMessageIds.addAll(idSet);
    var removed = 0;
    for (final list in _threadMessages.values) {
      final before = list.length;
      list.removeWhere((m) => idSet.contains(m.id));
      removed += before - list.length;
    }
    return removed;
  }

  @override
  Future<bool> deleteSmsThread(String address, {int? threadId}) async {
    final key = address.trim();
    deletedThreads.add(key);
    if (threadId != null && threadId > 0) {
      deletedThreadIds.add(threadId);
    }
    _threads.removeWhere(
      (t) =>
          t.address.trim() == key ||
          (threadId != null && threadId > 0 && t.threadId == threadId),
    );
    _threadMessages.remove(key);
    return true;
  }

  @override
  Future<int> deleteSmsThreads({
    List<String> addresses = const [],
    List<int> threadIds = const [],
  }) async {
    final idSet = threadIds.toSet();
    final addrSet = addresses.map((e) => e.trim()).toSet();
    deletedThreadIds.addAll(idSet);
    deletedThreads.addAll(addrSet);
    final before = _threads.length;
    final removedAddresses = _threads
        .where(
          (t) =>
              idSet.contains(t.threadId) || addrSet.contains(t.address.trim()),
        )
        .map((t) => t.address.trim())
        .toList();
    _threads.removeWhere(
      (t) => idSet.contains(t.threadId) || addrSet.contains(t.address.trim()),
    );
    for (final addr in removedAddresses) {
      _threadMessages.remove(addr);
    }
    return before - _threads.length;
  }

  @override
  Future<bool> sendSms({required String address, required String body}) async {
    final key = address.trim();
    final trimmedBody = body.trim();
    sentMessages.add((address: key, body: trimmedBody));
    final sentMsg = SmsChatMessage(
      id: 'sent_${sentMessages.length}',
      address: key,
      body: trimmedBody,
      timestamp: DateTime.now(),
      isIncoming: false,
    );
    _threadMessages.putIfAbsent(key, () => []).add(sentMsg);
    return true;
  }

  @override
  Future<bool> shareWarningCardPng({
    required Uint8List pngBytes,
    required String captionText,
    String fileName = 'guardia_warning_card.png',
  }) async {
    lastSharedPngBytes = pngBytes;
    lastSharedCaption = captionText;
    return true;
  }

  @override
  Future<bool> openDialer(String phoneNumber) async => true;

  @override
  Future<bool> openExternalUrl(String url) async => true;

  @override
  void dispose() {
    _shareController.close();
    _smsController.close();
    _callGuardController.close();
    _navController.close();
  }
}

class _FastCardRenderer extends WarningCardRenderer {
  const _FastCardRenderer();

  @override
  Future<Uint8List> renderPng(WarningCardPayload payload) async {
    return Uint8List.fromList(const [137, 80, 78, 71, 13, 10, 26, 10, 0, 1]);
  }
}

Future<ScamAnalyzer> _loadRealAnalyzer() async {
  final json = File('assets/rules/scam_rules_ph.json').readAsStringSync();
  return ScamAnalyzer.fromJsonString(json);
}

Future<void> _settleFrames(WidgetTester tester, {int ms = 650}) async {
  final steps = (ms / 50).ceil();
  for (var i = 0; i < steps; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

Finder _navTab(String label) => find.descendant(
      of: find.byType(FloatingPillNav),
      matching: find.text(label),
    );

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

  testWidgets(
      'Buddy-style onboarding intro animates Guardia logo, tours all 6 features cleanly, switches theme, scans sample, and enters main shell',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
      ),
    );
    await _settleFrames(tester, ms: 2300);

    // Step 0: Buddy-style self-animating Welcome Intro
    expect(find.bySemanticsLabel('Guardia'), findsOneWidget);
    expect(find.text('Pause.'), findsOneWidget);
    expect(find.text('Inspect.'), findsOneWidget);
    expect(find.text('Deflect.'), findsOneWidget);
    expect(find.text('Get Started'), findsOneWidget);

    // Steps 1-6: Dedicated clean feature slides (no cartoon mascot)
    await tester.tap(find.text('Get Started'));
    await _settleFrames(tester, ms: 400);
    expect(find.text('SCAM CHECK'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);

    for (final expectedEyebrow in const [
      'SMS GUARD',
      'CALLBLOCK',
      'DEEPFAKE SCAN',
      'WEB GUARD & ADWARE',
      'GUARDIA AI CHAT',
    ]) {
      await tester.tap(find.text('Next'));
      await _settleFrames(tester, ms: 400);
      expect(find.text(expectedEyebrow), findsOneWidget);
    }

    // Step 7: Make it comfortable -> pick Dark theme
    await tester.tap(find.text('Next'));
    await _settleFrames(tester, ms: 400);
    expect(find.text('Make it comfortable'), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await _settleFrames(tester, ms: 300);

    // Step 8: Try a live scan -> tap Scan Sample Text -> HIGH RISK reveal
    await tester.tap(find.text('Next'));
    await _settleFrames(tester, ms: 400);
    expect(find.text('Try a live scan'), findsOneWidget);
    await tester.tap(find.text('Scan Sample Text'));
    await _settleFrames(tester, ms: 650);
    expect(find.textContaining('HIGH RISK'), findsOneWidget);

    // Step 9: Nickname setup (optional)
    await tester.tap(find.text('Next'));
    await _settleFrames(tester, ms: 400);
    expect(find.text('What should Guardia call you?'), findsOneWidget);

    // Step 10: You're all set finale -> Start Using Guardia
    await tester.tap(find.text('Next'));
    await _settleFrames(tester, ms: 400);
    expect(find.text("You're all set"), findsOneWidget);
    expect(
      find.text('Offline-first — no sign-up required.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Start Using Guardia'));
    await _settleFrames(tester);

    expect(find.textContaining('Guardia is'), findsOneWidget);
    final saved = await store.loadSettings();
    expect(saved.onboardingCompleted, isTrue);
    expect(saved.themeId, AppThemeId.gabi);
  });

  testWidgets(
      'Uniform 5-tab bar flow: Home -> Fake GCash Result -> Share Card -> History -> Scam Check (AI Chat & Scan) -> Settings',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    // Home screen + uniform 5 tabs (Home, Scam Check, Deepfake, SMS, Calls) + Settings icon
    expect(find.textContaining('Guardia is'), findsOneWidget);
    expect(find.text('TRY A SAMPLE'), findsNothing);
    expect(_navTab('Home'), findsOneWidget);
    expect(_navTab('Scam Check'), findsOneWidget);
    expect(_navTab('Deepfake'), findsOneWidget);
    expect(_navTab('SMS'), findsOneWidget);
    expect(_navTab('Calls'), findsOneWidget);
    expect(_navTab('History'), findsNothing);
    expect(find.bySemanticsLabel('Call Guard'), findsOneWidget);
    expect(find.byTooltip('History'), findsNothing);
    expect(
      find.descendant(
        of: find.byType(GuardiaHomeScreen),
        matching: find.byTooltip('Settings'),
      ),
      findsOneWidget,
    );

    // Paste fake GCash text in the Home quick-scan field -> Scan Result
    final homeScanField = find
        .descendant(
          of: find.byType(GuardiaHomeScreen),
          matching: find.byType(TextField),
        )
        .first;
    await tester.enterText(
      homeScanField,
      'GCash: Your account will be suspended within 24 hours. Verify now at gcash-verify.xyz',
    );
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await _settleFrames(tester);

    expect(find.text('Scan Result'), findsOneWidget);
    expect(find.text('High scam risk'), findsAtLeastNWidgets(1));
    expect(
      find.text('Second opinion only — verify in the official app.'),
      findsOneWidget,
    );

    // Verify Quick Replies is removed and Ask Guardia AI + Share Warning Card + Check Another are present
    expect(find.text('Quick Replies'), findsNothing);
    final checkAnotherBtn = find.text('Check Another Message');
    await tester.scrollUntilVisible(
      checkAnotherBtn,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Ask Guardia AI to Explain'), findsOneWidget);
    expect(find.text('Share Warning Card'), findsOneWidget);
    expect(checkAnotherBtn, findsOneWidget);

    await tester.tap(find.text('Share Warning Card'));
    await _settleFrames(tester, ms: 300);
    expect(bridge.lastSharedPngBytes, isNotNull);
    expect(bridge.lastSharedCaption, contains('Zero personal data'));

    // Return to shell & go to Home
    await tester.tap(find.text('Back'));
    await _settleFrames(tester);
    await tester.tap(_navTab('Home'));
    await _settleFrames(tester);

    // Quick History route via "See all" on Recent Checks -> Back
    final homeScrollable = find
        .descendant(
          of: find.byType(GuardiaHomeScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    final seeAll = find.text('See all');
    await tester.scrollUntilVisible(
      seeAll,
      200,
      scrollable: homeScrollable,
    );
    await tester.tap(seeAll);
    await _settleFrames(tester);
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
    await tester.tap(find.text('Back'));
    await _settleFrames(tester);
    expect(find.byType(HistoryScreen), findsNothing);

    // Quick History route via "See all" on Recent Checks -> filter & confirm clear
    final seeAllAgain = find.text('See all');
    await tester.scrollUntilVisible(
      seeAllAgain,
      200,
      scrollable: homeScrollable,
    );
    await _settleFrames(tester, ms: 200);
    await tester.tap(seeAllAgain);
    await _settleFrames(tester);
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
    expect(find.text('Clear all'), findsOneWidget);
    await tester.tap(find.text('Clear all'));
    await _settleFrames(tester, ms: 300);
    await tester.tap(find.text('Clear all').last);
    await _settleFrames(tester, ms: 350);
    expect(find.text('No checks yet'), findsOneWidget);

    // Pop History back to Home
    await tester.tap(find.text('Back'));
    await _settleFrames(tester);
    expect(find.byType(HistoryScreen), findsNothing);

    // Tab 1: Unified Scam Check tab (AI + Instant Link/Text/Photo Scan — no redundant switcher)
    await tester.tap(_navTab('Scam Check'));
    await _settleFrames(tester);
    expect(find.byType(GuardiaChatScreen), findsOneWidget);
    expect(find.text('AI · Link X-Ray · Rules v2.1'), findsOneWidget);
    expect(find.text('Offline'), findsOneWidget);
    await tester.ensureVisible(find.text('Analyze a fake GCash text'));
    await _settleFrames(tester, ms: 150);
    await tester.tap(find.text('Analyze a fake GCash text'));
    await _settleFrames(tester, ms: 650);
    expect(find.textContaining('High scam risk'), findsWidgets);
    expect(find.textContaining('gcash-verify[.]xyz'), findsOneWidget);
    expect(find.text('Full Breakdown →'), findsOneWidget);
    expect(find.text('Report Scam'), findsOneWidget);

    // Open Settings via Home top-bar gear icon -> 5 clean inset-grouped sections, v1.2.0, Themes + Taglish live switch
    await tester.tap(_navTab('Home'));
    await _settleFrames(tester);
    tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(GuardiaHomeScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position
        .jumpTo(0);
    await _settleFrames(tester);
    await tester.tap(
      find.descendant(
        of: find.byType(GuardiaHomeScreen),
        matching: find.byTooltip('Settings'),
      ),
    );
    await _settleFrames(tester);
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text('PROTECTION'), findsOneWidget);
    expect(find.text('APPEARANCE'), findsOneWidget);
    expect(find.text('PREFERENCES'), findsOneWidget);
    expect(find.text('DATA & GUIDE'), findsOneWidget);
    expect(find.text('HELP, LEGAL & ABOUT'), findsOneWidget);
    expect(find.textContaining('v1.5.0'), findsWidgets);

    await tester.ensureVisible(find.text('Warm'));
    await _settleFrames(tester, ms: 200);
    await tester.tap(find.text('Warm'));
    await _settleFrames(tester, ms: 300);

    await tester.ensureVisible(find.text('Taglish'));
    await _settleFrames(tester, ms: 200);
    await tester.tap(find.text('Taglish'));
    await _settleFrames(tester, ms: 300);

    final updated = await store.loadSettings();
    expect(updated.themeId, AppThemeId.manila);
    expect(updated.language, AppLanguage.taglish);

    // Pop Settings via system back gesture and confirm uniform 5-tab bar remains intact
    await tester.binding.handlePopRoute();
    await _settleFrames(tester);
    expect(_navTab('Home'), findsOneWidget);
    expect(_navTab('Scam Check'), findsOneWidget);
    expect(_navTab('SMS'), findsOneWidget);
    expect(_navTab('Tawag'), findsOneWidget);
  });

  testWidgets(
      'Center Call Guard orb opens CallGuardScreen, streams live Deepfake Signs (78%), updates orb alert state, and supports photo scan',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    final bridge = _FakeAndroidBridge(
      callGuardStatus: const CallGuardStatus(
        isRunning: false,
        hasOverlayPermission: false,
        modelReady: true,
      ),
      oneShotScanResult: CallGuardUpdate(
        isRunning: false,
        verdict: 'caution',
        syntheticPercent: 49,
        faceDeepfakePercent: 31,
        aiVideoPercent: 18,
        realPercent: 51,
        faceDetected: true,
        latencyMs: 56,
        framesAnalyzed: 1,
        timestamp: DateTime.now(),
        faceBox: const NormalizedRectBox(
          left: 0.28,
          top: 0.18,
          right: 0.68,
          bottom: 0.56,
        ),
        cropBox: const NormalizedRectBox(
          left: 0.16,
          top: 0.08,
          right: 0.80,
          bottom: 0.66,
        ),
        imageWidth: 720,
        imageHeight: 1280,
        regionLabel: 'Upper-center · 24% of frame',
        captureScope: 'Photo / Screenshot',
      ),
    );
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    // Tap raised center Call Guard orb -> pushes CallGuardScreen
    await tester.tap(find.bySemanticsLabel('Call Guard'));
    await _settleFrames(tester);

    expect(find.byType(CallGuardScreen), findsOneWidget);
    expect(find.text('Video Call Guard'), findsOneWidget);
    expect(find.text('Detect deepfakes during video calls'), findsOneWidget);
    expect(find.text('Start Call Guard'), findsOneWidget);
    expect(find.text('Scan a Screenshot'), findsOneWidget);
    expect(find.text('Floating Bubble'), findsOneWidget);
    expect(find.text('Hand-Wave Test'), findsOneWidget);
    expect(find.text('Side-Profile Test'), findsOneWidget);
    expect(find.text('Secret Question'), findsOneWidget);
    expect(find.byTooltip('History'), findsOneWidget);

    // Toggle Floating Bubble -> prominent disclosure -> Enable Bubble -> overlay permission -> active
    await tester.ensureVisible(find.byType(Switch));
    await _settleFrames(tester, ms: 150);
    await tester.tap(find.byType(Switch));
    await _settleFrames(tester, ms: 250);
    expect(find.text('PRIVACY DISCLOSURE'), findsOneWidget);
    await tester.tap(find.text('Enable Bubble'));
    await _settleFrames(tester, ms: 250);
    expect(bridge.overlayRequestCalls, 1);
    expect(find.textContaining('Active over other apps'), findsOneWidget);

    // Start Call Guard -> launches MediaProjection immediately
    await tester.ensureVisible(find.text('Start Call Guard'));
    await _settleFrames(tester, ms: 150);
    await tester.tap(find.text('Start Call Guard'));
    await _settleFrames(tester, ms: 250);
    expect(bridge.startCallGuardCalls, 1);
    expect(find.text('Stop Call Guard'), findsOneWidget);
    expect(find.text('Looking for face...'), findsOneWidget);

    // Stream live Deepfake Signs (78%) telemetry update with annotated face region
    bridge.emitCallGuardUpdate(
      CallGuardUpdate(
        isRunning: true,
        verdict: 'deepfake_alert',
        syntheticPercent: 78,
        faceDeepfakePercent: 64,
        aiVideoPercent: 14,
        realPercent: 22,
        faceDetected: true,
        latencyMs: 42,
        framesAnalyzed: 12,
        timestamp: DateTime.now(),
        faceBox: const NormalizedRectBox(
          left: 0.24,
          top: 0.20,
          right: 0.72,
          bottom: 0.64,
        ),
        cropBox: const NormalizedRectBox(
          left: 0.12,
          top: 0.10,
          right: 0.84,
          bottom: 0.74,
        ),
        imageWidth: 360,
        imageHeight: 720,
        regionLabel: 'Center · 28% of frame',
        captureScope: 'Single app (360×720)',
      ),
    );
    await _settleFrames(tester, ms: 300);

    expect(find.byType(FaceRegionOverlay), findsOneWidget);
    expect(find.text('FACE · 78%'), findsOneWidget);
    expect(find.text('Center · 28% of frame'), findsOneWidget);
    expect(find.text('Single app (360×720)'), findsOneWidget);
    expect(find.text('Deepfake Signs'), findsOneWidget);
    expect(find.text('78%'), findsOneWidget);
    expect(find.text('64%'), findsOneWidget);
    expect(find.text('14%'), findsOneWidget);
    expect(find.text('42 ms'), findsOneWidget);

    // Switch to Home tab -> Deepfake tab badge shows deepfake alert state
    await tester.tap(_navTab('Home'));
    await _settleFrames(tester);
    expect(find.byType(CallGuardScreen), findsNothing);
    expect(
      find.bySemanticsLabel('Call Guard — Deepfake alert'),
      findsOneWidget,
    );

    // Return to Deepfake tab from alert state, stop monitoring, and test photo scan
    await tester.tap(find.bySemanticsLabel('Call Guard — Deepfake alert'));
    await _settleFrames(tester);
    expect(find.text('Deepfake Signs'), findsOneWidget);
    expect(find.text('78%'), findsOneWidget);

    await tester.ensureVisible(find.text('Stop Call Guard'));
    await _settleFrames(tester, ms: 200);
    await tester.tap(find.text('Stop Call Guard'));
    await _settleFrames(tester, ms: 350);
    expect(bridge.stopCallGuardCalls, 1);
    expect(find.text('Start Call Guard'), findsOneWidget);
    // Live session automatically saved into Recent Call & Photo Scans
    expect(find.text('RECENT CALL & PHOTO SCANS'), findsOneWidget);
    expect(find.textContaining('Live Call Guard'), findsOneWidget);

    await tester.ensureVisible(find.text('Scan a Screenshot'));
    await _settleFrames(tester, ms: 200);
    await tester.tap(find.text('Scan a Screenshot'));
    await _settleFrames(tester, ms: 350);
    expect(bridge.pickAndScanCalls, 1);
    expect(find.byType(FaceRegionOverlay), findsOneWidget);
    expect(find.text('FACE · 49%'), findsOneWidget);
    expect(find.text('Upper-center · 24% of frame'), findsAtLeastNWidgets(1));
    expect(find.text('Photo / Screenshot'), findsOneWidget);
    expect(find.text('Check Caller'), findsOneWidget);
    expect(find.text('49%'), findsAtLeastNWidgets(1));
    expect(find.text('Photo Deepfake Scan'), findsOneWidget);
  });

  testWidgets(
      'CallGuardScreen static photo scan with no face shows "No face detected" instead of "Looking for face..."',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    final bridge = _FakeAndroidBridge(
      oneShotScanResult: CallGuardUpdate(
        isRunning: false,
        verdict: 'no_face',
        syntheticPercent: 0,
        faceDeepfakePercent: 0,
        aiVideoPercent: 0,
        realPercent: 0,
        faceDetected: false,
        latencyMs: 28,
        framesAnalyzed: 1,
        timestamp: DateTime.now(),
        imageWidth: 720,
        imageHeight: 1280,
        regionLabel: 'No face found in image',
        captureScope: 'Photo / Screenshot',
      ),
    );
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    await tester.tap(find.bySemanticsLabel('Call Guard'));
    await _settleFrames(tester);

    await tester.tap(find.text('Scan a Screenshot'));
    await _settleFrames(tester, ms: 300);

    expect(find.byType(FaceRegionOverlay), findsOneWidget);
    expect(find.text('No face detected'), findsAtLeastNWidgets(1));
    expect(
      find.textContaining('This detector checks faces for deepfake signs.'),
      findsOneWidget,
    );
    expect(find.text('Looking for face...'), findsNothing);
    expect(find.text('No face found in image'), findsAtLeastNWidgets(1));
  });

  testWidgets(
      'Unified History merges text scans + Call Guard live & photo scans, filters cleanly, opens detail sheet, and deletes previews',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    final bridge = _FakeAndroidBridge(
      oneShotScanResult: CallGuardUpdate(
        isRunning: false,
        verdict: 'deepfake_alert',
        syntheticPercent: 83,
        faceDeepfakePercent: 71,
        aiVideoPercent: 12,
        realPercent: 17,
        faceDetected: true,
        latencyMs: 51,
        framesAnalyzed: 1,
        timestamp: DateTime.now(),
        faceBox: const NormalizedRectBox(
          left: 0.25,
          top: 0.2,
          right: 0.7,
          bottom: 0.65,
        ),
        cropBox: const NormalizedRectBox(
          left: 0.14,
          top: 0.1,
          right: 0.81,
          bottom: 0.75,
        ),
        imageWidth: 720,
        imageHeight: 1280,
        regionLabel: 'Upper-center · 26% of frame',
        captureScope: 'Photo / Screenshot',
        previewImagePath: '/app_private/call_guard_previews/cg_photo_99.jpg',
      ),
    );
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    // 1. Run a text scan via the Home quick-scan field -> Back
    final homeScanField = find
        .descendant(
          of: find.byType(GuardiaHomeScreen),
          matching: find.byType(TextField),
        )
        .first;
    await tester.enterText(
      homeScanField,
      'GCash: Your account will be suspended. Verify now: gcash-verify.xyz',
    );
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await _settleFrames(tester);
    await tester.tap(find.text('Back'));
    await _settleFrames(tester);

    // 2. Open Call Guard -> run live session + stop, then run photo scan
    await tester.tap(find.bySemanticsLabel('Call Guard'));
    await _settleFrames(tester);

    await tester.tap(find.text('Start Call Guard'));
    await _settleFrames(tester, ms: 200);
    bridge.emitCallGuardUpdate(
      CallGuardUpdate(
        isRunning: true,
        verdict: 'natural',
        syntheticPercent: 9,
        faceDeepfakePercent: 5,
        aiVideoPercent: 4,
        realPercent: 91,
        faceDetected: true,
        latencyMs: 36,
        framesAnalyzed: 24,
        timestamp: DateTime.now(),
        faceBox: const NormalizedRectBox(
          left: 0.3,
          top: 0.22,
          right: 0.68,
          bottom: 0.60,
        ),
        cropBox: const NormalizedRectBox(
          left: 0.2,
          top: 0.12,
          right: 0.78,
          bottom: 0.70,
        ),
        imageWidth: 360,
        imageHeight: 720,
        regionLabel: 'Center · 21% of frame',
        captureScope: 'Full screen (360×720)',
        previewImagePath: '/app_private/call_guard_previews/cg_live_1.jpg',
      ),
    );
    await _settleFrames(tester, ms: 200);
    await tester.ensureVisible(find.text('Stop Call Guard'));
    await _settleFrames(tester, ms: 150);
    await tester.tap(find.text('Stop Call Guard'));
    await _settleFrames(tester, ms: 250);

    await tester.ensureVisible(find.text('Scan a Screenshot'));
    await _settleFrames(tester, ms: 150);
    await tester.tap(find.text('Scan a Screenshot'));
    await _settleFrames(tester, ms: 250);

    // 3. Open Unified History directly from CallGuardScreen top-bar clock button
    await tester.tap(find.byTooltip('History'));
    await _settleFrames(tester);

    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('Texts'), findsOneWidget);
    expect(find.text('Call & Photo'), findsOneWidget);

    // All tab shows both Text check and Call/Photo scans together
    expect(find.text('Photo Deepfake Scan'), findsOneWidget);
    expect(find.text('Upper-center · 26% of frame'), findsOneWidget);
    expect(find.textContaining('Live Call Guard'), findsOneWidget);
    expect(find.textContaining('gcash-verify.xyz'), findsOneWidget);

    // Filter -> Texts only
    await tester.tap(find.text('Texts'));
    await _settleFrames(tester, ms: 200);
    expect(find.textContaining('gcash-verify.xyz'), findsOneWidget);
    expect(find.text('Photo Deepfake Scan'), findsNothing);

    // Filter -> Call & Photo only
    await tester.tap(find.text('Call & Photo'));
    await _settleFrames(tester, ms: 200);
    expect(find.text('Photo Deepfake Scan'), findsOneWidget);
    expect(find.textContaining('Live Call Guard'), findsOneWidget);
    expect(find.textContaining('gcash-verify.xyz'), findsNothing);

    // Tap Photo Deepfake Scan -> opens detail sheet with FaceRegionOverlay + Delete
    await tester.tap(find.text('Photo Deepfake Scan'));
    await _settleFrames(tester, ms: 350);
    expect(find.byType(FaceRegionOverlay), findsOneWidget);
    expect(find.text('FACE · 83%'), findsOneWidget);
    expect(find.text('71%'), findsOneWidget);
    expect(find.text('51 ms'), findsOneWidget);

    // Delete single photo scan from detail sheet -> invokes deleteCallGuardPreview
    await tester.ensureVisible(find.text('Delete'));
    await _settleFrames(tester, ms: 150);
    await tester.tap(find.text('Delete'));
    await _settleFrames(tester, ms: 300);
    await tester.tap(find.text('Delete').last);
    await _settleFrames(tester, ms: 350);

    expect(
      bridge.deletedCallGuardPreviews,
      contains('/app_private/call_guard_previews/cg_photo_99.jpg'),
    );
    expect(find.text('Photo Deepfake Scan'), findsNothing);
    expect((await store.loadCallGuardHistory()).length, 1);

    // Clear all -> empties both text & call/photo history + invokes clearCallGuardPreviews
    await tester.tap(find.text('Clear all'));
    await _settleFrames(tester, ms: 250);
    await tester.tap(find.text('Clear all').last);
    await _settleFrames(tester, ms: 350);

    expect(find.text('No checks yet'), findsOneWidget);
    expect(await store.loadHistory(), isEmpty);
    expect(await store.loadCallGuardHistory(), isEmpty);
    expect(bridge.clearCallGuardPreviewsCalls, 1);
  });

  testWidgets(
      'Standalone Messages tab shows scam badge & clean BDO row, stays separate from History, opens SmsThreadScreen, and sends real reply',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );

    final now = DateTime.now();
    final yesterday = now.subtract(const Duration(days: 1));
    const fakeGcashAddr = '+639171112222';
    const fakeGcashBody =
        'GCash Alert: Your account will be suspended today. Verify at gcash-verify.xyz and send your 6-digit OTP.';
    const legitBdoBody =
        'Your BDO Online OTP is 482910. Never share your OTP with anyone.';

    final bridge = _FakeAndroidBridge(
      smsStatus: const SmsGuardStatus(
        isDefaultSms: true,
        hasSmsPermissions: true,
        canSendSms: true,
        hasNotificationPermission: true,
        hasContactsPermission: true,
      ),
      threads: [
        SmsThreadSummary(
          threadId: 101,
          address: fakeGcashAddr,
          contactName: 'GCash Promo',
          body: fakeGcashBody,
          timestamp: now,
          isIncoming: true,
          isRead: false,
          messageCount: 2,
          unreadCount: 1,
        ),
        SmsThreadSummary(
          threadId: 102,
          address: 'BDO',
          contactName: 'BDO Unibank',
          body: legitBdoBody,
          timestamp: now.subtract(const Duration(hours: 2)),
          isIncoming: true,
          isRead: true,
          messageCount: 1,
          unreadCount: 0,
        ),
      ],
      threadMessages: {
        fakeGcashAddr: [
          SmsChatMessage(
            id: 'msg_old_clean',
            address: fakeGcashAddr,
            body: 'Hello po, kamusta kayo?',
            timestamp: yesterday,
            isIncoming: true,
          ),
          SmsChatMessage(
            id: 'msg_scam_today',
            address: fakeGcashAddr,
            body: fakeGcashBody,
            timestamp: now,
            isIncoming: true,
          ),
        ],
        'BDO': [
          SmsChatMessage(
            id: 'msg_bdo_otp',
            address: 'BDO',
            body: legitBdoBody,
            timestamp: now.subtract(const Duration(hours: 2)),
            isIncoming: true,
          ),
        ],
      },
    );
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    // 1. Open standalone SMS tab & verify Start chat FAB clears FloatingPillNav
    await tester.tap(_navTab('SMS'));
    await _settleFrames(tester);

    expect(find.text('GCash Promo'), findsOneWidget);
    expect(find.text('SCAM'), findsOneWidget);
    expect(find.text('BDO Unibank'), findsOneWidget);
    final fabFinder = find.byType(FloatingActionButton);
    final fabPadding = tester.widget<Padding>(
      find.ancestor(of: fabFinder, matching: find.byType(Padding)).first,
    );
    expect(
      fabPadding.padding,
      EdgeInsets.only(
        bottom: FloatingPillNav.fabBottomOffset(
          tester.element(find.byType(MessagesScreen)),
        ),
      ),
    );
    final fabRect = tester.getRect(fabFinder);
    final navRect = tester.getRect(find.byType(FloatingPillNav));
    final barTop = navRect.top + FloatingPillNav.centerFabProtrusion;
    expect(
      fabRect.bottom,
      lessThan(barTop),
      reason: 'Start chat FAB must sit cleanly above the flat docked nav bar',
    );
    expect(
      barTop - fabRect.bottom,
      closeTo(16.0, 2.0),
      reason:
          'Start chat FAB should sit ~16dp above the flat docked nav bar on every device',
    );

    // 2. Verify History screen is 100% separate (ZERO SMS messages in History)
    await tester.tap(_navTab('Home'));
    await _settleFrames(tester);
    final homeScrollable = find
        .descendant(
          of: find.byType(GuardiaHomeScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    final seeAllHistory = find.text('See all');
    await tester.scrollUntilVisible(
      seeAllHistory,
      200,
      scrollable: homeScrollable,
    );
    await tester.tap(seeAllHistory);
    await _settleFrames(tester);
    expect(find.text('No checks yet'), findsOneWidget);
    expect(find.text('GCash Promo'), findsNothing);
    expect(find.text('BDO Unibank'), findsNothing);
    await tester.tap(find.text('Back'));
    await _settleFrames(tester);

    // 3. Return to SMS tab and open SmsThreadScreen for Fake GCash thread
    await tester.tap(_navTab('SMS'));
    await _settleFrames(tester);
    await tester.tap(find.text('GCash Promo'));
    await _settleFrames(tester);

    expect(find.byType(SmsThreadScreen), findsOneWidget);
    expect(find.text('GCash Promo'), findsOneWidget);
    expect(find.text(fakeGcashAddr), findsOneWidget);
    expect(find.text('Yesterday'), findsOneWidget);
    expect(find.text('Today'), findsOneWidget);
    expect(find.textContaining('HIGH SCAM RISK'), findsOneWidget);
    expect(find.text('Inspect Red Flags & Link X-Ray →'), findsOneWidget);
    expect(bridge.markedReadThreads, contains(fakeGcashAddr));

    // Clean incoming bubble has ZERO noisy footer bar
    expect(find.text('View scan details'), findsNothing);

    // 4. Tap 1-tap Inspect Red Flags & Link X-Ray -> opens ResultScreen
    await tester.tap(find.text('Inspect Red Flags & Link X-Ray →'));
    await _settleFrames(tester);
    expect(find.text('Scan Result'), findsOneWidget);
    expect(find.text('LINK X-RAY'), findsOneWidget);

    await tester.tap(find.text('Back'));
    await _settleFrames(tester);
    expect(find.byType(SmsThreadScreen), findsOneWidget);

    // 5. Verify automatic SMS character counter chip (> 120 chars & multi-SMS)
    final composer = find.byType(TextField);
    await tester.enterText(composer, 'A' * 145);
    await tester.pump();
    expect(find.text('145/160 · 1 SMS'), findsOneWidget);

    await tester.enterText(composer, 'A' * 205);
    await tester.pump();
    expect(find.text('205 · 2 SMS'), findsOneWidget);

    // 6. Send a real SMS reply via AndroidBridge.sendSms
    await tester.enterText(composer, 'Stop texting this scam.');
    await tester.pump();
    await tester.tap(find.bySemanticsLabel('Send SMS'));
    await _settleFrames(tester, ms: 650);

    expect(bridge.sentMessages.length, 1);
    expect(bridge.sentMessages.first.address, fakeGcashAddr);
    expect(bridge.sentMessages.first.body, 'Stop texting this scam.');
    expect(find.text('Stop texting this scam.'), findsOneWidget);
    expect(find.textContaining('· SMS'), findsOneWidget);

    // 7. Long-press clean bubble -> action sheet -> Delete message (confirmed)
    await tester.ensureVisible(find.text('Hello po, kamusta kayo?'));
    await _settleFrames(tester, ms: 200);
    await tester.longPress(find.text('Hello po, kamusta kayo?'));
    await _settleFrames(tester, ms: 350);
    expect(find.text('Select messages'), findsOneWidget);
    expect(find.text('Copy text'), findsOneWidget);
    expect(find.text('Scan with Guardia'), findsOneWidget);
    expect(find.text('Delete message'), findsOneWidget);

    await tester.tap(find.text('Delete message'));
    await _settleFrames(tester, ms: 300);
    await tester.tap(find.text('Delete').last);
    await _settleFrames(tester, ms: 350);
    expect(bridge.deletedMessageIds, contains('msg_old_clean'));
    expect(find.text('Hello po, kamusta kayo?'), findsNothing);
  });

  testWidgets(
      'Cold-start and warm-start Android Share intake opens ResultScreen directly',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    final bridge = _FakeAndroidBridge(
      initialSharedText:
          'BDO Alert: Your account is locked. Verify now at bdo-verify.xyz and send OTP.',
    );
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
      ),
    );
    await _settleFrames(tester);

    expect(find.text('Scan Result'), findsOneWidget);
    expect(find.text('High scam risk'), findsAtLeastNWidgets(1));
    expect(find.text('Shared'), findsOneWidget);

    bridge.emitWarmShare('Hello po, meeting natin bukas 9am sa office.');
    await _settleFrames(tester);

    expect(find.text('No obvious red flags'), findsAtLeastNWidgets(1));
  });

  testWidgets(
      'Cold-start sms: deep link switches to Messages tab and opens SmsThreadScreen directly',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    final now = DateTime.now();
    const targetAddr = '+639179998888';

    final bridge = _FakeAndroidBridge(
      initialSmsTarget: targetAddr,
      smsStatus: const SmsGuardStatus(
        isDefaultSms: true,
        hasSmsPermissions: true,
        canSendSms: true,
        hasContactsPermission: true,
      ),
      threads: [
        SmsThreadSummary(
          threadId: 201,
          address: targetAddr,
          contactName: 'Nanay Josie',
          body: 'Nak, nasa bahay na ba kayo?',
          timestamp: now,
          isIncoming: true,
          isRead: true,
          messageCount: 1,
        ),
      ],
      threadMessages: {
        targetAddr: [
          SmsChatMessage(
            id: 'msg_nanay_1',
            address: targetAddr,
            body: 'Nak, nasa bahay na ba kayo?',
            timestamp: now,
            isIncoming: true,
          ),
        ],
      },
    );
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
      ),
    );
    await _settleFrames(tester);

    expect(find.byType(SmsThreadScreen), findsOneWidget);
    expect(find.text('Nanay Josie'), findsOneWidget);
    expect(find.text(targetAddr), findsOneWidget);
    expect(find.text('Nak, nasa bahay na ba kayo?'), findsOneWidget);

    // Popping back reveals Messages tab (Tab 1)
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settleFrames(tester);
    expect(find.byType(SmsThreadScreen), findsNothing);
    expect(find.text('Messages'), findsAtLeastNWidgets(1));
  });

  testWidgets(
      '200% OS font scaling + Big-Text mode renders without overflow across 4+1 dock, History, CallGuardScreen, and SmsThreadScreen',
      (tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(
        bigTextMode: true,
        onboardingCompleted: true,
        scanAnimationEnabled: false,
      ),
    );
    await store.saveCheck(
      analyzer.analyze(
        'GCash Alert: verify at gcash-verify.xyz and send OTP now!',
        source: 'paste',
      ),
    );
    await store.saveCallGuardScan(
      CallGuardHistoryEntry(
        id: 'cg-scale-1',
        source: 'photo_scan',
        verdict: 'deepfake_alert',
        syntheticPercent: 78,
        faceDeepfakePercent: 64,
        aiVideoPercent: 14,
        realPercent: 22,
        faceDetected: true,
        framesAnalyzed: 1,
        latencyMs: 42,
        timestamp: DateTime.now(),
        faceBox: const NormalizedRectBox(
          left: 0.25,
          top: 0.18,
          right: 0.72,
          bottom: 0.62,
        ),
        cropBox: const NormalizedRectBox(
          left: 0.14,
          top: 0.08,
          right: 0.83,
          bottom: 0.72,
        ),
        imageWidth: 720,
        imageHeight: 1280,
        regionLabel: 'Upper-center · 24% of frame',
        captureScope: 'Photo / Screenshot',
      ),
    );

    final now = DateTime.now();
    const scamAddr = '+639171112222';
    final bridge = _FakeAndroidBridge(
      smsStatus: const SmsGuardStatus(
        isDefaultSms: true,
        hasSmsPermissions: true,
        canSendSms: true,
      ),
      threads: [
        SmsThreadSummary(
          threadId: 301,
          address: scamAddr,
          contactName: 'GCash Promo',
          body: 'GCash Alert: verify at gcash-verify.xyz and send OTP now!',
          timestamp: now,
          isIncoming: true,
          isRead: false,
          messageCount: 1,
          unreadCount: 1,
        ),
      ],
      threadMessages: {
        scamAddr: [
          SmsChatMessage(
            id: 'msg_scale_1',
            address: scamAddr,
            body: 'GCash Alert: verify at gcash-verify.xyz and send OTP now!',
            timestamp: now,
            isIncoming: true,
          ),
          SmsChatMessage(
            id: 'msg_scale_2',
            address: scamAddr,
            body: 'Not clicking that link.',
            timestamp: now,
            isIncoming: false,
          ),
        ],
      },
    );
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(360, 780),
          textScaler: TextScaler.linear(2.0),
          disableAnimations: true,
        ),
        child: HintoMunaApp(
          analyzer: analyzer,
          store: store,
          androidBridge: bridge,
          warningCardRenderer: const _FastCardRenderer(),
          skipOnboarding: true,
        ),
      ),
    );
    await _settleFrames(tester, ms: 300);
    expect(tester.takeException(), isNull);

    for (final tab in ['Scam Check', 'Deepfake', 'SMS', 'Calls', 'Home']) {
      await tester.tap(_navTab(tab));
      await _settleFrames(tester, ms: 250);
      final err = tester.takeException();
      expect(
        err,
        isNull,
        reason:
            'Overflow on tab $tab: ${err is FlutterError ? err.toStringDeep() : err}',
      );
    }

    // Open Unified HistoryScreen via Recent Checks "See all" under 200% scaling
    final histScrollable = find
        .descendant(
          of: find.byType(GuardiaHomeScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    final seeAllHist = find.text('See all');
    await tester.scrollUntilVisible(
      seeAllHist,
      200,
      scrollable: histScrollable,
    );
    await tester.tap(seeAllHist);
    await _settleFrames(tester, ms: 250);
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(find.text('Photo Deepfake Scan'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Overflow on HistoryScreen');

    // Open Call Guard detail sheet under 200% scaling
    await tester.tap(find.text('Photo Deepfake Scan'));
    await _settleFrames(tester, ms: 250);
    expect(find.byType(FaceRegionOverlay), findsOneWidget);
    expect(
      tester.takeException(),
      isNull,
      reason: 'Overflow on Call Guard detail sheet',
    );
    await tester.ensureVisible(find.text('Close'));
    await _settleFrames(tester, ms: 150);
    await tester.tap(find.text('Close'));
    await _settleFrames(tester, ms: 250);

    await tester.tap(find.text('Back'));
    await _settleFrames(tester, ms: 250);

    // Open CallGuardScreen via Deepfake tab under 200% scaling (idle + live alert with FaceRegionOverlay)
    await tester.tap(find.bySemanticsLabel('Call Guard'));
    await _settleFrames(tester, ms: 250);
    expect(find.byType(CallGuardScreen), findsOneWidget);
    expect(
      tester.takeException(),
      isNull,
      reason: 'Overflow on CallGuardScreen (idle)',
    );

    bridge.emitCallGuardUpdate(
      CallGuardUpdate(
        isRunning: true,
        verdict: 'deepfake_alert',
        syntheticPercent: 78,
        faceDeepfakePercent: 64,
        aiVideoPercent: 14,
        realPercent: 22,
        faceDetected: true,
        latencyMs: 42,
        framesAnalyzed: 9,
        timestamp: DateTime.now(),
        faceBox: const NormalizedRectBox(
          left: 0.24,
          top: 0.18,
          right: 0.72,
          bottom: 0.62,
        ),
        cropBox: const NormalizedRectBox(
          left: 0.12,
          top: 0.08,
          right: 0.84,
          bottom: 0.72,
        ),
        imageWidth: 360,
        imageHeight: 720,
        regionLabel: 'Upper-center · 24% of frame',
        captureScope: 'Single app (360×720)',
      ),
    );
    await _settleFrames(tester, ms: 250);
    expect(find.byType(FaceRegionOverlay), findsOneWidget);
    expect(find.text('Deepfake Signs'), findsOneWidget);
    expect(find.text('78%'), findsAtLeastNWidgets(1));
    expect(
      tester.takeException(),
      isNull,
      reason: 'Overflow on CallGuardScreen (live telemetry)',
    );

    // Also open SmsThreadScreen under 200% scaling
    await tester.tap(_navTab('SMS'));
    await _settleFrames(tester, ms: 250);
    await tester.tap(find.text('GCash Promo'));
    await _settleFrames(tester, ms: 400);
    expect(find.byType(SmsThreadScreen), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Overflow on SmsThreadScreen');
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settleFrames(tester, ms: 450);
    expect(find.byType(SmsThreadScreen), findsNothing);

    // Open pushed SettingsScreen from Home top-bar gear icon under 200% scaling
    await tester.tap(_navTab('Home'));
    await _settleFrames(tester, ms: 250);
    tester
        .state<ScrollableState>(
          find
              .descendant(
                of: find.byType(GuardiaHomeScreen),
                matching: find.byType(Scrollable),
              )
              .first,
        )
        .position
        .jumpTo(0);
    await _settleFrames(tester, ms: 250);
    await tester.tap(
      find.descendant(
        of: find.byType(GuardiaHomeScreen),
        matching: find.byTooltip('Settings'),
      ),
    );
    await _settleFrames(tester, ms: 250);
    expect(
      tester.takeException(),
      isNull,
      reason: 'Overflow on SettingsScreen at 200% scale',
    );
    final settingsScrollable = find
        .descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    for (final docLabel in [
      'How Guardia Works',
      'Privacy Policy',
      'Terms & Conditions',
    ]) {
      final docRow = find.text(docLabel);
      await tester.scrollUntilVisible(
        docRow,
        240,
        scrollable: settingsScrollable,
      );
      await tester.tap(docRow);
      await _settleFrames(tester, ms: 350);
      expect(find.byType(InfoDocumentScreen), findsOneWidget);
      expect(
        tester.takeException(),
        isNull,
        reason: 'Overflow on InfoDocumentScreen ($docLabel) at 200% scale',
      );
      await tester.tap(find.bySemanticsLabel('Back'));
      await _settleFrames(tester, ms: 350);
      expect(find.byType(InfoDocumentScreen), findsNothing);
    }

    // Open ChangelogScreen from Settings under 200% scaling
    final changelogRow = find.text('Changelog');
    await tester.scrollUntilVisible(
      changelogRow,
      240,
      scrollable: settingsScrollable,
    );
    await tester.tap(changelogRow);
    await _settleFrames(tester, ms: 350);
    expect(find.byType(ChangelogScreen), findsOneWidget);
    expect(
      tester.takeException(),
      isNull,
      reason: 'Overflow on ChangelogScreen at 200% scale',
    );
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settleFrames(tester, ms: 350);
    expect(find.byType(ChangelogScreen), findsNothing);
  });

  testWidgets(
      'Settings v1.1.0 manages Video Call Floating Pill overlay permission, opens Changelog & Play Store Check for Updates, and offline docs',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    final bridge = _FakeAndroidBridge(
      callGuardStatus: const CallGuardStatus(
        isRunning: false,
        hasOverlayPermission: false,
        modelReady: true,
      ),
    );
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(GuardiaHomeScreen),
        matching: find.byTooltip('Settings'),
      ),
    );
    await _settleFrames(tester);

    // 5 streamlined sections + v1.2.0 release metadata
    expect(find.text('PROTECTION'), findsOneWidget);
    expect(find.text('APPEARANCE'), findsOneWidget);
    expect(find.text('PREFERENCES'), findsOneWidget);
    expect(find.text('DATA & GUIDE'), findsOneWidget);
    expect(find.text('HELP, LEGAL & ABOUT'), findsOneWidget);
    expect(find.textContaining('v1.5.0'), findsWidgets);
    expect(find.textContaining('Rules 2.1.0'), findsOneWidget);

    // Configure Protection sheet -> Floating Bubble triggers disclosure + overlay permission & flips Off -> On
    await tester.tap(find.text('Configure Protection'));
    await _settleFrames(tester, ms: 300);
    expect(find.text('Floating Bubble (Deepfake)'), findsOneWidget);
    await tester.tap(find.text('Floating Bubble (Deepfake)'));
    await _settleFrames(tester, ms: 250);
    expect(find.text('PRIVACY DISCLOSURE'), findsOneWidget);
    await tester.tap(find.text('Enable Bubble'));
    await _settleFrames(tester, ms: 250);
    expect(bridge.overlayRequestCalls, 1);
    expect(find.text('On'), findsWidgets);

    // Close Protection sheet cleanly before scrolling Settings
    await tester.binding.handlePopRoute();
    await _settleFrames(tester, ms: 300);

    final settingsScrollable = find
        .descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        )
        .first;

    // 0. Changelog & Play Store Check for Updates
    await tester.scrollUntilVisible(
      find.text('Changelog'),
      250,
      scrollable: settingsScrollable,
    );
    await tester.tap(find.text('Changelog'));
    await _settleFrames(tester);
    expect(find.byType(ChangelogScreen), findsOneWidget);
    expect(find.text('Guardia v1.5.0'), findsOneWidget);
    expect(find.text('LATEST'), findsOneWidget);
    expect(find.text('v1.2.0'), findsOneWidget);
    await tester.tap(find.text('Check for Updates on Play Store'));
    await _settleFrames(tester, ms: 250);
    expect(bridge.openPlayStoreListingCalls, 1);
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settleFrames(tester);

    // 1. How Guardia Works
    await tester.scrollUntilVisible(
      find.text('How Guardia Works'),
      -250,
      scrollable: settingsScrollable,
    );
    await tester.tap(find.text('How Guardia Works'));
    await _settleFrames(tester);
    expect(find.byType(InfoDocumentScreen), findsOneWidget);
    expect(find.text('Unified Scam Check & Guardia AI'), findsOneWidget);
    expect(find.text('Video Call Deepfake Guard'), findsOneWidget);
    expect(find.text('Protected SMS Inbox'), findsOneWidget);
    expect(find.text('Offline CallBlock'), findsOneWidget);
    expect(find.text('Unified History'), findsOneWidget);
    expect(find.text('Honest Limits'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settleFrames(tester);

    // 2. Privacy Policy
    await tester.scrollUntilVisible(
      find.text('Privacy Policy'),
      250,
      scrollable: settingsScrollable,
    );
    await tester.tap(find.text('Privacy Policy'));
    await _settleFrames(tester);
    expect(find.byType(InfoDocumentScreen), findsOneWidget);
    expect(
      find.text('Effective Date: December 2026 · Version 1.5.0'),
      findsOneWidget,
    );
    expect(find.textContaining('ROLE_CALL_SCREENING'), findsWidgets);
    expect(find.textContaining('INTERNET'), findsWidgets);
    expect(find.textContaining('huggingface.co'), findsOneWidget);
    expect(
      find.textContaining('generativelanguage.googleapis.com'),
      findsOneWidget,
    );
    expect(find.textContaining('READ_SMS'), findsOneWidget);
    expect(find.text('salag.vercel.app/privacy'), findsOneWidget);
    expect(find.text('infotech.dale03@gmail.com'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settleFrames(tester);

    // 3. Terms & Conditions
    await tester.scrollUntilVisible(
      find.text('Terms & Conditions'),
      250,
      scrollable: settingsScrollable,
    );
    await tester.tap(find.text('Terms & Conditions'));
    await _settleFrames(tester);
    expect(find.byType(InfoDocumentScreen), findsOneWidget);
    expect(find.text('Free & Open-Source Software'), findsOneWidget);
    expect(find.text('Informational Second Opinion Only'), findsOneWidget);
    expect(
      find.text('Third-Party AI Models & Carrier SMS Charges'),
      findsOneWidget,
    );
    expect(find.text('Your Responsibility'), findsOneWidget);
    expect(find.text('No Warranty & Limitation of Liability'), findsOneWidget);
    expect(find.text('salag.vercel.app/terms'), findsOneWidget);
    expect(find.text('github.com/b0urbonn/salag'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settleFrames(tester);
    expect(find.byType(InfoDocumentScreen), findsNothing);
  });

  testWidgets(
      'Messages Default SMS setup shows prominent in-app privacy disclosure, respects decline, and requests ROLE_SMS only on explicit consent',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    final bridge = _FakeAndroidBridge(
      smsStatus: const SmsGuardStatus(
        isDefaultSms: false,
        hasSmsPermissions: false,
        canSendSms: false,
      ),
    );
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    await tester.tap(_navTab('SMS'));
    await _settleFrames(tester);

    expect(find.text('Set as Default SMS App'), findsOneWidget);
    expect(find.text('Allow SMS Listener Only'), findsNothing);

    // Tap Set as Default SMS App -> shows prominent disclosure before OS prompt
    await tester.tap(find.text('Set as Default SMS App'));
    await _settleFrames(tester, ms: 250);
    expect(find.text('PRIVACY DISCLOSURE'), findsOneWidget);
    expect(find.text('Before enabling Default SMS'), findsOneWidget);
    expect(bridge.requestDefaultSmsRoleCalls, 0);

    // Declining ("Not now") closes disclosure without requesting permissions
    await tester.tap(find.text('Not now'));
    await _settleFrames(tester, ms: 250);
    expect(find.text('PRIVACY DISCLOSURE'), findsNothing);
    expect(bridge.requestDefaultSmsRoleCalls, 0);

    // Accepting ("Continue") triggers OS Default SMS Role prompt
    await tester.tap(find.text('Set as Default SMS App'));
    await _settleFrames(tester, ms: 250);
    await tester.tap(find.text('Continue'));
    await _settleFrames(tester, ms: 250);
    expect(bridge.requestDefaultSmsRoleCalls, 1);
  });

  testWidgets(
      'Messages & Thread multi-select: Select All, Bulk Mark Read, Bulk Delete, and safe Copy OTP chip',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );

    final now = DateTime.now();
    const scam1Addr = '+639171000001';
    const scam2Addr = '+639171000002';
    const bdoAddr = 'BDO';
    const scam1Body =
        'GCash Alert: Verify at gcash-verify.xyz and reply OTP 999888 now.';
    const scam2Body =
        'LBC Delivery: Install LBC_Track_v2.apk at https://lbc-apk-track.top/LBC_Track_v2.apk';
    const bdoOtpBody =
        'Your BDO Online OTP is 482910. Never share your OTP with anyone.';

    final bridge = _FakeAndroidBridge(
      smsStatus: const SmsGuardStatus(
        isDefaultSms: true,
        hasSmsPermissions: true,
        canSendSms: true,
      ),
      threads: [
        SmsThreadSummary(
          threadId: 501,
          address: scam1Addr,
          contactName: 'Fake GCash',
          body: scam1Body,
          timestamp: now,
          isIncoming: true,
          isRead: false,
          messageCount: 2,
          unreadCount: 1,
        ),
        SmsThreadSummary(
          threadId: 502,
          address: scam2Addr,
          contactName: 'Fake LBC',
          body: scam2Body,
          timestamp: now.subtract(const Duration(minutes: 5)),
          isIncoming: true,
          isRead: false,
          messageCount: 1,
          unreadCount: 1,
        ),
        SmsThreadSummary(
          threadId: 503,
          address: bdoAddr,
          contactName: 'BDO Unibank',
          body: bdoOtpBody,
          timestamp: now.subtract(const Duration(minutes: 10)),
          isIncoming: true,
          isRead: false,
          messageCount: 2,
          unreadCount: 1,
        ),
      ],
      threadMessages: {
        scam1Addr: [
          SmsChatMessage(
            id: 's1_m1',
            address: scam1Addr,
            body: scam1Body,
            timestamp: now,
            isIncoming: true,
          ),
        ],
        bdoAddr: [
          SmsChatMessage(
            id: 'bdo_m1',
            address: bdoAddr,
            body: bdoOtpBody,
            timestamp: now.subtract(const Duration(minutes: 10)),
            isIncoming: true,
          ),
          SmsChatMessage(
            id: 'bdo_m2',
            address: bdoAddr,
            body: 'Thanks!',
            timestamp: now.subtract(const Duration(minutes: 9)),
            isIncoming: false,
          ),
        ],
      },
    );
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    await tester.tap(_navTab('SMS'));
    await _settleFrames(tester);

    // 1. Open BDO thread -> verify safe Copy OTP chip renders on clean OTP bubble
    await tester.tap(find.text('BDO Unibank'));
    await _settleFrames(tester);
    expect(find.text('Copy OTP · 482910'), findsOneWidget);

    // 2. Enter in-thread multi-select via top-bar Select button -> Select all -> Bulk delete
    await tester.tap(find.bySemanticsLabel('Select messages'));
    await _settleFrames(tester, ms: 250);
    await tester.tap(find.text('Select all'));
    await _settleFrames(tester, ms: 200);
    expect(find.text('2 selected'), findsOneWidget);
    expect(find.text('Deselect all'), findsOneWidget);
    await tester.tap(find.text('Delete (2)'));
    await _settleFrames(tester, ms: 250);
    await tester.tap(find.text('Delete (2)').last);
    await _settleFrames(tester, ms: 300);
    expect(bridge.deletedMessageIds, containsAll(['bdo_m1', 'bdo_m2']));
    expect(find.text('No messages yet.'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Back'));
    await _settleFrames(tester);

    // 3. Open Fake GCash thread -> verify flagged scam OTP NEVER shows Copy OTP chip
    await tester.tap(find.text('Fake GCash'));
    await _settleFrames(tester);
    expect(find.textContaining('Copy OTP'), findsNothing);
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settleFrames(tester);

    // 4. Messages inbox multi-select: long-press -> Select All -> Bulk Mark Read
    await tester.longPress(find.text('BDO Unibank'));
    await _settleFrames(tester, ms: 250);
    await tester.tap(find.text('Select all'));
    await _settleFrames(tester, ms: 200);
    expect(find.text('3 selected'), findsOneWidget);
    await tester.tap(find.text('Mark read'));
    await _settleFrames(tester, ms: 350);
    expect(bridge.markedReadThreadIds, containsAll([502]));

    // 5. Filter by Scam Alerts -> long-press -> Select all (2 scam threads) -> Bulk Delete
    await tester.tap(find.text('Scam Alerts'));
    await _settleFrames(tester, ms: 200);
    await tester.longPress(find.text('Fake GCash'));
    await _settleFrames(tester, ms: 200);
    await tester.tap(find.text('Select all'));
    await _settleFrames(tester, ms: 200);
    expect(find.text('2 selected'), findsOneWidget);
    await tester.tap(find.text('Delete (2)'));
    await _settleFrames(tester, ms: 250);
    await tester.tap(find.text('Delete (2)').last);
    await _settleFrames(tester, ms: 350);

    expect(bridge.deletedThreadIds, containsAll([501, 502]));
    expect(find.text('Fake GCash'), findsNothing);
    expect(find.text('Fake LBC'), findsNothing);
  });

  testWidgets(
      'Unified History multi-select, Select All & bulk delete removes text and photo scans with previews',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    await store.saveCheck(
      analyzer.analyze(
        'GCash: Verify at gcash-verify.xyz now!',
        source: 'paste',
        now: DateTime(2026, 12, 24, 10, 0),
      ),
    );
    await store.saveCheck(
      analyzer.analyze(
        'Ma nasa bahay na ako',
        source: 'paste',
        now: DateTime(2026, 12, 24, 10, 5),
      ),
    );
    await store.saveCallGuardScan(
      CallGuardHistoryEntry(
        id: 'cg-bulk-1',
        source: 'photo_scan',
        verdict: 'deepfake_alert',
        syntheticPercent: 80,
        faceDeepfakePercent: 68,
        aiVideoPercent: 12,
        realPercent: 20,
        faceDetected: true,
        framesAnalyzed: 1,
        latencyMs: 44,
        timestamp: DateTime(2026, 12, 24, 10, 10),
        previewImagePath: '/app_private/call_guard_previews/cg_bulk_1.jpg',
      ),
    );

    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    final bulkHomeScrollable = find
        .descendant(
          of: find.byType(GuardiaHomeScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    final bulkSeeAll = find.text('See all');
    await tester.scrollUntilVisible(
      bulkSeeAll,
      200,
      scrollable: bulkHomeScrollable,
    );
    await tester.tap(bulkSeeAll);
    await _settleFrames(tester);

    await tester.tap(find.text('Select'));
    await _settleFrames(tester, ms: 200);
    await tester.tap(find.text('Select all'));
    await _settleFrames(tester, ms: 200);
    expect(find.text('3 selected'), findsOneWidget);

    await tester.tap(find.text('Delete (3)'));
    await _settleFrames(tester, ms: 250);
    await tester.tap(find.text('Delete (3)').last);
    await _settleFrames(tester, ms: 350);

    expect(find.text('No checks yet'), findsOneWidget);
    expect(await store.loadHistory(), isEmpty);
    expect(await store.loadCallGuardHistory(), isEmpty);
    expect(
      bridge.deletedCallGuardPreviews,
      contains('/app_private/call_guard_previews/cg_bulk_1.jpg'),
    );
  });

  testWidgets(
      'Call Guard floating pill / notification nav intent opens CallGuardScreen directly',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    expect(find.byType(CallGuardScreen), findsNothing);
    bridge.emitNavEvent(const NavIntentEvent(type: 'open_call_guard'));
    await _settleFrames(tester);
    expect(find.byType(CallGuardScreen), findsOneWidget);
  });

  testWidgets(
      'CheckScreen live pre-scan signal pills appear for URL/OTP/fee/urgency and Home recent checks list shows latest scans',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    await store.saveCheck(
      analyzer.analyze(
        'GCash Alert: Verify at gcash-verify.xyz and reply OTP 999888 now.',
        source: 'paste',
        now: DateTime(2026, 12, 24, 9, 0),
      ),
    );
    await store.saveCheck(
      analyzer.analyze(
        'Ma nasa bahay na ako, mag-ingat ka.',
        source: 'paste',
        now: DateTime(2026, 12, 24, 9, 5),
      ),
    );
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester, ms: 900);

    // GuardiaHeroCanopy renders at top of Home with Settings control
    expect(find.byType(GuardiaHeroCanopy), findsOneWidget);
    expect(find.byTooltip('History'), findsNothing);

    // Recent checks card lists the latest scans (no Recent/Flagged filter)
    final homeScrollable = find
        .descendant(
          of: find.byType(GuardiaHomeScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.textContaining('GCash Alert: Verify at gcash-verify.xyz'),
      240,
      scrollable: homeScrollable,
    );
    await _settleFrames(tester, ms: 200);
    expect(find.textContaining('GCash Alert: Verify at gcash-verify.xyz'), findsOneWidget);
    expect(find.textContaining('Ma nasa bahay'), findsOneWidget);

    // Switch to unified Scam Check tab -> live pre-scan signal pills + Clear
    await tester.tap(_navTab('Scam Check'));
    await _settleFrames(tester, ms: 350);
    expect(find.byType(GuardiaChatScreen), findsOneWidget);

    // No pre-scan signal pills before typing
    expect(find.text('1 link'), findsNothing);
    expect(find.text('OTP / PIN mention'), findsNothing);
    expect(find.text('Money / fee mention'), findsNothing);
    expect(find.text('Urgency phrasing'), findsNothing);

    // Type message containing URL + OTP + ₱ fee + urgency phrasing
    final chatField = find
        .descendant(
          of: find.byType(GuardiaChatScreen),
          matching: find.byType(TextField),
        )
        .first;
    await tester.enterText(
      chatField,
      'URGENT: Pay ₱150 fee within 24 hours at https://gcash-verify.xyz and reply your OTP.',
    );
    await _settleFrames(tester, ms: 350);

    expect(find.text('1 link'), findsOneWidget);
    expect(find.text('OTP / PIN mention'), findsOneWidget);
    expect(find.text('Money / fee mention'), findsOneWidget);
    expect(find.text('Urgency phrasing'), findsOneWidget);
    expect(find.text('Full Report →'), findsNothing);

    // Clearing input removes all pre-scan signal pills
    await tester.tap(find.text('Clear'));
    await _settleFrames(tester, ms: 300);
    expect(find.text('1 link'), findsNothing);
    expect(find.text('OTP / PIN mention'), findsNothing);
    expect(find.text('Money / fee mention'), findsNothing);
    expect(find.text('Urgency phrasing'), findsNothing);
  });

  testWidgets(
      'HistoryScreen GuardiaSearchPill filters text and call scans live and shows GuardiaEmptyState on zero matches',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    await store.saveCheck(
      analyzer.analyze(
        'GCash Alert: Verify account at gcash-verify.xyz immediately.',
        source: 'paste',
        now: DateTime(2026, 12, 24, 10, 0),
      ),
    );
    await store.saveCheck(
      analyzer.analyze(
        'Ma nasa bahay na ako, kumain ka na ba?',
        source: 'paste',
        now: DateTime(2026, 12, 24, 10, 5),
      ),
    );
    await store.saveCallGuardScan(
      CallGuardHistoryEntry(
        id: 'cg-search-1',
        source: 'photo_scan',
        verdict: 'deepfake_alert',
        syntheticPercent: 82,
        faceDeepfakePercent: 70,
        aiVideoPercent: 12,
        realPercent: 18,
        faceDetected: true,
        framesAnalyzed: 1,
        latencyMs: 39,
        timestamp: DateTime(2026, 12, 24, 10, 10),
        regionLabel: 'Center · 28% of frame',
        captureScope: 'Photo / Screenshot',
      ),
    );

    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    final searchHomeScrollable = find
        .descendant(
          of: find.byType(GuardiaHomeScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    final searchSeeAll = find.text('See all');
    await tester.scrollUntilVisible(
      searchSeeAll,
      200,
      scrollable: searchHomeScrollable,
    );
    await tester.tap(searchSeeAll);
    await _settleFrames(tester);

    expect(find.byType(HistoryScreen), findsOneWidget);
    final searchPill = find.byType(GuardiaSearchPill);
    expect(searchPill, findsOneWidget);
    final searchField = find.descendant(
      of: searchPill,
      matching: find.byType(TextField),
    );

    // Filter to GCash text scan
    await tester.enterText(searchField, 'gcash-verify');
    await _settleFrames(tester, ms: 300);
    expect(find.textContaining('gcash-verify.xyz'), findsOneWidget);
    expect(find.textContaining('Ma nasa bahay'), findsNothing);
    expect(find.text('Photo Deepfake Scan'), findsNothing);

    // Filter to Call Guard photo scan
    await tester.enterText(searchField, 'Photo Deepfake');
    await _settleFrames(tester, ms: 300);
    expect(find.text('Photo Deepfake Scan'), findsOneWidget);
    expect(find.textContaining('gcash-verify.xyz'), findsNothing);

    // Zero matches -> GuardiaEmptyState renders with Clear search CTA
    await tester.enterText(searchField, 'zzz_no_such_scan_404');
    await _settleFrames(tester, ms: 300);
    expect(find.byType(GuardiaEmptyState), findsOneWidget);
    expect(find.text('No matching scans'), findsOneWidget);

    // Clear search restores all scans
    await tester.ensureVisible(find.text('Clear search'));
    await _settleFrames(tester, ms: 200);
    await tester.tap(find.text('Clear search'));
    await _settleFrames(tester, ms: 300);
    expect(find.byType(GuardiaEmptyState), findsNothing);
    expect(find.text('Photo Deepfake Scan'), findsOneWidget);
    expect(find.textContaining('gcash-verify.xyz'), findsOneWidget);
  });

  testWidgets(
      'MessagesScreen OTPs filter isolates clean OTP threads with 1-tap Copy OTP pill and excludes high-risk scam threads',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );

    final now = DateTime.now();
    const scamAddr = '+639179990001';
    const bdoAddr = 'BDO';
    const momAddr = '+639179990002';
    const scamBody =
        'GCash Alert: Verify at gcash-verify.xyz and reply OTP 999888 now.';
    const bdoOtpBody =
        'Your BDO Online OTP is 482910. Never share your OTP with anyone.';
    const momBody = 'Anak nasa bahay na ako, mag-ingat ka.';

    final bridge = _FakeAndroidBridge(
      smsStatus: const SmsGuardStatus(
        isDefaultSms: true,
        hasSmsPermissions: true,
        canSendSms: true,
      ),
      threads: [
        SmsThreadSummary(
          threadId: 601,
          address: scamAddr,
          contactName: 'Fake GCash',
          body: scamBody,
          timestamp: now,
          isIncoming: true,
          isRead: false,
          messageCount: 1,
          unreadCount: 1,
        ),
        SmsThreadSummary(
          threadId: 602,
          address: bdoAddr,
          contactName: 'BDO Unibank',
          body: bdoOtpBody,
          timestamp: now.subtract(const Duration(minutes: 2)),
          isIncoming: true,
          isRead: false,
          messageCount: 1,
          unreadCount: 1,
        ),
        SmsThreadSummary(
          threadId: 603,
          address: momAddr,
          contactName: 'Nanay',
          body: momBody,
          timestamp: now.subtract(const Duration(minutes: 4)),
          isIncoming: true,
          isRead: true,
          messageCount: 1,
          unreadCount: 0,
        ),
      ],
    );
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    await tester.tap(_navTab('SMS'));
    await _settleFrames(tester);

    // Clean BDO OTP row displays 1-tap Copy OTP pill; Fake GCash scam OTP NEVER does
    expect(find.text('Copy OTP 482910'), findsOneWidget);
    expect(find.textContaining('999888'), findsOneWidget); // message body preview
    expect(find.text('Copy OTP 999888'), findsNothing);

    // Tap OTPs quick filter -> isolates ONLY verified-clean OTP threads
    await tester.tap(find.text('OTPs'));
    await _settleFrames(tester, ms: 300);

    expect(find.text('BDO Unibank'), findsOneWidget);
    expect(find.text('Copy OTP 482910'), findsOneWidget);
    expect(find.text('Fake GCash'), findsNothing);
    expect(find.text('Nanay'), findsNothing);

    // Tapping 1-tap Copy OTP updates pill state cleanly without navigating away
    await tester.ensureVisible(find.text('Copy OTP 482910'));
    await _settleFrames(tester, ms: 150);
    await tester.tap(find.text('Copy OTP 482910'));
    await tester.pump();
    await _settleFrames(tester, ms: 250);
    expect(find.byType(SmsThreadScreen), findsNothing);
    expect(find.text('Copied 482910'), findsOneWidget);
    // Advance past 2.2s copied reset timer so no pending timer remains
    await tester.pump(const Duration(milliseconds: 2300));
  });

  testWidgets(
      'SmsThreadScreen Quick Safe-Verify reply chip pre-fills draft on flagged thread without auto-sending',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );

    final now = DateTime.now();
    const scamAddr = '+639178880001';
    const scamBody =
        'GCash Alert: Verify at gcash-verify.xyz and reply OTP 999888 now.';

    final bridge = _FakeAndroidBridge(
      smsStatus: const SmsGuardStatus(
        isDefaultSms: true,
        hasSmsPermissions: true,
        canSendSms: true,
      ),
      threads: [
        SmsThreadSummary(
          threadId: 701,
          address: scamAddr,
          contactName: 'Suspicious Sender',
          body: scamBody,
          timestamp: now,
          isIncoming: true,
          isRead: false,
          messageCount: 1,
          unreadCount: 1,
        ),
      ],
      threadMessages: {
        scamAddr: [
          SmsChatMessage(
            id: 'flag_m1',
            address: scamAddr,
            body: scamBody,
            timestamp: now,
            isIncoming: true,
          ),
        ],
      },
    );
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    await tester.tap(_navTab('SMS'));
    await _settleFrames(tester);
    await tester.tap(find.text('Suspicious Sender'));
    await _settleFrames(tester);

    expect(find.byType(SmsThreadScreen), findsOneWidget);
    expect(find.text('Verify on voice call first'), findsOneWidget);

    await tester.tap(find.text('Verify on voice call first'));
    await _settleFrames(tester, ms: 250);

    // Draft is pre-filled in composer WITHOUT auto-sending
    expect(bridge.sentMessages, isEmpty);
    final composerField = tester.widget<TextField>(find.byType(TextField).last);
    expect(
      composerField.controller?.text,
      'I will not click any links or send money yet. Please call me on my saved number first so I can verify.',
    );
    // Quick Safe-Verify bar hides once draft is populated
    expect(find.text('Verify on voice call first'), findsNothing);
  });

  testWidgets(
      'CallGuardScreen interactive 4-step Live Caller Challenge toggles checkmarks, updates progress counter, and resets cleanly',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    await tester.tap(find.bySemanticsLabel('Call Guard'));
    await _settleFrames(tester);

    expect(find.byType(CallGuardScreen), findsOneWidget);

    // Scroll to the 4-step challenge checklist inside CallGuardScreen
    final callGuardScrollable = find
        .descendant(
          of: find.byType(CallGuardScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Secret Question'),
      240,
      scrollable: callGuardScrollable,
    );
    await _settleFrames(tester, ms: 200);

    expect(find.text('0 / 4 checked'), findsOneWidget);
    expect(find.text('Reset'), findsNothing);

    // Tap step 1 -> 1 / 4 checked, then toggle off -> 0 / 4 checked
    await tester.ensureVisible(find.text('Hand-Wave Test'));
    await _settleFrames(tester, ms: 150);
    await tester.tap(find.text('Hand-Wave Test'));
    await _settleFrames(tester, ms: 200);
    expect(find.text('1 / 4 checked'), findsOneWidget);
    expect(find.text('Reset'), findsOneWidget);

    await tester.tap(find.text('Hand-Wave Test'));
    await _settleFrames(tester, ms: 200);
    expect(find.text('0 / 4 checked'), findsOneWidget);
    expect(find.text('Reset'), findsNothing);

    // Check all 4 steps
    for (final stepTitle in const [
      'Hand-Wave Test',
      'Side-Profile Test',
      'Lighting / Object Check',
      'Secret Question',
    ]) {
      await tester.ensureVisible(find.text(stepTitle));
      await tester.tap(find.text(stepTitle));
      await _settleFrames(tester, ms: 150);
    }

    expect(find.text('4 / 4 checked'), findsOneWidget);
    expect(find.text('All 4 live checks completed'), findsOneWidget);

    // Reset clears all 4 checkmarks cleanly
    await tester.ensureVisible(find.text('Reset'));
    await tester.tap(find.text('Reset'));
    await _settleFrames(tester, ms: 250);
    expect(find.text('0 / 4 checked'), findsOneWidget);
    expect(find.text('All 4 live checks completed'), findsNothing);
    expect(find.text('Reset'), findsNothing);
  });

  testWidgets(
      'SettingsScreen header shows offline posture and 4 micro-UI theme swatches switch cleanly',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    final bridge = _FakeAndroidBridge(
      smsStatus: const SmsGuardStatus(
        isDefaultSms: true,
        hasSmsPermissions: true,
        canSendSms: true,
      ),
      callGuardStatus: const CallGuardStatus(
        isRunning: false,
        hasOverlayPermission: true,
        modelReady: true,
      ),
    );
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    await tester.tap(
      find.descendant(
        of: find.byType(GuardiaHomeScreen),
        matching: find.byTooltip('Settings'),
      ),
    );
    await _settleFrames(tester);

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.bySemanticsLabel('Back'), findsOneWidget);

    // Plain header shows offline posture line
    expect(
      find.textContaining('Offline-first · Rules'),
      findsOneWidget,
    );

    // Configure Protection sheet displays Active protection badges
    await tester.tap(find.text('Configure Protection'));
    await _settleFrames(tester, ms: 300);
    expect(find.text('Active'), findsWidgets);
    await tester.binding.handlePopRoute();
    await _settleFrames(tester, ms: 300);

    // Switch through all 4 micro-UI theme swatches: Warm -> Dark -> Contrast -> Light
    for (final (label, expectedTheme) in const [
      ('Warm', AppThemeId.manila),
      ('Dark', AppThemeId.gabi),
      ('Contrast', AppThemeId.araw),
      ('Light', AppThemeId.sage),
    ]) {
      final swatch = find.descendant(
        of: find.byType(SettingsScreen),
        matching: find.text(label),
      );
      await tester.ensureVisible(swatch);
      await _settleFrames(tester, ms: 150);
      await tester.tap(swatch);
      await _settleFrames(tester, ms: 250);
      final persisted = await store.loadSettings();
      expect(persisted.themeId, expectedTheme);
    }
  });

  testWidgets(
      'CallBlock tab manages Android Call Screening role, Smart Block rules, offline PH number lookup, and local Blocklist',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    await tester.tap(_navTab('Calls'));
    await _settleFrames(tester);

    expect(find.byType(CallBlockScreen), findsOneWidget);

    // Call Screening role now lives in Settings -> Configure Protection
    await tester.tap(
      find.descendant(
        of: find.byType(CallBlockScreen),
        matching: find.byTooltip('Settings'),
      ),
    );
    await _settleFrames(tester);
    await tester.tap(find.text('Configure Protection'));
    await _settleFrames(tester, ms: 300);
    await tester.tap(find.text('Call Screening'));
    await _settleFrames(tester, ms: 300);
    expect(bridge.requestCallScreeningRoleCalls, 1);
    expect(find.text('Active'), findsWidgets);

    // Close Protection sheet, then pop SettingsScreen back to CallBlockScreen
    await tester.binding.handlePopRoute();
    await _settleFrames(tester, ms: 250);
    await tester.binding.handlePopRoute();
    await _settleFrames(tester);
    expect(find.byType(CallBlockScreen), findsOneWidget);

    // Toggle International numbers Smart Block rule -> syncs to native
    final beforeSync = bridge.syncCallBlockConfigCalls;
    await tester.tap(find.text('International numbers (non-PH)'));
    await _settleFrames(tester, ms: 250);
    expect(bridge.syncCallBlockConfigCalls, greaterThan(beforeSync));

    // Offline PH number lookup: official hotline 1326 -> Verified Official
    final lookupField = find
        .descendant(
          of: find.byType(CallBlockScreen),
          matching: find.byType(TextField),
        )
        .first;
    await tester.enterText(lookupField, '1326');
    await _settleFrames(tester, ms: 250);
    expect(find.textContaining('Verified Official'), findsOneWidget);

    // Offline PH mobile lookup -> Personal PH Mobile Number caution
    await tester.enterText(lookupField, '09171234567');
    await _settleFrames(tester, ms: 250);
    expect(find.text('Personal PH Mobile Number'), findsOneWidget);

    // Add number to local Blocklist via "+ Block #" FAB modal sheet
    await tester.tap(find.text('Block #'));
    await _settleFrames(tester, ms: 300);
    expect(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text('Add to Blocklist'),
      ),
      findsOneWidget,
    );

    final sheetFields = find.descendant(
      of: find.byType(BottomSheet),
      matching: find.byType(TextField),
    );
    await tester.enterText(sheetFields.at(0), '09171234567');
    await tester.enterText(sheetFields.at(1), 'Fake GCash Agent');
    await _settleFrames(tester, ms: 200);
    await tester.tap(find.text('Block Number'));
    await _settleFrames(tester, ms: 350);

    // Persisted in Blocklist and reflected immediately in lookup + list
    expect(find.text('On Your Blocklist'), findsOneWidget);
    expect(find.textContaining('Fake GCash Agent'), findsAtLeastNWidgets(1));
    final savedBlocklist = await store.loadCallBlocklist();
    expect(savedBlocklist.length, 1);
    expect(savedBlocklist.first.normalizedDigits, '09171234567');
  });

  testWidgets(
      'GuardiaEngineScreen cleanly organizes per-engine panels: Offline Rules, On-Device AI, and Cloud Gemini',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    // Open Guardia AI Engine via Scam Check -> sliders button
    await tester.tap(_navTab('Scam Check'));
    await _settleFrames(tester);
    await tester.tap(find.byTooltip('Guardia AI Engine'));
    await _settleFrames(tester);

    expect(find.byType(GuardiaEngineScreen), findsOneWidget);
    expect(find.text('CHOOSE ENGINE'), findsOneWidget);
    expect(find.text('ACTIVE OFFLINE PIPELINE'), findsOneWidget);
    expect(find.text('PH Scam Rules Engine'), findsOneWidget);

    // Open engine picker dropdown -> switch to On-Device AI
    await tester.tap(find.byKey(const ValueKey('enginePickerCard')));
    await _settleFrames(tester, ms: 300);
    await tester.tap(find.text('On-Device AI'));
    await _settleFrames(tester, ms: 300);
    expect(find.text('MODEL LIBRARY (LITERT-LM)'), findsOneWidget);
    expect(find.text('Balanced'), findsOneWidget);
    expect(find.text('Higher (Vision)'), findsOneWidget);

    // Filter to Vision only -> hides Text-only Balanced, keeps Higher (Vision)
    await tester.tap(find.text('Vision'));
    await _settleFrames(tester, ms: 250);
    expect(find.text('Higher (Vision)'), findsOneWidget);
    expect(find.text('Balanced'), findsNothing);

    // Reopen picker -> switch to Cloud Gemini
    await tester.tap(find.byKey(const ValueKey('enginePickerCard')));
    await _settleFrames(tester, ms: 300);
    await tester.tap(find.text('Cloud Gemini'));
    await _settleFrames(tester, ms: 300);
    expect(find.text('CLOUD GEMINI SETUP'), findsOneWidget);
    expect(find.text('Allow Cloud Gemini'), findsOneWidget);

    // Cloud panel shows Response Style presets -> select Strict (0.2)
    final engineScroll = find
        .descendant(
          of: find.byType(GuardiaEngineScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('Strict · 0.2'),
      250,
      scrollable: engineScroll,
    );
    await tester.tap(find.text('Strict · 0.2'));
    await _settleFrames(tester, ms: 250);

    final savedAi = await store.loadAiConfig();
    expect(savedAi.temperature, closeTo(0.2, 0.01));
  });

  testWidgets(
      'GuardiaChatScreen formats Markdown cleanly (zero raw asterisks), shows Report Scam on flagged scams, and Flag AI only on generative replies',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final store = LocalStore();
    await store.saveSettings(
      const AppSettings(onboardingCompleted: true, scanAnimationEnabled: false),
    );
    await store.saveChatHistory([
      GuardiaChatMessage(
        id: 'u_gen_1',
        isUser: true,
        text: 'Is this legit?',
        createdAt: DateTime(2026, 12, 26, 9, 0),
      ),
      GuardiaChatMessage(
        id: 'a_gen_1',
        isUser: false,
        text:
            '### Verdict\n**HIGH RISK** phishing link detected on `h92hk2hek.com`.\n\n### What To Do Next\n- Do not click `h92hk2hek.com`.\n- Call **CICC 1326** to report.',
        engineTag: 'Cloud · Gemini',
        createdAt: DateTime(2026, 12, 26, 9, 1),
      ),
    ]);
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      HintoMunaApp(
        analyzer: analyzer,
        store: store,
        androidBridge: bridge,
        warningCardRenderer: const _FastCardRenderer(),
        skipOnboarding: true,
      ),
    );
    await _settleFrames(tester);

    await tester.tap(_navTab('Scam Check'));
    await _settleFrames(tester);

    // Markdown rendered cleanly: bold/code text visible via RichText, ZERO literal `**` asterisks!
    expect(
      find.textContaining('HIGH RISK', findRichText: true),
      findsWidgets,
    );
    expect(
      find.textContaining('**HIGH RISK**', findRichText: true),
      findsNothing,
    );
    expect(
      find.textContaining('### Verdict', findRichText: true),
      findsNothing,
    );

    // Generative AI bubble exposes Flag AI -> opens dialog with real actions
    expect(find.text('Flag AI'), findsOneWidget);
    await tester.tap(find.text('Flag AI'));
    await _settleFrames(tester, ms: 300);

    expect(find.text('Flag / Report AI Output'), findsOneWidget);
    expect(find.text('Hide & Flag Locally'), findsOneWidget);
    expect(find.text('Switch to Offline Rules'), findsOneWidget);
    expect(find.text('Send Redacted Feedback via Email'), findsOneWidget);

    await tester.tap(find.text('Unsafe or harmful advice'));
    await _settleFrames(tester, ms: 150);
    await tester.tap(find.text('Hide & Flag Locally'));
    await _settleFrames(tester, ms: 350);

    expect(find.text('Response flagged & hidden locally'), findsOneWidget);
    expect(find.text('Unsafe or harmful advice'), findsOneWidget);

    final persistedConvs = await store.loadChatConversations();
    final persistedChat = persistedConvs.first.messages;
    expect(persistedChat.last.isFlagged, isTrue);
    expect(persistedChat.last.flagReason, 'Unsafe or harmful advice');

    // Dismiss SnackBar covering bottom composer before sending next scam prompt
    ScaffoldMessenger.of(
      tester.element(find.byType(GuardiaChatScreen)),
    ).hideCurrentSnackBar();
    await _settleFrames(tester, ms: 250);

    // Now test an Offline flagged scam message -> shows Full Breakdown + Report Scam (no Flag AI)
    await tester.enterText(
      find.byType(TextField).first,
      'CONGRATULATIONS! FREE 100 Unli Scatter Jili slots! Claim: https://h92hk2hek.com',
    );
    await _settleFrames(tester, ms: 150);
    await tester.tap(find.byTooltip('Send'));
    await _settleFrames(tester, ms: 650);

    expect(find.text('Flag AI'), findsNothing);
    expect(find.text('Full Breakdown →'), findsOneWidget);
    final reportScamBtn = find.text('Report Scam');
    await tester.ensureVisible(reportScamBtn);
    await _settleFrames(tester, ms: 150);
    expect(reportScamBtn, findsOneWidget);

    await tester.tap(reportScamBtn);
    await _settleFrames(tester, ms: 300);
    expect(find.text('Report This Scam'), findsOneWidget);
    expect(find.textContaining('1326'), findsWidgets);
    expect(find.textContaining('1682'), findsWidgets);
  });

  testWidgets(
      'GuardiaEngineScreen saving a Gemini API key does NOT auto-enable cloudConsentAccepted',
      (tester) async {
    final store = LocalStore();
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    GuardiaAiConfig latestConfig = const GuardiaAiConfig(
      engineMode: AiEngineMode.cloud,
      cloudConsentAccepted: false,
      geminiApiKey: '',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.forId(AppThemeId.sage),
        home: GuardiaEngineScreen(
          settings: const AppSettings(onboardingCompleted: true),
          config: latestConfig,
          onUpdateConfig: (next) => latestConfig = next,
          androidBridge: bridge,
          initialFocusMode: AiEngineMode.cloud,
        ),
      ),
    );
    await _settleFrames(tester);

    expect(find.text('CLOUD GEMINI SETUP'), findsOneWidget);
    expect(find.text('Allow Cloud Gemini'), findsOneWidget);

    // Enter API key and tap Save API Key without flipping consent switch
    final keyField = find.byType(TextField).first;
    await tester.enterText(keyField, 'AIzaSyTestKeyValue1234567890');
    await _settleFrames(tester, ms: 150);

    final saveBtn = find.text('Save API Key');
    await tester.ensureVisible(saveBtn);
    await tester.tap(saveBtn);
    await _settleFrames(tester, ms: 300);

    expect(latestConfig.geminiApiKey, 'AIzaSyTestKeyValue1234567890');
    expect(latestConfig.hasGeminiKey, isTrue);
    expect(latestConfig.cloudConsentAccepted, isFalse);
    expect(
      find.textContaining('Toggle "Allow Cloud Gemini" above to activate Cloud mode'),
      findsWidgets,
    );
    expect(await store.loadAiConfig(), isA<GuardiaAiConfig>());
  });

  testWidgets(
      'GuardiaHomeScreen with 3 recent checks renders with zero RenderFlex overflow at 200% font scale',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final checks = [
      analyzer.analyze(
        'GCash Alert: Your account will be suspended within 24 hours. Verify now at https://gcash-verify.xyz with your OTP.',
        source: 'paste',
        now: DateTime(2026, 12, 25, 10, 0),
      ),
      analyzer.analyze(
        'LBC Delivery Notice: Pay ₱95 redelivery fee at https://lbc-parcel-fee.top/track so your package is released today.',
        source: 'paste',
        now: DateTime(2026, 12, 25, 9, 30),
      ),
      analyzer.analyze(
        'Ma nasa bahay na po ako, kakain na kami ng hapunan kasama si ate.',
        source: 'paste',
        now: DateTime(2026, 12, 25, 9, 0),
      ),
    ];

    final overflowErrors = <FlutterErrorDetails>[];
    final previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      overflowErrors.add(details);
    };
    addTearDown(() => FlutterError.onError = previousOnError);

    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.forId(AppThemeId.sage),
        builder: (context, child) {
          final mq = MediaQuery.of(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: const TextScaler.linear(2.0),
              disableAnimations: true,
            ),
            child: child!,
          );
        },
        home: Scaffold(
          body: GuardiaHomeScreen(
            settings: const AppSettings(
              onboardingCompleted: true,
              nickname: 'Juan',
              streakDays: 3,
            ),
            recentHistory: checks,
            historyCount: checks.length,
            callGuardActive: false,
            callGuardAlert: false,
            smsFlaggedCount: 0,
            aiEngineLabel: 'Offline',
            onToggleBigText: () {},
            onOpenHistory: () {},
            onOpenSettings: () {},
            onSelectTab: (_) {},
            onOpenResult: (_) {},
            onOpenEmergencyRescue: () {},
            onOpenLearn: () {},
            onScanText: (_) {},
          ),
        ),
      ),
    );
    await _settleFrames(tester, ms: 500);

    // Scroll to the bottom of Home so all 3 recent checks are laid out & painted
    final scrollable = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.textContaining('Ma nasa bahay'),
      200,
      scrollable: scrollable,
    );
    await _settleFrames(tester, ms: 300);

    expect(find.textContaining('GCash Alert'), findsOneWidget);
    expect(find.textContaining('LBC Delivery Notice'), findsOneWidget);
    expect(find.textContaining('Ma nasa bahay'), findsOneWidget);
    expect(overflowErrors, isEmpty);
  });

  testWidgets(
      'CallBlockScreen shows real empty state (0 fake logs), Call Screening activation banner, and hides dial icon on non-digit entries',
      (tester) async {
    final store = LocalStore();
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.forId(AppThemeId.sage),
        home: Scaffold(
          body: CallBlockScreen(
            settings: const AppSettings(onboardingCompleted: true),
            store: store,
            androidBridge: bridge,
          ),
        ),
      ),
    );
    await _settleFrames(tester);

    // Fresh install: real empty state (0 fake logs, never demo numbers)
    expect(find.text('No blocked calls yet'), findsOneWidget);
    expect(find.text('0917 555 0134'), findsNothing);
    expect(find.text('+63 905 555 0177'), findsNothing);

    // Activation banner is visible when not default Call Screening app
    expect(find.text('Enable Call Screening'), findsOneWidget);
    expect(find.text('Set as Call Screening App'), findsOneWidget);

    await tester.tap(find.text('Set as Call Screening App'));
    await _settleFrames(tester, ms: 350);

    expect(bridge.requestCallScreeningRoleCalls, 1);
    expect(find.text('Call Screening Active · Offline'), findsOneWidget);
    expect(find.text('Set as Call Screening App'), findsNothing);

    // Re-pump with real native logs: one dialable number and one non-digit entry
    final bridgeWithLogs = _FakeAndroidBridge()
      ..callScreeningStatus = const CallScreeningStatus(
        available: true,
        isDefaultScreening: true,
      )
      ..nativeBlockedCallLogs = [
        BlockedCallLogEntry(
          id: 'log_1',
          number: '+63 917 123 4567',
          reason: 'On your Blocklist',
          timestamp: DateTime(2026, 12, 25, 11, 0),
        ),
        BlockedCallLogEntry(
          id: 'log_2',
          number: 'Unknown / Hidden',
          reason: 'Hidden caller ID',
          timestamp: DateTime(2026, 12, 25, 10, 45),
        ),
      ];
    addTearDown(bridgeWithLogs.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.forId(AppThemeId.sage),
        home: Scaffold(
          body: CallBlockScreen(
            settings: const AppSettings(onboardingCompleted: true),
            store: store,
            androidBridge: bridgeWithLogs,
          ),
        ),
      ),
    );
    await _settleFrames(tester);

    final scroll = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(
      find.text('Unknown / Hidden'),
      200,
      scrollable: scroll,
    );
    await _settleFrames(tester, ms: 200);

    expect(find.text('+63 917 123 4567'), findsOneWidget);
    expect(find.text('Unknown / Hidden'), findsOneWidget);
    // Only the numeric entry gets a trailing dial button; non-digit row has none
    expect(find.byTooltip('Call'), findsOneWidget);
  });

  testWidgets(
      'ResultScreen exposes zero-PII Share Warning Card button and renders PNG via WarningCardRenderer',
      (tester) async {
    final analyzer = await _loadRealAnalyzer();
    final result = analyzer.analyze(
      'GCash: Your account will be suspended in 24 hours. Reply OTP 123456 at https://gcash-verify.xyz',
      source: 'paste',
    );
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.forId(AppThemeId.sage),
        home: ResultScreen(
          initialResult: result,
          settings: const AppSettings(onboardingCompleted: true),
          onToggleBigText: () {},
          onToggleImpersonation: (current, _) async => current,
          warningCardRenderer: const _FastCardRenderer(),
          androidBridge: bridge,
          onCheckAnother: () {},
        ),
      ),
    );
    await _settleFrames(tester);

    final shareButton = find.text('Share Warning Card');
    await tester.scrollUntilVisible(
      shareButton,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(shareButton, findsOneWidget);

    await tester.tap(shareButton);
    await _settleFrames(tester, ms: 300);

    expect(bridge.lastSharedPngBytes, isNotNull);
    expect(bridge.lastSharedPngBytes!.isNotEmpty, isTrue);
    expect(bridge.lastSharedCaption, isNotNull);
    expect(bridge.lastSharedCaption, isNot(contains('123456')));
    expect(bridge.lastSharedCaption, isNot(contains('gcash-verify.xyz')));
  });

  test('GeminiCloudClient rejects images larger than 8 MB cleanly', () async {
    final tempDir = await Directory.systemTemp.createTemp('guardia_img_guard_');
    addTearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });
    final bigFile = File('${tempDir.path}/huge.jpg');
    final raf = await bigFile.open(mode: FileMode.write);
    await raf.truncate(GeminiCloudClient.maxImageBytes + 1024);
    await raf.close();

    final client = GeminiCloudClient();
    await expectLater(
      () => client.generate(
        apiKey: 'AIzaTestKey12345',
        systemInstruction: 'Test',
        history: const [],
        prompt: 'Inspect',
        imagePath: bigFile.path,
      ),
      throwsA(
        isA<GeminiCloudException>()
            .having((e) => e.kind, 'kind', GeminiErrorKind.badRequest)
            .having((e) => e.message, 'message', contains('max 8 MB')),
      ),
    );
  });

  testWidgets(
      'CallBlock v2 toggles High-risk scam country codes, identifies Cambodia (+855) & Globe/TM (0917), and supports wildcard prefix blocking',
      (tester) async {
    final store = LocalStore();
    final bridge = _FakeAndroidBridge();
    addTearDown(bridge.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.forId(AppThemeId.sage),
        home: Scaffold(
          body: CallBlockScreen(
            settings: const AppSettings(onboardingCompleted: true),
            store: store,
            androidBridge: bridge,
          ),
        ),
      ),
    );
    await _settleFrames(tester);

    // 1. Toggle High-risk scam country codes switch
    final scamCountriesText = find.text('High-risk scam country codes');
    expect(scamCountriesText, findsOneWidget);
    await tester.tap(scamCountriesText);
    await _settleFrames(tester, ms: 250);
    final savedSettings = await store.loadCallBlockSettings();
    expect(savedSettings.blockScamCountries, isTrue);

    // 2. Lookup +855 Cambodia scam-hub number -> warns & offers 1-tap Block Prefix
    final lookupField = find.byType(TextField).first;
    await tester.enterText(lookupField, '+855 12 345 678');
    await _settleFrames(tester, ms: 250);
    expect(find.textContaining('Cambodia'), findsWidgets);

    // 3. Lookup PH Globe mobile 0917 -> identifies Globe / TM carrier
    await tester.enterText(lookupField, '0917 123 4567');
    await _settleFrames(tester, ms: 250);
    expect(find.textContaining('Globe / TM'), findsWidgets);

    // 4. Verify CallRuleNumber wildcard prefix serialization & matching
    final rule = CallRuleNumber(
      id: 'p1',
      number: '0917555*',
      label: 'Spam range',
      category: 'Gambling / Spam',
      addedAt: DateTime(2026, 12, 26),
      isPrefix: true,
    );
    expect(rule.isPrefix, isTrue);
    expect(rule.normalizedPrefix, '0917555');
    expect(matchesBlockedPrefix('+63 917 555 8899', rule.normalizedPrefix), isTrue);
    expect(matchesBlockedPrefix('0918 555 8899', rule.normalizedPrefix), isFalse);
  });
}
