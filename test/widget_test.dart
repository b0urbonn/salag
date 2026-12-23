import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:hinto_muna/app.dart';
import 'package:hinto_muna/core/card/warning_card_renderer.dart';
import 'package:hinto_muna/core/models/scam_models.dart';
import 'package:hinto_muna/core/platform/android_bridge.dart';
import 'package:hinto_muna/core/rules/scam_analyzer.dart';
import 'package:hinto_muna/core/storage/local_store.dart';
import 'package:hinto_muna/screens/call_guard_screen.dart';
import 'package:hinto_muna/screens/history_screen.dart';
import 'package:hinto_muna/screens/info_document_screen.dart';
import 'package:hinto_muna/screens/messages_screen.dart';
import 'package:hinto_muna/screens/settings_screen.dart';
import 'package:hinto_muna/screens/sms_thread_screen.dart';
import 'package:hinto_muna/widgets/bantay_mascot.dart';
import 'package:hinto_muna/widgets/face_region_overlay.dart';
import 'package:hinto_muna/widgets/floating_pill_nav.dart';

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
  CallGuardUpdate? oneShotScanResult;
  final List<SmsThreadSummary> _threads;
  final Map<String, List<SmsChatMessage>> _threadMessages;

  final StreamController<String> _shareController =
      StreamController<String>.broadcast();
  final StreamController<LiveSmsAlert> _smsController =
      StreamController<LiveSmsAlert>.broadcast();
  final StreamController<CallGuardUpdate> _callGuardController =
      StreamController<CallGuardUpdate>.broadcast();

  Uint8List? lastSharedPngBytes;
  String? lastSharedCaption;
  final List<({String address, String body})> sentMessages = [];
  final List<String> deletedMessageIds = [];
  final List<String> deletedThreads = [];
  final List<String> markedReadThreads = [];
  int startCallGuardCalls = 0;
  int stopCallGuardCalls = 0;
  int overlayRequestCalls = 0;
  int pickAndScanCalls = 0;
  final List<String> deletedCallGuardPreviews = [];
  int clearCallGuardPreviewsCalls = 0;

  void emitWarmShare(String text) {
    _shareController.add(text);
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
  Stream<LiveSmsAlert> get liveSmsEventStream => _smsController.stream;

  @override
  Stream<CallGuardUpdate> get callGuardEventStream =>
      _callGuardController.stream;

  @override
  Future<CallGuardStatus> getCallGuardStatus() async => callGuardStatus;

  @override
  Future<bool> requestOverlayPermission() async {
    overlayRequestCalls++;
    callGuardStatus = CallGuardStatus(
      isRunning: callGuardStatus.isRunning,
      hasOverlayPermission: true,
      modelReady: callGuardStatus.modelReady,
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
  Future<SmsGuardStatus> requestSmsPermissions() async => smsStatus;

  @override
  Future<SmsGuardStatus> requestDefaultSmsRole() async => smsStatus;

  @override
  Future<List<SmsThreadSummary>> loadSmsThreads() async {
    return List<SmsThreadSummary>.from(_threads);
  }

  @override
  Future<List<SmsChatMessage>> loadSmsThreadMessages(String address) async {
    return List<SmsChatMessage>.from(_threadMessages[address.trim()] ?? const []);
  }

  @override
  Future<List<SmsContact>> loadContacts() async => const [];

  @override
  Future<bool> markThreadRead(String address) async {
    markedReadThreads.add(address.trim());
    return true;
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
  Future<bool> deleteSmsThread(String address) async {
    final key = address.trim();
    deletedThreads.add(key);
    _threads.removeWhere((t) => t.address.trim() == key);
    _threadMessages.remove(key);
    return true;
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
    String fileName = 'salag_warning_card.png',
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
  });

  testWidgets(
      '3-step English onboarding switches theme, scans sample, and enters main shell',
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
    await _settleFrames(tester);

    // Step 0: Open-canvas welcome in natural English
    expect(find.byType(BantayMascot), findsOneWidget);
    expect(find.textContaining('Deflect scams'), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);

    // Step 1: Make it comfortable -> pick Dark theme
    await tester.tap(find.text('Get Started'));
    await _settleFrames(tester, ms: 450);
    expect(find.text('Make it comfortable'), findsOneWidget);
    await tester.tap(find.text('Dark'));
    await _settleFrames(tester, ms: 300);

    // Step 2: Try a live scan -> tap Scan Sample Text -> Start Using Salag
    await tester.tap(find.text('Continue'));
    await _settleFrames(tester, ms: 450);
    expect(find.text('Try a live scan'), findsOneWidget);
    await tester.tap(find.text('Scan Sample Text'));
    await _settleFrames(tester, ms: 650);
    expect(find.textContaining('HIGH RISK'), findsOneWidget);

    await tester.tap(find.text('Start Using Salag'));
    await _settleFrames(tester);

    expect(find.text('Deflect scams before they land.'), findsOneWidget);
    final saved = await store.loadSettings();
    expect(saved.onboardingCompleted, isTrue);
    expect(saved.themeId, AppThemeId.gabi);
  });

  testWidgets(
      '4+1 notched dock flow: Check -> Fake GCash Result -> Share Card -> History route -> Learn -> Settings',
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

    // Check screen + 4 flanking tabs + center Call Guard orb + top-bar History clock
    expect(find.text('Salag'), findsOneWidget);
    expect(find.text('Fake GCash'), findsOneWidget);
    expect(_navTab('Check'), findsOneWidget);
    expect(_navTab('Messages'), findsOneWidget);
    expect(_navTab('Learn'), findsOneWidget);
    expect(_navTab('Settings'), findsOneWidget);
    expect(_navTab('History'), findsNothing);
    expect(find.bySemanticsLabel('Call Guard'), findsOneWidget);
    expect(find.byTooltip('History'), findsOneWidget);

    // 1-tap sample scan
    await tester.scrollUntilVisible(
      find.text('Fake GCash'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Fake GCash'));
    await _settleFrames(tester);

    expect(find.text('Scan Result'), findsOneWidget);
    expect(find.text('High scam risk'), findsAtLeastNWidgets(1));
    expect(
      find.text('Second opinion only — verify in the official app.'),
      findsOneWidget,
    );

    // Share warning card & verify zero PII
    final shareBtn = find.text('Share Warning Card');
    await tester.scrollUntilVisible(
      shareBtn,
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(shareBtn);
    await _settleFrames(tester, ms: 300);

    expect(bridge.lastSharedPngBytes, isNotNull);
    expect(bridge.lastSharedCaption, isNot(contains('gcash-verify.xyz')));

    // Return to shell
    await tester.tap(find.text('Back'));
    await _settleFrames(tester);

    // Quick History route via "See all" on Recent Checks -> Back
    final seeAll = find.text('See all');
    await tester.scrollUntilVisible(
      seeAll,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(seeAll);
    await _settleFrames(tester);
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
    await tester.tap(find.text('Back'));
    await _settleFrames(tester);
    expect(find.byType(HistoryScreen), findsNothing);

    // Quick History route via top-bar clock button -> filter & confirm clear
    await tester.ensureVisible(find.byTooltip('History'));
    await _settleFrames(tester, ms: 200);
    await tester.tap(find.byTooltip('History'));
    await _settleFrames(tester);
    expect(find.byType(HistoryScreen), findsOneWidget);
    expect(find.text('Back'), findsOneWidget);
    expect(find.text('Clear all'), findsOneWidget);
    await tester.tap(find.text('Clear all'));
    await _settleFrames(tester, ms: 300);
    await tester.tap(find.text('Clear all').last);
    await _settleFrames(tester, ms: 350);
    expect(find.text('No checks yet'), findsOneWidget);

    // Pop History back to CheckScreen
    await tester.tap(find.text('Back'));
    await _settleFrames(tester);
    expect(find.byType(HistoryScreen), findsNothing);

    // Tab 2: Dedicated Learn tab (PH Scams + Official Hotlines)
    await tester.tap(_navTab('Learn'));
    await _settleFrames(tester);
    expect(find.text('COMMON PH SCAMS'), findsOneWidget);

    // Tab 3: Dedicated Settings tab (5 clean inset-grouped sections, v1.0.0, Themes + English/Taglish live switch)
    await tester.tap(_navTab('Settings'));
    await _settleFrames(tester);
    expect(find.text('PROTECTION'), findsOneWidget);
    expect(find.text('APPEARANCE'), findsOneWidget);
    expect(find.text('PREFERENCES'), findsOneWidget);
    expect(find.text('DATA & GUIDE'), findsOneWidget);
    expect(find.text('HELP, LEGAL & ABOUT'), findsOneWidget);
    expect(find.text('v1.0.0'), findsOneWidget);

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
    expect(_navTab('Matuto'), findsOneWidget);
    expect(_navTab('SMS'), findsOneWidget);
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
    expect(find.text('Scan a Screenshot or Photo'), findsOneWidget);
    expect(find.text('Floating Pill Over Calls'), findsOneWidget);
    expect(find.text('Hand-Wave Test'), findsOneWidget);
    expect(find.text('Side-Profile Test'), findsOneWidget);
    expect(find.text('Secret Question'), findsOneWidget);
    expect(find.byTooltip('History'), findsOneWidget);

    // Allow overlay permission -> flips to Enabled
    await tester.tap(find.text('Allow'));
    await _settleFrames(tester, ms: 250);
    expect(bridge.overlayRequestCalls, 1);
    expect(find.text('Enabled'), findsOneWidget);

    // Start Call Guard -> launches MediaProjection immediately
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

    // Pop back to main shell -> center orb shows deepfake alert state
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settleFrames(tester);
    expect(find.byType(CallGuardScreen), findsNothing);
    expect(
      find.bySemanticsLabel('Call Guard — Deepfake alert'),
      findsOneWidget,
    );

    // Re-open CallGuardScreen from alert orb, stop monitoring, and test photo scan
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

    await tester.ensureVisible(find.text('Scan a Screenshot or Photo'));
    await _settleFrames(tester, ms: 200);
    await tester.tap(find.text('Scan a Screenshot or Photo'));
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

    await tester.tap(find.text('Scan a Screenshot or Photo'));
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

    // 1. Run a text scan (Fake GCash) -> returns to Check
    await tester.scrollUntilVisible(
      find.text('Fake GCash'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Fake GCash'));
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

    await tester.ensureVisible(find.text('Scan a Screenshot or Photo'));
    await _settleFrames(tester, ms: 150);
    await tester.tap(find.text('Scan a Screenshot or Photo'));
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

    // 1. Open standalone Messages tab & verify Start chat FAB clears FloatingPillNav
    await tester.tap(_navTab('Messages'));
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
    final pillTop = navRect.bottom - 74.0;
    expect(
      fabRect.bottom,
      lessThan(pillTop),
      reason: 'Start chat FAB must sit cleanly above the FloatingPillNav pill',
    );
    expect(
      pillTop - fabRect.bottom,
      closeTo(14.0, 2.0),
      reason:
          'Start chat FAB should sit ~14dp above the right pill top on every device',
    );

    // 2. Verify History screen is 100% separate (ZERO SMS messages in History)
    await tester.tap(_navTab('Check'));
    await _settleFrames(tester);
    await tester.tap(find.byTooltip('History'));
    await _settleFrames(tester);
    expect(find.text('No checks yet'), findsOneWidget);
    expect(find.text('GCash Promo'), findsNothing);
    expect(find.text('BDO Unibank'), findsNothing);
    await tester.tap(find.text('Back'));
    await _settleFrames(tester);

    // 3. Return to Messages and open SmsThreadScreen for Fake GCash thread
    await tester.tap(_navTab('Messages'));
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

    // 7. Long-press clean bubble -> action sheet -> Delete message
    await tester.ensureVisible(find.text('Hello po, kamusta kayo?'));
    await _settleFrames(tester, ms: 200);
    await tester.longPress(find.text('Hello po, kamusta kayo?'));
    await _settleFrames(tester, ms: 350);
    expect(find.text('Copy text'), findsOneWidget);
    expect(find.text('Scan with Salag'), findsOneWidget);
    expect(find.text('Delete message'), findsOneWidget);

    await tester.tap(find.text('Delete message'));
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

    for (final tab in ['Messages', 'Learn', 'Settings', 'Check']) {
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

    // Open Unified HistoryScreen via top-bar clock button under 200% scaling
    await tester.tap(find.byTooltip('History'));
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

    // Open CallGuardScreen via center orb under 200% scaling (idle + live alert with FaceRegionOverlay)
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
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settleFrames(tester, ms: 250);

    // Also open SmsThreadScreen under 200% scaling
    await tester.tap(_navTab('Messages'));
    await _settleFrames(tester, ms: 250);
    await tester.tap(find.text('GCash Promo'));
    await _settleFrames(tester, ms: 400);
    expect(find.byType(SmsThreadScreen), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Overflow on SmsThreadScreen');
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settleFrames(tester, ms: 450);
    expect(find.byType(SmsThreadScreen), findsNothing);

    // Open all 3 offline InfoDocumentScreen routes from Settings under 200% scaling
    await tester.tap(_navTab('Settings'));
    await _settleFrames(tester, ms: 250);
    final settingsScrollable = find
        .descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        )
        .first;
    for (final docLabel in [
      'How Salag Works',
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
  });

  testWidgets(
      'Settings v1.0.0 manages Video Call Floating Pill overlay permission and opens offline How Salag Works, Privacy Policy, and Terms & Conditions',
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

    await tester.tap(_navTab('Settings'));
    await _settleFrames(tester);

    // 5 streamlined sections + v1.0.0 release metadata
    expect(find.text('PROTECTION'), findsOneWidget);
    expect(find.text('APPEARANCE'), findsOneWidget);
    expect(find.text('PREFERENCES'), findsOneWidget);
    expect(find.text('DATA & GUIDE'), findsOneWidget);
    expect(find.text('HELP, LEGAL & ABOUT'), findsOneWidget);
    expect(find.text('v1.0.0'), findsOneWidget);
    expect(find.text('Rules v1.0.0 · MIT Open Source'), findsOneWidget);

    // Video Call Floating Pill triggers requestOverlayPermission & flips Allow -> Enabled
    expect(find.text('Video Call Floating Pill'), findsOneWidget);
    expect(find.text('Allow'), findsOneWidget);
    await tester.tap(find.text('Video Call Floating Pill'));
    await _settleFrames(tester, ms: 250);
    expect(bridge.overlayRequestCalls, 1);
    expect(find.text('Enabled'), findsOneWidget);

    final settingsScrollable = find
        .descendant(
          of: find.byType(SettingsScreen),
          matching: find.byType(Scrollable),
        )
        .first;

    // 1. How Salag Works
    await tester.scrollUntilVisible(
      find.text('How Salag Works'),
      250,
      scrollable: settingsScrollable,
    );
    await tester.tap(find.text('How Salag Works'));
    await _settleFrames(tester);
    expect(find.byType(InfoDocumentScreen), findsOneWidget);
    expect(find.text('Text & Link Checking'), findsOneWidget);
    expect(find.text('Protected SMS Inbox'), findsOneWidget);
    expect(find.text('Video Call Deepfake Guard'), findsOneWidget);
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
      find.text('Effective Date: December 2026 · Version 1.0.0'),
      findsOneWidget,
    );
    expect(find.textContaining('android.permission.INTERNET'), findsOneWidget);
    expect(find.textContaining('READ_SMS'), findsOneWidget);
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
    expect(find.text('Your Responsibility'), findsOneWidget);
    expect(find.text('No Warranty & Limitation of Liability'), findsOneWidget);
    expect(find.text('github.com/b0urbonn/hinto-muna'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back'));
    await _settleFrames(tester);
    expect(find.byType(InfoDocumentScreen), findsNothing);
  });
}
